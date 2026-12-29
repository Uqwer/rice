#!/usr/bin/env bash
# Installs the pixel maths login screen. Run as your normal user; asks for sudo.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
dest=/usr/local/share/dms-greeter-math
greetd=${GREETD:-/etc/greetd/config.toml}
niri=${NIRI:-$HOME/.config/niri/config.kdl}
sudo=${SUDO-sudo}

[ "$(id -u)" -ne 0 ] || { echo "Run this without sudo."; exit 1; }
grep -qE '^command = "/usr/bin/dms-greeter ' "$greetd" || { echo "Unexpected greeter command in $greetd, nothing changed."; exit 1; }

[ ! -e "$dest" ] || { echo "Back up and move $dest before installing."; exit 1; }
$sudo mkdir "$dest"
$sudo cp -r "$here/ui/." "$dest/"
$sudo chmod -R a+rX "$dest"

if ! grep -qF -- "-c $dest" "$greetd"; then
    $sudo cp "$greetd" "$greetd.before-math"
    $sudo sed -i -E "s|^(command = \"/usr/bin/dms-greeter [^\"]*)\"|\1 -c $dest\"|" "$greetd"
fi

if ! grep -q 'math-login-reveal' "$niri"; then
    cp "$niri" "$niri.before-math"
    printf '\nspawn-at-startup "dms" "qs" "-p" "%s/MathIntro/reveal.qml" // math-login-reveal\n' "$dest" >> "$niri"
    niri validate -c "$niri" || { cp "$niri.before-math" "$niri"; echo "niri config rejected, restored."; exit 1; }
fi
echo "Installed. You will see it at the next login."
