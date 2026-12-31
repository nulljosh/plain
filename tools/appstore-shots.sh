#!/bin/bash
# Takes the App Store screenshots on fresh simulators and puts them in screenshots/appstore/. Uploads nothing.
# Needs Xcode 26 and xcodegen, so it runs on a GitHub Actions Mac: bash tools/appstore-shots.sh
set -euo pipefail
cd "$(dirname "$0")/.."
(cd ios && xcodegen generate)
tmp=$(mktemp -d)
id=
trap 'if [ -n "$id" ]; then xcrun simctl delete "$id" || true; fi; rm -rf "$tmp"' EXIT

# take <folder> <simulator> <width> <height>: the old shots are replaced only when all five new ones are the right size.
take() {
  local out="$tmp/$1" f apps
  mkdir -p "$out"
  id=$(xcrun simctl create "Plain shots" "$2")
  xcrun simctl bootstatus "$id" -b
  xcrun simctl ui "$id" appearance light
  xcrun simctl status_bar "$id" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
  local build=(-project ios/Plain.xcodeproj -scheme Shots -destination "id=$id" -derivedDataPath "$tmp/dd"
    CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- PROVISIONING_PROFILE_SPECIFIER=)
  xcodebuild build-for-testing -quiet "${build[@]}"
  # Where this simulator keeps every app's own files. The test finds Plain's in there and puts its samples in it.
  apps="$HOME/Library/Developer/CoreSimulator/Devices/$id/data/Containers/Data/Application"
  if ! TEST_RUNNER_APPS_DIR="$apps" TEST_RUNNER_SHOTS_DIR="$out" xcodebuild test-without-building "${build[@]}" > "$out/test.log" 2>&1; then
    tail -40 "$out/test.log"
    mkdir -p failed && cp -R "$out" failed/   # what was on screen, for the cloud Mac's artifact
    for f in "$HOME/Library/Logs/DiagnosticReports/"Plain-*.ips; do   # why Plain crashed, if it did
      [ -f "$f" ] || continue
      cp "$f" failed/
      head -n 150 "$f"
    done
    exit 1
  fi
  xcrun simctl delete "$id"; id=
  for f in "screenshots/appstore/$1"/*.png; do
    f="$out/$(basename "$f")"
    [ "$(sips -g pixelWidth -g pixelHeight "$f" | awk '/pixel/ {print $2}' | xargs)" = "$3 $4" ] || { echo "missing or wrong size: $f"; exit 1; }
  done
  cp "$out"/*.png "screenshots/appstore/$1/"
}

take iphone-6.5 "iPhone 14 Plus" 1284 2778
take ipad-12.9 "iPad Pro (12.9-inch) (6th generation)" 2048 2732
