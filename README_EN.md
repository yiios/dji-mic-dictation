<div align="center">

<img src="assets/banner-en.png" alt="MicRelay — Native macOS Menu Bar Dictation & Return Relay" width="100%" />

<h1>MicRelay</h1>

<p><strong>Press once to speak. Press again to land. Press once more to send Return ↵</strong></p>

<p>
  <a href="https://github.com/yiios/dji-mic-dictation/actions/workflows/ci.yml"><img src="https://github.com/yiios/dji-mic-dictation/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/yiios/dji-mic-dictation/releases"><img src="https://img.shields.io/github/v/release/yiios/dji-mic-dictation?include_prereleases&label=Release&color=38BDF8" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13%2B%20Universal-111827?logo=apple&logoColor=white" alt="macOS 13+ Universal" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-34D399" alt="MIT License" /></a>
</p>

<p>
  <a href="README.md">简体中文</a> · <strong>English</strong> ·
  <a href="#workflow">Workflow</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#first-time-setup">Setup</a> ·
  <a href="#ci-packaging--releases">Packaging &amp; CI</a> ·
  <a href="#development">Development</a>
</p>

</div>

---

**MicRelay** is a lightweight, native macOS menu bar app that turns a single **Fn** key or **DJI Mic Mini** hardware button into a complete voice-to-send workflow. **Spokenly** or **Typeless** handles recording, transcription, and pasting — MicRelay watches local history read-only, displays a minimal countdown HUD, and sends **Return (`↵`)** only when you confirm.

No Karabiner-Elements. No Python, Node.js, or background shell daemons. Just one signed native Swift executable built purely on macOS system frameworks.

## Highlights

| Capability | Details |
| :--- | :--- |
| **Native Single Binary** | Pure Swift 5.9+ executable (`arm64` & `x86_64` Universal) linked only against macOS system frameworks and SQLite. |
| **Fn & DJI Mic Mini** | Works standalone with physical **Fn**, or exclusively grabs the DJI Mic Mini receiver consumer button (`11427 / 16401`) without affecting normal keyboard volume keys. |
| **Spokenly & Typeless** | Built-in read-only adapters for Spokenly (JSON history) and Typeless (`typeless.db`), with an extensible `DictationAdapter` protocol. |
| **Pre-Confirm & Cancel** | Press a third time *while still transcribing* to queue Return automatically once text lands — or press again to cancel before it fires. |
| **Focus-Safe Delivery** | Checks foreground app bundle and process ID before sending Return, preventing accidental submits after switching apps. |
| **Menu Bar + Glass HUD** | Custom monochrome vector menu bar state icons, floating dark glass countdown HUD, and optional confirmation chime. |

---

## Workflow

<div align="center">
  <img src="assets/workflow-en.png" alt="MicRelay Three-Press Dictation & Send Workflow" width="100%" />
</div>

| Action | Behavior |
| :--- | :--- |
| **1st Press** (`Fn` / DJI) | Starts dictation in Spokenly or Typeless and takes a read-only history snapshot. |
| **2nd Press** | Stops recording and watches for text to land (up to **6s** for Spokenly / **30s** for Typeless). |
| **3rd Press (after text lands)** | Sends one **Return (`↵`)** during the **3.0s** review HUD window. |
| **3rd Press (while transcribing)** | **Pre-confirms**: queues one Return to fire automatically right after text lands. |
| **4th Press (before firing)** | Cancels the queued Return and resets cleanly. |
| **`Esc` or manual `Return`** | Cancels MicRelay's active round and lets the key pass through to the foreground app. |
| **Do nothing for 3.0s** | Review window closes silently; pasted text stays untouched. |

> **Shortcut Fallback (`⌃⌥D`):** By default, the first two physical `Fn` presses pass straight through to your speech app, and the DJI button synthesizes `Fn`. If your speech app ignores synthetic `Fn`, bind **Control + Option + D** in that app and enable **用 ⌃⌥D 触发听写** in MicRelay's menu (saved per adapter).

---

## Installation

> Community builds are **ad-hoc signed** (no paid Apple Developer notarization). Use **Option 1** or **Option 2** below to install cleanly with **zero Gatekeeper popups**.

### Option 1: One-Line Installer (Recommended)

Downloads the latest universal release, verifies its **SHA-256** checksum, clears macOS quarantine, installs to `/Applications/MicRelay.app`, and launches it:

```sh
curl -fsSL https://raw.githubusercontent.com/yiios/dji-mic-dictation/main/scripts/install.sh | bash
```

### Option 2: Homebrew Cask

Automatically installs `MicRelay.app` and clears quarantine via its Cask `postflight` hook:

```sh
brew tap yiios/micrelay https://github.com/yiios/dji-mic-dictation
brew install --cask micrelay
```

### Option 3: Manual `.dmg` Download

