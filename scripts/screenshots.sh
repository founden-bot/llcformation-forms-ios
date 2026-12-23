#!/bin/bash
# App Store screenshots from the iPhone simulator (6.9" Pro Max, 1320 x 2868).
set -euo pipefail
mkdir -p build/screenshots
DEVICE=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
c=[x for rt,xs in d.items() if "iOS" in rt for x in xs if "Pro Max" in x["name"]]
c.sort(key=lambda x:x["name"])
print(c[-1]["udid"])')
echo "Simulator $DEVICE"
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$DEVICE" build/sim/Build/Products/Release-iphonesimulator/TaxForms.app
shot() { local out=$1; shift; xcrun simctl launch --terminate-running-process "$DEVICE" cc.llcformation.forms -demo "$@"; sleep "${SHOT_WAIT:-12}"; xcrun simctl io "$DEVICE" screenshot "build/screenshots/$out.png"; }
shot 00-warmup -done w9 -signed
rm build/screenshots/00-warmup.png
shot 01-done -done w9 -signed
shot 02-forms
shot 03-w9 -open w9
shot 04-sign -done w9 -signing
shot 05-nec -done nec
shot 06-saved -tab saved -signed
shot 07-ss4 -done ss4
shot 08-s-corp -open f2553
shot 09-about -tab about
shot 10-w8ben -done w8ben
shot 11-w8ben-questions -open w8ben
sips -g pixelWidth -g pixelHeight build/screenshots/*.png
