#!/bin/bash
set -euo pipefail

REPO="${MICRELAY_REPO:-yiios/dji-mic-dictation}"
INSTALL_DIR="/Applications"
VERSION=""
LOCAL_ZIP=""
LOCAL_CHECKSUMS=""
OPEN_AFTER=1

usage() {
	cat <<'EOF'
Install or upgrade MicRelay on macOS without Gatekeeper quarantine friction.

Usage:
  curl -fsSL https://raw.githubusercontent.com/yiios/dji-mic-dictation/main/scripts/install.sh | bash
  bash scripts/install.sh [--version v0.1.0] [--dir /Applications] [--no-open]
  bash scripts/install.sh --local-zip dist/MicRelay-0.1.0-macos-universal.zip [--checksums dist/SHA256SUMS.txt]
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--version)
		VERSION="$2"
		shift 2
		;;
	--dir)
		INSTALL_DIR="$2"
		shift 2
		;;
	--local-zip)
		LOCAL_ZIP="$2"
		shift 2
		;;
	--checksums)
		LOCAL_CHECKSUMS="$2"
		shift 2
		;;
	--no-open)
		OPEN_AFTER=0
		shift
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		echo "Unknown option: $1" >&2
		usage >&2
		exit 1
		;;
	esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
	echo "MicRelay requires macOS 13 or later." >&2
	exit 1
fi

macos_major="$(sw_vers -productVersion | awk -F. '{print $1}')"
if [[ "$macos_major" -lt 13 ]]; then
	echo "MicRelay requires macOS 13 or later (detected $(sw_vers -productVersion))." >&2
	exit 1
fi

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/micrelay-install.XXXXXX")"
trap 'rm -rf "$tmp_dir"' EXIT

zip_file=""
checksums_file=""

if [[ -n "$LOCAL_ZIP" ]]; then
	if [[ ! -f "$LOCAL_ZIP" ]]; then
		echo "Local zip not found: $LOCAL_ZIP" >&2
		exit 1
	fi
	zip_file="$LOCAL_ZIP"
	if [[ -n "$LOCAL_CHECKSUMS" && -f "$LOCAL_CHECKSUMS" ]]; then
		checksums_file="$LOCAL_CHECKSUMS"
	elif [[ -f "$(dirname "$LOCAL_ZIP")/SHA256SUMS.txt" ]]; then
		checksums_file="$(dirname "$LOCAL_ZIP")/SHA256SUMS.txt"
	fi
else
	if [[ -z "$VERSION" ]]; then
		echo "Checking latest MicRelay release from GitHub (${REPO})..."
		release_json="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest")"
		VERSION="$(printf '%s\n' "$release_json" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
		if [[ -z "$VERSION" ]]; then
			echo "Failed to resolve latest release tag from GitHub. Pass --version vX.Y.Z or build from source." >&2
			exit 1
		fi
	fi

	tag="v${VERSION#v}"
	ver="${VERSION#v}"
	zip_name="MicRelay-${ver}-macos-universal.zip"
	base_url="https://github.com/${REPO}/releases/download/${tag}"

	zip_file="${tmp_dir}/${zip_name}"
	checksums_file="${tmp_dir}/SHA256SUMS.txt"

	echo "Downloading ${zip_name} (${tag})..."
	curl -fL --progress-bar "${base_url}/${zip_name}" -o "$zip_file"
	if ! curl -fsSL "${base_url}/SHA256SUMS.txt" -o "$checksums_file"; then
		rm -f "$checksums_file"
		checksums_file=""
	fi
fi

if [[ -n "$checksums_file" ]]; then
	zip_basename="$(basename "$zip_file")"
	expected_sha="$(awk -v name="$zip_basename" '$2 == name || $2 == "*"name {print $1; exit}' "$checksums_file")"
	if [[ -n "$expected_sha" ]]; then
		actual_sha="$(shasum -a 256 "$zip_file" | awk '{print $1}')"
		if [[ "$actual_sha" != "$expected_sha" ]]; then
			echo "SHA-256 checksum mismatch for ${zip_basename}!" >&2
			echo "  expected: ${expected_sha}" >&2
			echo "  actual:   ${actual_sha}" >&2
			exit 1
		fi
		echo "Verified SHA-256 checksum."
	fi
fi

unpack_dir="${tmp_dir}/unpacked"
mkdir -p "$unpack_dir"
ditto -x -k "$zip_file" "$unpack_dir"

staged_app="${unpack_dir}/MicRelay.app"
if [[ ! -d "$staged_app" ]]; then
	echo "MicRelay.app not found in archive." >&2
	exit 1
fi

codesign --verify --strict "$staged_app"

if [[ "$INSTALL_DIR" == "/Applications" ]] && pgrep -x MicRelay >/dev/null 2>&1; then
	echo "Stopping running MicRelay instance..."
	osascript -e 'tell application "MicRelay" to quit' >/dev/null 2>&1 || true
	sleep 1
	pkill -x MicRelay >/dev/null 2>&1 || true
fi

mkdir -p "$INSTALL_DIR"
dest_app="${INSTALL_DIR}/MicRelay.app"
if [[ -w "$INSTALL_DIR" ]]; then
	rm -rf "$dest_app"
	ditto "$staged_app" "$dest_app"
	xattr -dr com.apple.quarantine "$dest_app" 2>/dev/null || true
else
	echo "Administrator privileges required to install into ${INSTALL_DIR}..."
	sudo rm -rf "$dest_app"
	sudo ditto "$staged_app" "$dest_app"
	sudo xattr -dr com.apple.quarantine "$dest_app" 2>/dev/null || true
fi

codesign --verify --strict "$dest_app"
echo "Installed MicRelay to ${dest_app}"

if [[ "$OPEN_AFTER" -eq 1 ]]; then
	open "$dest_app"
	echo "MicRelay launched. Grant Accessibility & Input Monitoring in the menu bar on first run."
fi
