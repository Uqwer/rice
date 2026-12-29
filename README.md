# Pixel math rice

![Desktop with draggable German math questions and answers over a monochrome landscape](screenshots/desktop.png)

A monochrome desktop for [niri](https://github.com/Uqwer/niri) 26.04 and
DankMaterialShell 2.2.1. Windows assemble from blocks and crumble as they close.
The desktop doubles as a theorem matching game. **Mod+E** evens out window
columns and **Mod+Alt+S** starts the ASCII screensaver.

## Screenshots

These are isolated captures of the desktop and login components. Click any
image for the full 1920 × 1080 view.

| Fourier series on the desktop | Fourier screensaver |
| --- | --- |
| [![Square waves forming behind the math cards](screenshots/waves.png)](screenshots/waves.png) | [![Fourier contours tracing the Glegle drawing](screenshots/saver.png)](screenshots/saver.png) |
| **Login background** | **Lock screen background** |
| [![Theorem and proof cards framing the login area](screenshots/field.png)](screenshots/field.png) | [![Rotating torus drawn with ASCII characters](screenshots/lock.png)](screenshots/lock.png) |

<details>
<summary>Firefox new tab artwork</summary>

![Monochrome math background](firefox/chrome/math-page.png)

</details>

## Try it

With DMS and its QuickShell runtime installed, preview the greeter in a window:

```sh
git clone https://github.com/Uqwer/rice.git
cd rice
dms qs -p "$PWD/ui/MathIntro/preview.qml"
```

## Reproduce the desktop

Use an existing niri + DMS session with Python 3, Ghostty, Fontconfig and
systemd user services. Keep the checkout in place: niri launches files from it.
Back up existing dotfiles first. Prepare a temporary copy for review:

```sh
stage=$(mktemp -d)
cp -r config/. "$stage/"
sed -i "s|@RICE@|$PWD|g" "$stage/niri/"{config,pixel}.kdl
sed -i "s|@HOME@|$HOME|g" "$stage/dms/settings.json"
niri validate -c "$stage/niri/config.kdl"
echo "$stage"
```

These Bash commands assume ordinary paths without sed or KDL special characters.
Review the staged files, then merge the desired directories into `~/.config`
while DMS is stopped. Install the fonts from `fonts/` in `~/.local/share/fonts/`,
copy `rice/glegle.png` to `~/.local/share/icons/glegle.png`, run `fc-cache -f`
and `systemctl --user daemon-reload`, then log back in.

- Adjust `niri/dms/outputs.kdl`, `niri/config.kdl`, `dms/monitors.json` and
  `ui/MathIntro/{desk,info-screen}.qml` for your displays. The sidebar uses
  `DP-3`; the second display is `HDMI-A-1`.
- The info screen shows Graz weather, headlines, system stats and **local
  calendar events**. It reads matching exports in Documents and Downloads,
  Evolution's calendar and an optional `~/.config/math-info/studo-ical-url`.
  Remove both `info-screen` startup lines to disable it.
- The DMS service override selects the bundled shell with the custom lock screen
  and weather widget. Optional integrations: [Jarvis](https://github.com/Uqwer/opencode-jarvis),
  [Wallpaper Engine plugin](https://github.com/sgtaziz/dms-wallpaperengine)
  (revision in `plugins.lock.json`), Dux Files, Satty and clocktui.
  Workshop scenes and external applications are separate downloads.
- For Firefox, copy `firefox/chrome/` into your profile, enable
  `toolkit.legacyUserProfileCustomizations.stylesheets` in `about:config` and restart.

## Greeter and scripts

`ui/MathIntro/` is the latest desktop and greeter source. `greeter-installed/`
preserves the earlier login version: substitute it for `MathIntro/` in a copy
of `ui/` to use the original theorem/proof deck. Rendered assets are included.
`build-cards.py` uses the bundled Analysis 1 material from math.grazer.net,
pdfLaTeX, Poppler and ImageMagick. The image generators use Pillow, NumPy and contourpy.

`install.sh` is optional and changes **system login** via sudo. It expects
greetd configured with `/usr/bin/dms-greeter` and a free
`/usr/local/share/dms-greeter-math` directory. Back up greetd and ensure TTY
access first. `uninstall.sh` removes the override. If skipping the greeter,
remove the `math-login-reveal` line from the staged niri config.

`rice.sh` is an alternative for applying just the theme to an existing setup.
It requires Dux Files and Nautilus, changes the profile image, MIME defaults,
portal and desktop entries, and restarts DMS. `unrice.sh` only partially
reverts these changes; keep your own backups.

## Sources

The compositor fork tracks [niri-wm/niri](https://github.com/niri-wm/niri).
Desktop customizations live here. Bundled components include
[DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell),
[Dux Greeter](https://github.com/duxlabs-dev/dux-greeter/tree/277dc5f5f8c76681e2ff7c2a1e6829b8dd374c02)
and Dux QML Common (`e34fbea8`). See `licenses/`, `fonts/` and the embedded
asset directories for upstream notices.
