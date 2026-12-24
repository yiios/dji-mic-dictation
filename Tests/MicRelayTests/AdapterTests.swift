import XCTest
import SQLite3
@testable import MicRelay

final class AdapterTests: XCTestCase {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: root) }

    private func record(_ item: String) -> Data {
        Data(#"{"content":{"dictation":{"42":{"success":{"x":\#(item)}}}}}"#.utf8)
    }

    func testDestinationAndAssistant() {
        let item = #"{"pasteDestination":{"bundleIdentifier":"editor"},"conversation":{"messages":[{"role":"assistant","content":{"value":"ok"}}]}}"#
        XCTAssertEqual(Spokenly.inspect(record(item), for: "editor"), .ready)
        XCTAssertEqual(Spokenly.inspect(record(item), for: "other"), .cancelled)
        XCTAssertEqual(Spokenly.inspect(record(item.replacingOccurrences(of: "ok", with: "  ")), for: "editor"), .waiting)
    }

    func testRewrittenOldRecordingIsIgnored() throws {
        let data = record(#"{"result":{"transcriptionData":{"segments":[{"text":"old"}]}}}"#)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String:Any])
        object["creationDate"] = Date().timeIntervalSinceReferenceDate - 600
        let rewritten = try JSONSerialization.data(withJSONObject: object)
        XCTAssertEqual(Spokenly.inspect(rewritten, for: "editor", started: Date()), .waiting)
    }

    func testOnlyEnabledRulesInActiveProfileBlockLaunch() {
        let active = #"{"profiles":[{"selected":true,"complex_modifications":{"rules":[{"enabled":true,"manipulators":[{"to":[{"shell_command":"~/scripts/dictation-enter.sh route"}]}]}]}}]}"#
        XCTAssertTrue(Checks.hasLegacyRule(Data(active.utf8)))
        for key in ["enabled", "selected"] {
            let inactive = active.replacingOccurrences(of: "\"\(key)\":true", with: "\"\(key)\":false")
            XCTAssertFalse(Checks.hasLegacyRule(Data(inactive.utf8)))
        }
        XCTAssertFalse(Checks.hasLegacyRule(Data("{}".utf8)))
    }

    func testNewFileSameTimestampPartialWriteAndSegments() throws {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        let dir = root.appendingPathComponent(fmt.string(from: Date()))
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let history = Spokenly(root: root)
        let fixed = Date(timeIntervalSince1970: 1000000000)
        let good = record(#"{"result":{"transcriptionData":{"segments":[{"text":"ok"}]}}}"#)
        func write(_ file: String, _ data: Data) throws {
            let url = dir.appendingPathComponent(file)
            try data.write(to: url)
            try FileManager.default.setAttributes([.modificationDate: fixed], ofItemAtPath: url.path)
        }
        try write("old.json", good)
        let probe = try history.snapshot(for: "editor")
        XCTAssertEqual(probe(), .waiting)
        try write("new.json", Data("{".utf8))
        XCTAssertEqual(probe(), .waiting)
        try write("new.json", good)
        XCTAssertEqual(probe(), .ready)
    }

    func testTypelessReadOnlyAndUpdates() throws {
        let adapter = Typeless(db: root.appendingPathComponent("history.db"))
        XCTAssertThrowsError(try adapter.snapshot(for: "editor"))
        XCTAssertFalse(adapter.available)
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(adapter.db.path, &db), SQLITE_OK)
        defer { sqlite3_close(db) }
        func execute(_ sql: String) {
            XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
        }
        execute("CREATE TABLE history (status TEXT, updated_at TEXT)")
        execute("INSERT INTO history VALUES ('transcript', '2024-01-01')")
        let probe = try adapter.snapshot(for: "editor")
        XCTAssertEqual(probe(), .waiting)
        execute("UPDATE history SET updated_at='2024-01-02'")
        XCTAssertEqual(probe(), .ready)
        let next = try adapter.snapshot(for: "editor")
        execute("INSERT INTO history VALUES ('dismissed',datetime('now'))")
        XCTAssertEqual(next(), .cancelled)
        execute("INSERT INTO history VALUES ('','2000-01-01')")
        XCTAssertEqual(next(), .cancelled)
    }

    func testAdapterRegistry() {
        XCTAssertTrue(Adapters.select("spokenly") is Spokenly)
        XCTAssertTrue(Adapters.select("typeless") is Typeless)
    }
}
