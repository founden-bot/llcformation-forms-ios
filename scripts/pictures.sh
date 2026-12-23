#!/bin/bash
# App Store pictures of the app in every language it speaks: pictures.sh <raw folder>, one folder per listing language (store/picture-words.json).
set -euo pipefail
OUT=$1
DEVICE=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
c=[x for rt,xs in d.items() if "iOS" in rt for x in xs if "Pro Max" in x["name"]]
c.sort(key=lambda x:x["name"])
print(c[-1]["udid"])')
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$DEVICE" build/sim/Build/Products/Release-iphonesimulator/TaxForms.app
shot() { local lang=$1 out=$2 wait=$3; shift 3; xcrun simctl launch --terminate-running-process "$DEVICE" cc.llcformation.forms -AppleLanguages "($lang)" -demo "$@" > /dev/null; sleep "$wait"; xcrun simctl io "$DEVICE" screenshot "$out" 2> /dev/null; }
shot en /tmp/warmup.png 25 -done w9 -signed
for listing in $(python3 -c 'import json; print(*json.load(open("store/picture-words.json")))'); do
  mkdir -p "$OUT/$listing"
  lang=$listing; [ "$listing" = es-MX ] && lang=es-US
  if [ "$listing" = es-MX ]; then
    shot $lang "$OUT/$listing/01-done.png" "${SHOT_WAIT:-8}" -done w9 -signed
    shot $lang "$OUT/$listing/03-w9.png" "${SHOT_WAIT:-8}" -open w9
    shot $lang "$OUT/$listing/04-sign.png" "${SHOT_WAIT:-8}" -done w9 -signing
    shot $lang "$OUT/$listing/05-nec.png" "${SHOT_WAIT:-8}" -done nec
  else
    shot $lang "$OUT/$listing/11-questions.png" "${SHOT_WAIT:-8}" -open w8ben
  fi
  shot $lang "$OUT/$listing/02-forms.png" "${SHOT_WAIT:-8}"
  shot $lang "$OUT/$listing/10-w8ben.png" "${SHOT_WAIT:-8}" -done w8ben
  echo "$listing $(ls "$OUT/$listing" | wc -l | tr -d ' ')"
done
