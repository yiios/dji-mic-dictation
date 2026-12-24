# MicRelay

This repository builds a macOS menu bar app with Swift Package Manager. Keep the runtime in one executable using system frameworks. The speech app handles recording, transcription, and pasting.

- Keep press and timer transitions in Session. Relay runs effects and checks the target process before sending Return.
- Register speech apps in Adapters.all. Each adapter owns its history format, timeout, and trigger. Read provider history without modifying it.
- Match the DJI consumer interface by vendor, product, and usage. Preserve normal keyboard shortcuts and never treat arbitrary volume keys as DJI.
- Use temporary fixtures and injected effects in tests. Do not commit local transcripts, settings, signing identities, or app bundles.

Run `scripts/validate.sh` on macOS before handing off code changes. Install shellcheck and shfmt for the lint step. Keep the same three CI jobs.

1. `scripts/validate.sh lint` checks shell scripts, the app plist, and the package manifest.
2. `scripts/validate.sh test` runs the Swift tests in release mode.
3. `scripts/validate.sh smoke` builds and verifies the signed app and runs read-only diagnostics. It does not seize a device or send keyboard events.

For hardware changes also check Fn and DJI in a blank document, including preconfirmation, cancellation, and focus changes.
