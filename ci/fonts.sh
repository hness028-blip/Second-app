#!/bin/sh
# extra name fonts (Google Fonts, OFL); if a download fails the build still works (Anton copy)
get() { curl -fsSL --max-time 30 -o "fonts/$2" "https://raw.githubusercontent.com/google/fonts/main/ofl/$1/$2" || cp fonts/Anton-Regular.ttf "fonts/$2"; }
get greatvibes GreatVibes-Regular.ttf
get pacifico Pacifico-Regular.ttf
get audiowide Audiowide-Regular.ttf
get bungee Bungee-Regular.ttf
get righteous Righteous-Regular.ttf
get monoton Monoton-Regular.ttf
get lobster Lobster-Regular.ttf
ls -la fonts
for f in assets_b64/*.b64; do base64 -d "$f" > "assets/$(basename "$f" .b64).webp"; done
ls -la assets/wg_club*.webp
