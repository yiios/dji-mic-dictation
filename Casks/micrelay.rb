cask "micrelay" do
  version "0.1.0"
  sha256 :no_check

  url "https://github.com/yiios/dji-mic-dictation/releases/download/v#{version}/MicRelay-#{version}-macos-universal.zip"
  name "MicRelay"
  desc "Native macOS menu bar bridge for Fn and DJI Mic Mini dictation"
  homepage "https://github.com/yiios/dji-mic-dictation"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :ventura"

  app "MicRelay.app"

  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-dr", "com.apple.quarantine", "#{appdir}/MicRelay.app"],
                   sudo: false
  end

  zap trash: [
    "~/Library/Preferences/local.dji-mic-dictation.MicRelay.plist",
  ]

  caveats <<~EOS
    MicRelay is ad-hoc signed (not Apple notarized). Quarantine attributes have
    been cleared automatically so it opens without Gatekeeper warnings.

    On first launch, open MicRelay from the menu bar and grant:
      1. Accessibility (按键控制权限)
      2. Input Monitoring (输入监控权限)
  EOS
end
