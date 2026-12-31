#!/bin/bash
# Regenerates the App Store screenshots into tmp/store/:
#
#   iphone-medium/  1206x2622  iPhone with Dynamic Island (medium display)
#   iphone-6.9/     1320x2868  iPhone with Dynamic Island (large display)
#   ipad-13/        2064x2752  iPad 13"
#
# Usage: store-screenshots/generate.sh
#
# It temporarily patches the app to expose the screenshot states (harness.py),
# builds that for the simulator, restores the sources, captures each state on an
# iPhone and an iPad simulator, and composes the final images (compose.swift).
# Pick other simulators with IPHONE_SIM and IPAD_SIM. The iPhone one has to be a
# 1206x2622 device for the raw captures to match the medium display size.
set -euo pipefail
cd "$(dirname "$0")/.."

IPHONE_SIM="${IPHONE_SIM:-iPhone 17 Pro}"
IPAD_SIM="${IPAD_SIM:-iPad Pro 13 (18.5)}"
OUT=tmp/store
BACKUP=$OUT/backup
APP=tmp/build/Build/Products/Debug-iphonesimulator/MoneyGroove.app

if [ -d "$BACKUP" ]; then
    echo "$BACKUP exists, so an earlier run did not finish." >&2
    echo "Copy its two files back into moneygroove/, delete it, and run again." >&2
    exit 1
fi

mkdir -p "$BACKUP" "$OUT/raw"
cp moneygroove/MoneyGrooveApp.swift moneygroove/ContentView.swift "$BACKUP/"
restore() {
    cp "$BACKUP/MoneyGrooveApp.swift" "$BACKUP/ContentView.swift" moneygroove/
    rm -rf "$BACKUP"
}
trap restore EXIT

python3 store-screenshots/harness.py
xcodebuild -quiet -project MoneyGroove.xcodeproj -scheme MoneyGroove -configuration Debug \
    -destination "platform=iOS Simulator,name=$IPHONE_SIM" -derivedDataPath tmp/build build

# The patched sources are only needed for the build
restore
trap - EXIT

capture() {
    local sim="$1" prefix="$2"
    local was_booted=1
    if ! xcrun simctl list devices booted | rg -qF "$sim ("; then
        was_booted=0
        xcrun simctl boot "$sim"
    fi
    xcrun simctl bootstatus "$sim" > /dev/null
    xcrun simctl ui "$sim" appearance dark
    xcrun simctl status_bar "$sim" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
    xcrun simctl install "$sim" "$APP"

    shot() {
        local name="$1"
        shift
        xcrun simctl launch --terminate-running-process "$sim" net.kodare.MoneyGroove "$@" > /dev/null
        sleep 5
        xcrun simctl io "$sim" screenshot "$OUT/raw/${prefix}_$name.png" 2> /dev/null
    }
    shot main
    shot scrub --store-scrub 5
    shot form --store-form
    shot home --store-home

    xcrun simctl status_bar "$sim" clear
    if [ "$was_booted" = 0 ]; then
        xcrun simctl shutdown "$sim"
    fi
}

capture "$IPHONE_SIM" iphone
capture "$IPAD_SIM" ipad

swift store-screenshots/compose.swift
