# MicRelay

[简体中文](README_CN.md) · [MIT license](LICENSE)

MicRelay is a macOS menu bar app for controlling dictation and sending Return with **Fn** or a **DJI Mic Mini** button. Spokenly or Typeless records your voice and pastes the text. MicRelay watches for the result and handles confirmation. It runs as a single Swift executable with macOS system frameworks and SQLite.

## Build and install

Use macOS 13 or later with Xcode or Command Line Tools supporting Swift 5.9 or later.

```sh
git clone https://github.com/yiios/dji-mic-dictation.git
cd dji-mic-dictation
swift test
./build.sh
open .build
```

Move `MicRelay.app` into Applications before opening it. The build uses an ad hoc signature and is not notarized. Rebuilding or moving the app may require granting permissions again.

1. Configure Spokenly or Typeless to toggle dictation on a single Fn press. Enable history and finish one dictation so the adapter can find it.
2. Open MicRelay. It starts paused on first launch. In the menu bar, use **按键控制权限** and **输入监控权限** to grant key control and Input Monitoring. Reopen MicRelay if prompted.
3. If migrating from the Karabiner version, quit Karabiner or disable its old dictation rule and release the DJI receiver. MicRelay checks for a running legacy rule and leaves its settings intact.
4. Choose the speech app and click **启用 Fn 和 DJI**. Fn works without a receiver. For a connected DJI, check for **已接管** in the menu. Use **暂停并释放设备** to pause and release the device.

## Try it in a blank document

| Press | Behavior |
| --- | --- |
| First | Start dictation. |
| Second | Stop and wait up to 6 seconds for Spokenly or 30 seconds for Typeless. |
| Third, after the text lands | Send one Return within the three-second review window. |
| Third, while transcribing | Queue one Return. Press again before it fires to cancel. |

Esc resets the session. A manual Return during review also cancels the pending action. If you do nothing, the review window closes and the pasted text stays in place.

The default mode passes the first two physical Fn presses through to the speech app. The DJI button simulates Fn. If the speech app ignores synthetic Fn, bind **Control + Option + D** in that app and enable **用 ⌃⌥D 触发听写** in MicRelay. This choice is remembered per adapter.

### Delivery and device limits

- MicRelay checks the foreground app and process ID before sending Return. Stay in the same conversation and input field. Different windows, tabs and terminal panes in one process can share that identity.
- History updates can precede the actual paste. Queued delivery includes a short delay. Check the pasted text before confirming in apps where Return submits a message or command.
- MicRelay opens the DJI consumer interface exclusively (vendor 11427, product 16401, usage page 12, usage 1). It reacts to the volume-up press on that interface only. Other media controls on the same interface may be unavailable while it is open.
- A physical Fn is required if you previously relied on another tool to remap a keyboard key to Fn.
- Spokenly uses local JSON history. Typeless expects a readable `history` table with `updated_at` and `status` in `typeless.db`. Other database formats may require an adapter update.

## Diagnostics and development

```sh
/Applications/MicRelay.app/Contents/MacOS/MicRelay --diagnose
```

Diagnostics report device count, legacy conflicts, permission checks and history availability without seizing the device or sending keys. Permissions of a process launched from Terminal can differ from the installed app. Check the running menu for actual status.

MicRelay reads local history to detect results and does not save transcript copies or keystrokes. The selected speech app handles its own recording, data processing and storage.

To add another speech app, implement [DictationAdapter](Sources/MicRelay/Session.swift) and register it in [Adapters.all](Sources/MicRelay/Relay.swift). The adapter takes a snapshot at recording start and returns a probe reporting waiting, ready or cancelled. See [Spokenly](Sources/MicRelay/Spokenly.swift), [Typeless](Sources/MicRelay/Typeless.swift) and the [test adapter](Tests/MicRelayTests/RelayTests.swift).

For the full macOS checks, install `shfmt` and `shellcheck` and run `scripts/validate.sh`. This checks the shell scripts and plist, runs release tests, builds the app, verifies its signature and linked libraries, and runs read-only diagnostics.

The earlier [Karabiner implementation](https://github.com/yiios/dji-mic-dictation/tree/112ed8e42f0d282f9088f6c2c267e13ba026b7bd) remains available in Git history.
