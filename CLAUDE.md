# MicRelay

This repository builds a macOS menu bar app with Swift Package Manager. Keep the runtime in one executable using system frameworks. The speech app handles recording, transcription, and pasting.

- Keep press and timer transitions in Session. Relay runs effects and checks the target process before sending Return.
- Register speech apps in Adapters.all. Each adapter owns its history format, timeout, and trigger. Read provider history without modifying it.
- Match the DJI consumer interface by vendor, product, and usage. Preserve normal keyboard shortcuts and never treat arbitrary volume keys as DJI.
- Keep brand/runtime assets in `Resources/` (`AppIcon.icns`, `MenuBar/*.pdf` + `.svg`) and localized documentation visuals in `assets/` (`banner-zh.png`, `workflow-zh.png`, `social-preview-zh.png`, `banner-en.png`, `workflow-en.png`, `social-preview-en.png`). Default `README.md` is Simplified Chinese; `README_EN.md` is English.
- Use temporary fixtures and injected effects in tests. Do not commit local transcripts, settings, signing identities, `dist/` packages, or app bundles.

Run `scripts/validate.sh` on macOS before handing off code changes. Install `shellcheck` and `shfmt` for the lint step. Keep the CI stages in `.github/workflows/ci.yml` (`lint`, `test`, `smoke`, `package` in a single macOS runner job) and release automation in `.github/workflows/release.yml`.

1. `scripts/validate.sh lint` checks shell scripts (`build.sh`, `scripts/validate.sh`, `scripts/package.sh`, `scripts/install.sh`), `Casks/micrelay.rb`, the app plist, and the package manifest.
2. `scripts/validate.sh test` runs the Swift tests in release mode.
3. `scripts/validate.sh smoke` builds and verifies the signed app, app icon, menu bar assets, linked libraries, and read-only diagnostics. It does not seize a device or send keyboard events.
4. `scripts/package.sh --output dist --universal` packages universal (`arm64` + `x86_64`) `.dmg`, `.zip`, and `SHA256SUMS.txt` release artifacts.

For hardware changes also check Fn and DJI in a blank document, including preconfirmation, cancellation, and focus changes.
