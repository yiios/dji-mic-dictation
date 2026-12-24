import Foundation

struct Spokenly: DictationAdapter {
    let id = "spokenly"
    let name = "Spokenly"
    var root = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Spokenly/History")
    var available: Bool { FileManager.default.isReadableFile(atPath: root.path) }

    private func today() -> URL {
        let c = Calendar(identifier: .gregorian).dateComponents([.year,.month,.day], from: Date())
        return root.appendingPathComponent(String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!))
    }

    private func files(_ folder: URL) -> [URL: Date] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        var result = [URL: Date]()
        for url in urls where url.pathExtension == "json" {
            result[url] = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        }
        return result
    }

    func snapshot(for bundle: String) throws -> Probe {
        let started = Date()
        let day = today()
        let before = files(day)
        return {
            let current = today()
            var entries = files(day)
            if day != current { entries.merge(files(current)) { _, new in new } }
            let newest = entries.filter { before[$0.key] != $0.value }.max { $0.value < $1.value }
            guard let url = newest?.key, let data = try? Data(contentsOf: url) else { return .waiting }
            return Self.inspect(data, for: bundle, started: started)
        }
    }

    static func inspect(_ data: Data, for bundle: String, started: Date? = nil) -> Observation {
        typealias Object = [String: Any]
        guard let root = try? JSONSerialization.jsonObject(with: data) as? Object,
              let content = root["content"] as? Object,
              let records = content["dictation"] as? [String: Object] else { return .waiting }
        // Editing an older recording also changes its modification time.
        if let started, let created = root["creationDate"] as? Double,
           created < started.timeIntervalSinceReferenceDate - 1 { return .waiting }
        func nonempty(_ value: Any?) -> Bool {
            (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        }
        for record in records.values {
            guard let successes = record["success"] as? [String: Object] else { continue }
            for item in successes.values {
                if let dest = item["pasteDestination"] as? Object,
                   let app = dest["bundleIdentifier"] as? String, !app.isEmpty, app != bundle {
                    return .cancelled
                }
                let conversation = item["conversation"] as? Object
                let messages = conversation?["messages"] as? [Object] ?? []
                if messages.contains(where: { $0["role"] as? String == "assistant" &&
                    nonempty(($0["content"] as? Object)?["value"]) }) { return .ready }
                let result = item["result"] as? Object
                let transcript = result?["transcriptionData"] as? Object
                let segments = transcript?["segments"] as? [Object] ?? []
                if segments.contains(where: { nonempty($0["text"]) }) { return .ready }
            }
        }
        return .waiting
    }
}
