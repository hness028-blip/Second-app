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
