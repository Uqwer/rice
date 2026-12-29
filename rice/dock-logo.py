#!/usr/bin/env python3
"""Sets the dock launcher logo: dock-logo.py <mode> [image]. DMS must be stopped, it rewrites the file while running."""
import json, pathlib, sys

path = pathlib.Path.home() / ".config/dms/settings.json"
data = json.loads(path.read_text())
for dock in data.get("dockConfigs", []):
    dock["launcherLogoMode"] = sys.argv[1]
    dock["launcherLogoCustomPath"] = sys.argv[2] if len(sys.argv) > 2 else ""
text = json.dumps(data, indent=2, ensure_ascii=False)
with path.open("r+") as f:  # in place, so the greeter keeps its read permission
    f.write(text)
    f.truncate()
