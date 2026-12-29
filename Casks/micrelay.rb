cask "micrelay" do
  version "0.2.0"
  sha256 "1eeeef571d8c9135f1b20651283c0b5b48621ac6b723336a940d00e387aab0f1"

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

    Open the permission guide (权限设置…) to review Input Monitoring
    and keyboard control. Global control lets MicRelay control your Mac
    and access other apps’ data. Updates may require granting access again.
    Choose 登录时启动 in the menu bar to launch MicRelay at login.
  EOS
end
