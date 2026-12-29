#!/usr/bin/env bash
# Applies the pixel desktop: niri look, DMS theme, terminal font and the theorem game. Undo with unrice.sh.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
niri_dir=$HOME/.config/niri
ghostty=$HOME/.config/ghostty/config
theme=$HOME/.config/dms/themes/pixelMath
old=$here/backup/dms-values
desk=$here/ui/MathIntro/desk.qml
even=$here/rice/even-columns.py
mkdir -p "$here/backup" "$theme" "$HOME/.local/share/fonts/pixel"

get() { dms ipc call settings get "$1" | sed 's/^"//; s/"$//'; }
put() { [ "$(dms ipc call settings set "$1" "$2")" = SETTINGS_SET_SUCCESS ] || echo "DMS refused $1"; }

cp "$here"/fonts/*.ttf "$here"/fonts/*.otf "$HOME/.local/share/fonts/pixel/"
fc-cache -f "$HOME/.local/share/fonts"
cp "$here/rice/theme.json" "$theme/theme.json"

keys="customThemeFile currentThemeCategory currentThemeName fontFamily monoFontFamily radiusMode fixedRadius"
if [ ! -f "$old" ]; then
    for k in $keys; do printf '%s\t%s\n' "$k" "$(get "$k")"; done > "$old"
fi
put fontFamily "Departure Mono"
put monoFontFamily "Departure Mono"
put fixedRadius 0
put radiusMode fixed
put customThemeFile "$theme/theme.json"
put currentThemeCategory custom
put currentThemeName custom

# glegle instead of the Debian logo: dock launcher, profile picture and login screen.
logo=$HOME/.local/share/icons/glegle.png
mkdir -p "${logo%/*}"
cp "$here/rice/glegle.png" "$logo"
[ -f "$HOME/.face" ] && [ ! -f "$here/backup/face" ] && cp "$HOME/.face" "$here/backup/face"
cp "$here/rice/glegle.png" "$HOME/.face"
dms ipc call profile setImage "$HOME/.face" >/dev/null || true

# Dux Files instead of Nautilus. Nautilus stays installed because screen sharing depends on it.
apps=$HOME/.local/share/applications
bus=$HOME/.local/share/dbus-1/services
portal=$HOME/.config/xdg-desktop-portal
mkdir -p "$apps" "$bus" "$portal"
xdg-mime default dev.duxlabs.files.desktop inode/directory x-scheme-handler/trash
sed '/^\[Desktop Entry\]/a NoDisplay=true' /usr/share/applications/org.gnome.Nautilus.desktop > "$apps/org.gnome.Nautilus.desktop"
cp /usr/share/dbus-1/services/dev.duxlabs.files.FileManager1.service "$bus/org.freedesktop.FileManager1.service"
if [ ! -f "$portal/niri-portals.conf" ]; then
    { cat /usr/share/xdg-desktop-portal/niri-portals.conf; echo "org.freedesktop.impl.portal.FileChooser=dfiles;gtk;"; } > "$portal/niri-portals.conf"
    systemctl --user restart xdg-desktop-portal.service || true
fi

python3 -c 'import json, pathlib, sys
print(pathlib.Path(sys.argv[1]).read_text().replace("@RICE@", json.dumps(sys.argv[2], ensure_ascii=False)[1:-1]), end="")' "$here/rice/pixel.kdl" "$here" > "$niri_dir/pixel.kdl"
if ! grep -q 'math-rice' "$niri_dir/config.kdl"; then
    cp "$niri_dir/config.kdl" "$niri_dir/config.kdl.before-rice"
    {
        printf '\ninclude "pixel.kdl" // math-rice\n'
        printf 'spawn-at-startup "dms" "qs" "-p" "%s" // math-rice\n' "$desk"
    } >> "$niri_dir/config.kdl"
    niri validate >/dev/null 2>&1 || { cp "$niri_dir/config.kdl.before-rice" "$niri_dir/config.kdl"; echo "niri config rejected, restored."; exit 1; }
fi

grep -q 'even-columns' "$niri_dir/config.kdl" || printf 'spawn-at-startup "python3" "%s" // math-rice\n' "$even" >> "$niri_dir/config.kdl"

if [ -f "$ghostty" ] && ! grep -q 'math-rice' "$ghostty"; then
    printf '\n# math-rice\nfont-family = Departure Mono\n' >> "$ghostty"
fi

systemctl --user stop dms.service
python3 "$here/rice/dock-logo.py" custom "$logo" || true
systemctl --user start dms.service

pgrep -f "qs -p $desk" >/dev/null || niri msg action spawn -- dms qs -p "$desk"
pgrep -f "python3 $even" >/dev/null || niri msg action spawn -- python3 "$even"
pgrep -f "qs -p $here/ui/MathIntro/screensaver.qml" >/dev/null || niri msg action spawn -- dms qs -p "$here/ui/MathIntro/screensaver.qml"
echo "Pixel desktop applied."
pgrep -f "python3 $here/rice/info-screen-data.py" >/dev/null || niri msg action spawn -- python3 "$here/rice/info-screen-data.py"
pgrep -f "qs -p $here/ui/MathIntro/info-screen.qml" >/dev/null || niri msg action spawn -- dms qs -p "$here/ui/MathIntro/info-screen.qml"
