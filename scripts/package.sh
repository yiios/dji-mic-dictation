#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

output_dir="dist"
universal=1
version=""
build_number="${GITHUB_RUN_NUMBER:-}"

while [[ $# -gt 0 ]]; do
	case "$1" in
	--output)
		output_dir="$2"
		shift 2
		;;
	--version)
		version="$2"
		shift 2
		;;
	--build-number)
		build_number="$2"
		shift 2
		;;
	--universal)
		universal=1
		shift
		;;
	--native)
		universal=0
		shift
		;;
	-h | --help)
		echo "usage: scripts/package.sh [--output dir] [--version ver] [--build-number num] [--universal|--native]"
		exit 0
		;;
	*)
		echo "Unknown option: $1" >&2
		exit 1
		;;
	esac
done

if [[ -z "$version" ]]; then
	version="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)"
fi
version="${version#v}"

stage_dir="$(mktemp -d "${TMPDIR:-/tmp}/micrelay-package.XXXXXX")"
trap 'rm -rf "$stage_dir"' EXIT

build_cmd=(./build.sh --output "$stage_dir/app" --version "$version")
if [[ -n "$build_number" ]]; then
	build_cmd+=(--build-number "$build_number")
fi
if [[ "$universal" -eq 1 ]]; then
	build_cmd+=(--universal)
fi
"${build_cmd[@]}"

app="$stage_dir/app/MicRelay.app"
binary="$app/Contents/MacOS/MicRelay"

archs="$(lipo -archs "$binary")"
if [[ "$universal" -eq 1 ]]; then
	if [[ "$archs" != *"arm64"* || "$archs" != *"x86_64"* ]]; then
		echo "Expected universal binary (arm64 + x86_64), got: $archs" >&2
		exit 1
	fi
	arch_label="universal"
else
	arch_label="$(uname -m)"
fi

test -f "$app/Contents/Resources/AppIcon.icns"
test "$(find "$app/Contents/Resources/MenuBar" -name '*.pdf' | wc -l | tr -d ' ')" -ge 6

sign_identity="${CODESIGN_IDENTITY:--}"
notary_profile="${APPLE_NOTARY_KEYCHAIN_PROFILE:-}"

# If Apple notarization is configured, notarize & staple the .app BEFORE archiving .zip and .dmg.
if [[ -n "$notary_profile" && "$sign_identity" == "Developer ID Application"* ]]; then
	notary_zip="$stage_dir/MicRelay-notary.zip"
	ditto -c -k --sequesterRsrc --keepParent "$app" "$notary_zip"
	xcrun notarytool submit "$notary_zip" --keychain-profile "$notary_profile" --wait
	xcrun stapler staple "$app"
fi

mkdir -p "$output_dir"
artifact_base="MicRelay-${version}-macos-${arch_label}"
zip_path="${output_dir}/${artifact_base}.zip"
dmg_path="${output_dir}/${artifact_base}.dmg"

rm -f "$zip_path" "$dmg_path"
ditto -c -k --sequesterRsrc --keepParent "$app" "$zip_path"

dmg_stage="$stage_dir/dmg"
mkdir -p "$dmg_stage"
cp -R "$app" "$dmg_stage/MicRelay.app"
ln -s /Applications "$dmg_stage/Applications"

cat >"$dmg_stage/首次打开说明 - First Launch.txt" <<'EOF'
MicRelay · 安装与首次打开说明 / First Launch Guide
==================================================

1. 将 MicRelay.app 拖入左侧的 Applications（应用程序）文件夹。
   Drag MicRelay.app into the Applications folder.

2. 本应用为免费开源社区构建（未使用付费 Apple Developer ID 公证）。
   如首次打开时 macOS 提示“无法验证开发者”或“已损坏”，任选以下一种方式放行：

   方法一（最快，推荐）：打开「终端」粘贴运行：
     xattr -dr com.apple.quarantine /Applications/MicRelay.app && open /Applications/MicRelay.app

   方法二（图形界面）：
     先尝试打开一次，随后进入「系统设置 → 隐私与安全性」，
     在底部找到 MicRelay 点击「仍要打开」。

   --- English ---
   MicRelay is an open-source community build (ad-hoc signed, not notarized).
   If macOS Gatekeeper blocks the first launch:

   Option 1 (Fastest — Terminal):
     xattr -dr com.apple.quarantine /Applications/MicRelay.app && open /Applications/MicRelay.app

   Option 2 (System Settings):
     Try opening MicRelay once, then open System Settings -> Privacy & Security
     and click "Open Anyway".

3. 打开 MicRelay，在「权限设置」中按提示允许「输入监控」和「按键控制」，然后点击「启用 Fn 和 DJI」。
   全局按键控制允许 MicRelay 控制整台 Mac 并访问其他应用数据。升级后系统可能要求重新授权。
   In MicRelay’s permission guide, allow Input Monitoring and keyboard control, then click “启用 Fn 和 DJI”.
   Global control allows MicRelay to control your Mac and access other apps’ data. You may need to grant access again after an update.

4. 如需登录时自动打开 MicRelay，请在菜单栏勾选「登录时启动」。
   To start MicRelay when you sign in, check “登录时启动” in the menu bar.
EOF

hdiutil create \
	-volname "MicRelay ${version}" \
	-srcfolder "$dmg_stage" \
	-ov \
	-format UDZO \
	"$dmg_path" >/dev/null

if [[ "$sign_identity" == "Developer ID Application"* ]]; then
	codesign --force --timestamp --sign "$sign_identity" "$dmg_path"
	if [[ -n "$notary_profile" ]]; then
		xcrun notarytool submit "$dmg_path" --keychain-profile "$notary_profile" --wait
		xcrun stapler staple "$dmg_path"
	fi
fi

(
	cd "$output_dir"
	shasum -a 256 "${artifact_base}.dmg" "${artifact_base}.zip" >SHA256SUMS.txt
)

echo "Packaged:"
ls -lh "$dmg_path" "$zip_path" "${output_dir}/SHA256SUMS.txt"
