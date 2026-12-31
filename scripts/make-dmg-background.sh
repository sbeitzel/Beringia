#!/bin/bash
# Regenerates the disk image's window background in dmg/ (SVG source, PNGs, and the TIFF Finder uses).
# Needs rsvg-convert (brew install librsvg). The results are checked in, so releases don't need it.
# Layout must match create-dmg.sh: 600x400 window, 128pt icons at (150,205) and (450,205).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
command -v rsvg-convert >/dev/null || die "rsvg-convert not found (brew install librsvg)"
SVG="$REPO_ROOT/dmg/background.svg"; PNG_1X="$REPO_ROOT/dmg/background.png"
PNG_2X="$REPO_ROOT/dmg/background@2x.png"; TIFF="$REPO_ROOT/dmg/background.tiff"

cat > "$SVG" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="600" height="400" viewBox="0 0 600 400">
  <defs>
    <linearGradient id="panel" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0"   stop-color="#fbfbfc"/>
      <stop offset="0.5" stop-color="#f2f2f4"/>
      <stop offset="1"   stop-color="#e7e7ea"/>
    </linearGradient>
    <linearGradient id="arrow" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#9a9aa0"/>
      <stop offset="1" stop-color="#5c5c62"/>
    </linearGradient>
  </defs>

  <!-- Background panel -->
  <rect x="0" y="0" width="600" height="400" fill="url(#panel)"/>


  <!-- Title -->
  <text x="300" y="94" text-anchor="middle"
        font-family="Helvetica Neue, Helvetica, Arial, sans-serif"
        font-size="34" font-weight="600" fill="#2b2b2e">Beringia</text>

  <!-- Arrow from the app toward Applications, centered at (300, 205) -->
  <g fill="url(#arrow)">
    <path d="M 262 197 H 320 V 185 L 348 205 L 320 225 V 213 H 262 Z"/>
  </g>

  <!-- Install hint -->
  <text x="300" y="360" text-anchor="middle"
        font-family="Helvetica Neue, Helvetica, Arial, sans-serif"
        font-size="15" fill="#8a8a90">Drag Beringia into your Applications folder</text>
</svg>
SVG

# --- 2. Render @1x and @2x --------------------------------------------------
echo "==> Rendering background PNGs"
rsvg-convert --width 600  --height 400 "$SVG" --output "$PNG_1X"
rsvg-convert --width 1200 --height 800 "$SVG" --output "$PNG_2X"

# --- 3. Bundle into a multi-resolution TIFF ---------------------------------
# tiffutil pairs the images by resolution; -cathidpicheck asserts the second is
# exactly 2x the first so Finder treats it as the @2x rendition.
echo "==> Building multi-resolution TIFF"
tiffutil -cathidpicheck "$PNG_1X" "$PNG_2X" -out "$TIFF" >/dev/null

echo
echo "==> DMG background written:"
echo "    $SVG"
echo "    $PNG_1X"
echo "    $PNG_2X"
echo "    $TIFF"
