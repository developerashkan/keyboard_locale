#!/usr/bin/env bash
# Boots an iPhone simulator with the English and Arabic keyboards enabled and
# the software keyboard showing, runs the integration tests on it, and takes a
# screenshot every two seconds so the keyboard can be checked by eye.
set -euo pipefail

shots="${1:-build/ios-shots}"
mkdir -p "$shots"

# Show the on-screen keyboard instead of treating the Mac keyboard as attached.
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false

udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
for runtime in sorted(devices, reverse=True):
    if "iOS" not in runtime:
        continue
    for d in devices[runtime]:
        if d["name"].startswith("iPhone"):
            print(d["udid"]); sys.exit(0)
sys.exit(1)')
echo "simulator: $udid"

xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
xcrun simctl spawn "$udid" defaults write -g AppleKeyboards -array \
  "en_US@sw=QWERTY;hw=Automatic" "ar@sw=Arabic;hw=Automatic" "emoji@sw=Emoji"
xcrun simctl spawn "$udid" defaults write -g AppleKeyboardsExpanded -bool true
xcrun simctl spawn "$udid" defaults write com.apple.Preferences KeyboardsCurrentAndNext -array \
  "en_US@sw=QWERTY;hw=Automatic" "ar@sw=Arabic;hw=Automatic"

( i=0; while true; do
    xcrun simctl io "$udid" screenshot "$shots/$(printf '%03d' $i).png" >/dev/null 2>&1 || true
    i=$((i + 1)); sleep 2
  done ) &
shooter=$!
trap 'kill $shooter 2>/dev/null || true' EXIT

flutter test integration_test -d "$udid" --dart-define=KL_SECOND=ar
