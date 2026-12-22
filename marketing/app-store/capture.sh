#!/bin/bash
# Photographs the app for the App Store, one scene at a time, in each language.
# Usage: capture.sh <simulator-udid> <app-path> <out-dir> [en,pt-BR,es]
# Needs a Debug build: -mockData and -screenshotScene only work there.
set -euo pipefail
sim="$1"; app="$2"; out="$3"; langs="${4:-en,pt-BR,es}"
bundle=$(defaults read "$app/Info.plist" CFBundleIdentifier)
xcrun simctl boot "$sim" 2>/dev/null || true
xcrun simctl bootstatus "$sim" -b >/dev/null
xcrun simctl status_bar "$sim" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 --operatorName ""
xcrun simctl install "$sim" "$app"
mkdir -p "$out"

wait_and_shoot() { # waits until the app has drawn something, then saves the screen
  local file="$1"
  for _ in $(seq 1 30); do
    sleep 1
    xcrun simctl io "$sim" screenshot "$file" >/dev/null 2>&1
    python3 -c "import sys;from PIL import Image;im=Image.open(sys.argv[1]).convert('L');w,h=im.size;im=im.crop((0,h//4,w,h*3//4)).resize((40,40));sys.exit(0 if len(set(im.getdata()))>25 else 1)" "$file" && { sleep 3; xcrun simctl io "$sim" screenshot "$file" >/dev/null 2>&1; return; }
  done
  echo "blank: $file" >&2
}

IFS=, read -ra list <<< "$langs"
for lang in "${list[@]}"; do
  locale=$(echo "$lang" | sed 's/-/_/'); [ "$lang" = en ] && locale=en_US; [ "$lang" = es ] && locale=es_ES
  for shot in today reflect insights journal today-dark; do
    scene="${shot%-dark}"
    [ "$shot" = today-dark ] && xcrun simctl ui "$sim" appearance dark || xcrun simctl ui "$sim" appearance light
    xcrun simctl terminate "$sim" "$bundle" 2>/dev/null || true
    xcrun simctl launch "$sim" "$bundle" -AppleLanguages "($lang)" -AppleLocale "$locale" \
      -mockData -screenshotScene "$scene" >/dev/null
    wait_and_shoot "$out/$lang-$shot.png"
    echo "$out/$lang-$shot.png"
  done
done
xcrun simctl ui "$sim" appearance light
