#!/usr/bin/env bash
# Restores the look from before rice.sh.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
old=$here/backup/dms-values
desk=$here/ui/MathIntro/desk.qml

pkill -f "qs -p $desk" || true
pkill -f "python3 $here/rice/even-columns.py" || true
pkill -f "qs -p $here/ui/MathIntro/screensaver.qml" || true
sed -i '/math-rice/d' "$HOME/.config/niri/config.kdl"
rm -f "$HOME/.config/niri/pixel.kdl"
[ -f "$HOME/.config/ghostty/config" ] && sed -i '/^# math-rice$/,+1d' "$HOME/.config/ghostty/config"
if [ -f "$old" ]; then
    while IFS=$'\t' read -r k v; do dms ipc call settings set "$k" "$v" >/dev/null; done < "$old"
    rm "$old"
fi
systemctl --user stop dms.service
python3 "$here/rice/dock-logo.py" os || true
systemctl --user start dms.service
if [ -f "$here/backup/face" ]; then
    cp "$here/backup/face" "$HOME/.face"
    dms ipc call profile setImage "$HOME/.face" >/dev/null || true
    rm "$here/backup/face"
fi
rm -f "$HOME/.local/share/applications/org.gnome.Nautilus.desktop" \
    "$HOME/.local/share/dbus-1/services/org.freedesktop.FileManager1.service" \
    "$HOME/.config/xdg-desktop-portal/niri-portals.conf"
systemctl --user restart xdg-desktop-portal.service || true
echo "Previous look restored."
pkill -f "python3 $here/rice/info-screen-data.py" || true
pkill -f "qs -p $here/ui/MathIntro/info-screen.qml" || true
