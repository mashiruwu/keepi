#!/bin/bash
# Draws the App Store images (iPhone 6.9", 1320 x 2868, or iPad 13", 2064 x 2752, by the photo) from the photos capture.sh took.
# Usage: compose.sh <screens-dir> <out-dir>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
# The frog is the app's own drawing, held still.
{ echo 'import SwiftUI'
  awk '/^enum FrogMood/,/^}/' "$here/../../Keepi/DesignSystem/KeepiArtwork.swift"
  awk '/^struct FrogMascot/,/^}/' "$here/../../Keepi/DesignSystem/KeepiArtwork.swift"
  awk '/^func sparkle/,/^}/' "$here/../../Keepi/DesignSystem/KeepiArtwork.swift"
} > "$work/Mascot.swift"
grep -q 'struct FrogMascot' "$work/Mascot.swift"
xcrun swiftc -parse-as-library -O "$here/Artwork.swift" "$work/Mascot.swift" -o "$work/compose"
"$work/compose" "$here/content.json" "$@"
