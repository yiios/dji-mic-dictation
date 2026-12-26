#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

lint() {
	bash -n build.sh
	bash -n scripts/validate.sh
	bash -n scripts/package.sh
	bash -n scripts/install.sh
	shfmt -d build.sh scripts/validate.sh scripts/package.sh scripts/install.sh
	shellcheck build.sh scripts/validate.sh scripts/package.sh scripts/install.sh
	plutil -lint Info.plist
	ruby -c Casks/micrelay.rb >/dev/null
	swift package dump-package >/dev/null
}

test_app() {
	swift test -c release
}

smoke_test() {
	./build.sh
	local app=.build/MicRelay.app
	codesign --verify --strict "$app"
	local binary="$app/Contents/MacOS/MicRelay"
	test -x "$binary"
	test "$(find "$app/Contents/MacOS" -type f | wc -l)" -eq 1
	test -f "$app/Contents/Resources/AppIcon.icns"
	test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$app/Contents/Info.plist")" = "AppIcon"
	test "$(find "$app/Contents/Resources/MenuBar" -name '*.pdf' | wc -l | tr -d ' ')" -ge 6
	otool -L "$binary" | awk 'NR > 1 && $1 !~ /^\/(System\/Library|usr\/lib)\// {print "Unexpected dependency", $1; failed=1} END {exit failed}'
	local report
	report=$("$binary" --diagnose)
	printf '%s\n' "$report"
	grep -q '^DJI=' <<<"$report"
	grep -q '^spokenly history=' <<<"$report"
	grep -q '^typeless history=' <<<"$report"
}

case "${1:-all}" in
lint) lint ;;
test) test_app ;;
smoke) smoke_test ;;
all)
	lint
	test_app
	smoke_test
	;;
*)
	echo "usage: scripts/validate.sh [lint|test|smoke|all]" >&2
	exit 1
	;;
esac
