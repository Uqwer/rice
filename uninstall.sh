#!/usr/bin/env bash
# Restores the normal DMS login screen.
set -euo pipefail
dest=/usr/local/share/dms-greeter-math
greetd=${GREETD:-/etc/greetd/config.toml}
niri=${NIRI:-$HOME/.config/niri/config.kdl}
sudo=${SUDO-sudo}

$sudo sed -i "s| -c $dest||" "$greetd"
sed -i '/math-login-reveal/d' "$niri"
if [ -d "$dest" ]; then
    $sudo mv -T --no-clobber "$dest" "$dest.backup-$(date +%s)"
fi
echo "Removed. The normal login screen is back."