1. Download **`MicRelay-<version>-macos-universal.dmg`** from [**GitHub Releases**](https://github.com/yiios/dji-mic-dictation/releases).
2. Open the `.dmg` and drag **`MicRelay.app`** into **`Applications`** (a bilingual `First Launch.txt` guide is also bundled inside the disk image).
3. If macOS Gatekeeper warns on first launch, either:
   - **Terminal (fastest):**
     ```sh
     xattr -dr com.apple.quarantine /Applications/MicRelay.app && open /Applications/MicRelay.app
     ```
   - **GUI (no terminal):** Try opening MicRelay once, then go to **System Settings → Privacy & Security** and click **Open Anyway**.

### Option 4: Build from Source

Requires **macOS 13+** and Xcode / Command Line Tools with **Swift 5.9+**.

```sh
git clone https://github.com/yiios/dji-mic-dictation.git
cd dji-mic-dictation

# Run unit tests & build MicRelay.app (.build/MicRelay.app)
swift test
./build.sh
open .build
```

> **Tip for local rebuilds (keep macOS permissions across builds):** Sign with a fixed personal `Apple Development` or self-signed certificate so Accessibility & Input Monitoring stay intact when rebuilding:
> ```sh
> CODESIGN_IDENTITY="Your Certificate Name" ./build.sh
> ```

To produce distributable Universal `.dmg`, `.zip`, and `SHA256SUMS.txt` packages locally:

```sh
scripts/package.sh --output dist --universal
```

---

## First-Time Setup

1. **Prepare your speech app**: In **Spokenly** or **Typeless**, set a single `Fn` press to toggle dictation, enable dictation history, and complete one dictation so MicRelay detects its local history store.
2. **Grant macOS permissions**: Launch `MicRelay.app` from `/Applications`. It starts paused on first run. Click the MicRelay menu bar icon and open both **按键控制权限…** (*Accessibility*) and **输入监控权限…** (*Input Monitoring*) to allow MicRelay. Reopen MicRelay if macOS prompts you.
   > Note: Rebuilding or moving `MicRelay.app` can invalidate ad-hoc permissions; re-toggle MicRelay in System Settings if needed.
3. **Migrating from legacy Karabiner version**: Quit **Karabiner-Elements** (or disable its old `dictation-enter.sh` rule and ignore the DJI receiver). MicRelay detects active legacy rules automatically and never modifies your Karabiner config.
4. **Enable & test in a blank document**: Select your speech app in the menu and click **启用 Fn 和 DJI**. When DJI Mic Mini is connected, the menu shows **`DJI · 已接管`**. Try the 3-press flow in an empty TextEdit window before using it in chat/CLI apps where Return submits immediately.

---

## CI, Packaging & Releases

MicRelay ships with two macOS GitHub Actions workflows:

- **Continuous Integration ([`.github/workflows/ci.yml`](.github/workflows/ci.yml))** — Runs on every PR and push to `main`:
  1. **`lint`**: `bash -n`, `shfmt -d`, `shellcheck`, `ruby -c Casks/micrelay.rb`, `plutil -lint Info.plist`, `swift package dump-package`.
  2. **`test`**: `swift test -c release`.
  3. **`smoke-test`**: Builds `MicRelay.app`, verifies code signature, app icon & menu bar vector assets, linked system libraries, and read-only `--diagnose`.
  4. **`package`**: Builds a Universal (`arm64` + `x86_64`) `.dmg`, `.zip`, and `SHA256SUMS.txt` and uploads them as downloadable CI artifacts.
- **Automated Releases ([`.github/workflows/release.yml`](.github/workflows/release.yml))** — Triggered by version tags (`v*`) or manual `workflow_dispatch`:
  ```sh
  git tag v0.2.0
  git push origin v0.2.0
  ```
  Runs the full validation suite, injects the tag version into `Info.plist`, packages Universal `.dmg` + `.zip` + `SHA256SUMS.txt`, and publishes a GitHub Release automatically. Optional Apple Developer ID signing and notarization are supported via repository secrets and fall back cleanly to ad-hoc signing when unset.

---

## Privacy, Device Limits & Diagnostics

<details>
<summary><strong>Privacy &amp; Read-Only Diagnostics</strong></summary>

- MicRelay runs 100% locally: no network requests, no telemetry, no clipboard reads, and no transcript copies or keystroke logs.
- Run non-invasive diagnostics anytime (does not seize HID devices or send keys):
  ```sh
  /Applications/MicRelay.app/Contents/MacOS/MicRelay --diagnose
  ```
- Note that Terminal-launched processes can report different macOS permissions from the installed `.app`; always trust the checkmarks in the running menu bar app.

</details>

<details>
<summary><strong>Delivery &amp; Hardware Boundaries</strong></summary>

- **Focus Guard**: MicRelay verifies the foreground app bundle and PID before sending Return. Keep focus in the same conversation/input field (different tabs or terminal panes inside one process share a PID).
- **Paste Timing**: History updates can slightly precede UI paste. Queued delivery includes a brief settle delay; verify pasted text before confirming in apps where Return submits a message or command.
- **DJI HID Interface**: MicRelay opens the DJI Mic Mini consumer interface exclusively (`vendor 11427`, `product 16401`, `usage page 0x0C`, `usage 0x01`) and reacts only to the volume-up press edge (`0xE9`). Regular keyboard volume keys are untouched.
- **Physical `Fn`**: If you previously used Karabiner to remap another key to `Fn`, a real physical `Fn` key is required once Karabiner is paused.
- **Adapter Storage**: Spokenly uses local JSON history; Typeless expects a readable `history` table with `updated_at` and `status` in `typeless.db`.

</details>

---

## Development

### Local Validation

Install `shfmt` and `shellcheck`, then run the full local validation suite:

```sh
brew install shfmt shellcheck
scripts/validate.sh
```

### Adding Another Speech App

Implement [`DictationAdapter`](Sources/MicRelay/Session.swift) and register it in [`Adapters.all`](Sources/MicRelay/Relay.swift). Each adapter snapshots history at recording start and returns a polling closure reporting `.waiting`, `.ready`, or `.cancelled`. Reference [`Spokenly.swift`](Sources/MicRelay/Spokenly.swift), [`Typeless.swift`](Sources/MicRelay/Typeless.swift), and [`RelayTests.swift`](Tests/MicRelayTests/RelayTests.swift).

### Legacy Karabiner Implementation

The previous Karabiner + shell script implementation remains archived in Git history at commit [`112ed8e`](https://github.com/yiios/dji-mic-dictation/tree/112ed8e42f0d282f9088f6c2c267e13ba026b7bd).

---

<div align="center">
  <sub>MIT License · Built natively for macOS</sub>
</div>
