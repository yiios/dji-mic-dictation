#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

output_dir=".build"
universal=0
version="${APP_VERSION:-}"
build_number="${APP_BUILD:-}"

while [[ $# -gt 0 ]]; do
	case "$1" in
	--universal)
		universal=1
		shift
		;;
	--version)
		version="$2"
		shift 2
		;;
	--build-number)
		build_number="$2"
		shift 2
		;;
	--output)
		output_dir="$2"
		shift 2
		;;
	-h | --help)
		echo "usage: ./build.sh [output_dir] [--output dir] [--universal] [--version ver] [--build-number num]"
		echo "env:   CODESIGN_IDENTITY='-' (ad-hoc, default), 'Apple Development: ...', or 'Developer ID Application: ...'"
		echo "local: git config --local micrelay.developmentIdentity <40-hex certificate fingerprint>"
		exit 0
		;;
	-*)
		echo "Unknown option: $1" >&2
		exit 1
		;;
	*)
		output_dir="$1"
		shift
		;;
	esac
done

sign_identity="${CODESIGN_IDENTITY:--}"
# A local pin takes precedence over inherited signing settings. Never guess by name.
if [[ -e .git ]]; then
	if pin=$(git config --local --get micrelay.developmentIdentity); then
		if [[ ! "$pin" =~ ^[[:xdigit:]]{40}$ ]]; then
			echo "Invalid micrelay.developmentIdentity. Expected a full certificate fingerprint." >&2
			exit 1
		fi
		if [[ -n "${CODESIGN_IDENTITY:-}" && "$sign_identity" != "$pin" ]]; then
			echo "CODESIGN_IDENTITY conflicts with the local MicRelay signing identity." >&2
			exit 1
		fi
		sign_identity="$pin"
	elif [[ $? -ne 1 ]]; then
		echo "Could not read local MicRelay signing settings." >&2
		exit 1
	fi
fi

build_args=(-c release)
if [[ "$universal" -eq 1 ]]; then
	build_args+=(--arch arm64 --arch x86_64)
fi

swift build "${build_args[@]}"
bin_dir="$(swift build "${build_args[@]}" --show-bin-path)"

app="${output_dir}/MicRelay.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/MenuBar"

install -m 644 Info.plist "$app/Contents/Info.plist"
if [[ -n "$version" ]]; then
	/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" "$app/Contents/Info.plist"
fi
if [[ -n "$build_number" ]]; then
	/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $build_number" "$app/Contents/Info.plist"
fi

install -m 755 "$bin_dir/MicRelay" "$app/Contents/MacOS/MicRelay"
install -m 644 Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

for icon in Resources/MenuBar/*.pdf; do
	install -m 644 "$icon" "$app/Contents/Resources/MenuBar/$(basename "$icon")"
done

if [[ "$sign_identity" == "-" ]]; then
	codesign --force --sign - "$app"
elif [[ "$sign_identity" == "Developer ID Application"* ]]; then
	codesign --force --options runtime --timestamp --sign "$sign_identity" "$app"
else
	codesign --force --sign "$sign_identity" "$app"
fi
codesign --verify --strict "$app"
