#!/usr/bin/env python3
"""Collects data for the monochrome information screen: weather, news, calendar and system stats."""
import csv
import glob
import html
import json
import os
import re
import shutil
import subprocess
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

OUT = Path.home() / ".local/state/math-info/info.json"
TZ = ZoneInfo("Europe/Vienna")
GRAZ = (47.0707, 15.4395)
UA = "Mozilla/5.0 (X11; Linux x86_64) math-info-screen/1.0"


def fetch(url, timeout=8):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode("utf-8", "replace")


# ---------------- weather ----------------

WMO = {
    0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Cloudy",
    45: "Fog", 48: "Rime fog", 51: "Light drizzle", 53: "Drizzle", 55: "Dense drizzle",
    56: "Freezing drizzle", 57: "Freezing drizzle", 61: "Light rain", 63: "Rain", 65: "Heavy rain",
    66: "Freezing rain", 67: "Freezing rain", 71: "Light snow", 73: "Snow", 75: "Heavy snow",
    77: "Snow grains", 80: "Rain showers", 81: "Rain showers", 82: "Heavy showers",
    85: "Snow showers", 86: "Snow showers", 95: "Thunderstorm", 96: "Thunderstorm", 99: "Thunderstorm",
}


def weather():
    q = urllib.parse.urlencode({
        "latitude": GRAZ[0], "longitude": GRAZ[1],
        "current": "temperature_2m,weather_code,relative_humidity_2m",
        "daily": "temperature_2m_max,temperature_2m_min,weather_code,precipitation_probability_max",
        "timezone": "Europe/Vienna", "forecast_days": 4,
    })
    d = json.loads(fetch("https://api.open-meteo.com/v1/forecast?" + q))
    cur = d["current"]
    daily = d["daily"]
    days = []
    for i, day in enumerate(daily["time"]):
        dt = datetime.strptime(day, "%Y-%m-%d")
        days.append({
            "day": dt.strftime("%a").upper(),
            "min": round(daily["temperature_2m_min"][i]),
            "max": round(daily["temperature_2m_max"][i]),
            "prob": daily.get("precipitation_probability_max", [0] * 10)[i] or 0,
            "desc": WMO.get(daily["weather_code"][i], "Cloudy"),
        })
    return {
        "temp": round(cur["temperature_2m"]),
        "desc": WMO.get(cur["weather_code"], "Cloudy"),
        "humidity": round(cur.get("relative_humidity_2m", 0)),
        "days": days,
    }


# ---------------- news ----------------

def rss_items(url, limit):
    root = ET.fromstring(fetch(url))
    out = []
    for item in root.iter("item"):
        title = item.findtext("title") or ""
        title = html.unescape(re.sub(r"<[^>]+>", "", title)).strip()
        if title:
            out.append(title)
        if len(out) >= limit:
            break
    return out


def news():
    items = []
    try:
        for t in rss_items("https://rss.orf.at/steiermark.xml", 5):
            items.append({"tag": "ORF", "title": t})
    except Exception:
        pass
    try:
        for t in rss_items("https://hnrss.org/frontpage", 4):
            items.append({"tag": "HN", "title": t})
    except Exception:
        pass
    return {"source": "ORF STMK + HN", "items": items[:9]}


# ---------------- calendar ----------------

def unfold(text):
    return re.sub(r"\r?\n[ \t]", "", text)


def ics_unescape(s):
    return (s.replace("\\n", " ").replace("\\N", " ").replace("\\,", ",")
             .replace("\\;", ";").replace("\\\\", "\\")).strip()


def parse_dt(value, params):
    value = value.strip()
    tzname = ""
    for part in params.split(";"):
        if part.upper().startswith("TZID="):
            tzname = part.split("=", 1)[1].strip('"')
    tz = TZ
    if "W. Europe Standard Time" in tzname:
        tz = TZ
    elif tzname:
        try:
            tz = ZoneInfo(tzname)
        except Exception:
            tz = TZ
    try:
        if value.endswith("Z"):
            dt = datetime.strptime(value, "%Y%m%dT%H%M%SZ").replace(tzinfo=timezone.utc)
        elif "T" in value:
            dt = datetime.strptime(value, "%Y%m%dT%H%M%S").replace(tzinfo=tz)
        else:
            dt = datetime.strptime(value, "%Y%m%d").replace(tzinfo=tz)
        return dt, ("T" not in value)
    except Exception:
        return None, False


def parse_ics(path, tag):
    try:
        text = unfold(Path(path).read_text(encoding="utf-8", errors="replace"))
    except Exception:
        return []
    events = []
    for block in re.findall(r"BEGIN:VEVENT(.*?)END:VEVENT", text, re.S):
        props = {}
        for line in block.splitlines():
            if ":" not in line:
                continue
            left, right = line.split(":", 1)
            key = left.split(";", 1)[0].upper()
            if key == "DTSTART":
                dt, allday = parse_dt(right, left)
                if dt:
                    props["_start"] = dt
                    props["_allday"] = allday
            elif key in ("DTEND", "SUMMARY", "LOCATION"):
                props[key] = right
        if "_start" not in props:
            continue
        start = props["_start"].astimezone(TZ)
        end = None
        if "DTEND" in props:
            dt, _ = parse_dt(props["DTEND"], "")
            if dt:
                end = dt.astimezone(TZ)
        summary = ics_unescape(props.get("SUMMARY", ""))
        location = ics_unescape(props.get("LOCATION", ""))
        events.append({
            "start": start, "end": end, "allday": props.get("_allday", False),
            "summary": summary, "location": location, "tag": tag,
        })
    return events


def canon_title(s):
    s = s.lower()
    s = re.sub(r"\b(vo|ue|vu|tu|se|ks|standardgruppe|pruefung|prufung)\b", " ", s)
    s = re.sub(r"[^a-z0-9]+", " ", s).strip()
    return " ".join(s.split()[:4])


def parse_personal_csv(path, tag):
    """Parses the semicolon separated Studo/UNIGRAZonline personal timetable CSV exports."""
    events = []
    try:
        text = Path(path).read_text(encoding="latin-1", errors="replace")
    except Exception:
        return events
    rows = csv.reader(text.splitlines(), delimiter=";")
    header = next(rows, None)
    if not header:
        return events
    cols = [h.strip().upper() for h in header]
    def idx(name):
        return cols.index(name) if name in cols else None
    i_date, i_from, i_to = idx("DATUM"), idx("VON"), idx("BIS")
    i_title, i_local = idx("TITEL"), idx("ORT")
    i_type, i_event, i_note = idx("LV_ART"), idx("EREIGNIS_TYP"), idx("ANMERKUNG")
    if i_date is None or i_title is None:
        return events
    for row in rows:
        if not row or len(row) <= max(i_date, i_title):
            continue
        def val(i):
            return row[i].strip() if i is not None and i < len(row) else ""
        try:
            day = datetime.strptime(val(i_date), "%d.%m.%Y").replace(tzinfo=TZ)
        except Exception:
            continue
        von, bis = val(i_from), val(i_to)
        if not von:
            continue
        try:
            hh, mm = map(int, von.split(":")[:2])
            start = day.replace(hour=hh, minute=mm)
        except Exception:
            continue
        end = None
        if bis:
            try:
                hh, mm = map(int, bis.split(":")[:2])
                end = day.replace(hour=hh, minute=mm)
            except Exception:
                end = None
        title = val(i_title)
        if val(i_type):
            title = title + " " + val(i_type)
        if val(i_event) and val(i_event).lower() not in ("abhaltung",):
            title = title + " / " + val(i_event)
        events.append({
            "start": start, "end": end, "allday": False,
            "summary": title, "location": val(i_local), "tag": tag,
        })
    return events


def personal_csv_files():
    files = []
    for pattern in (str(Path.home() / "Documents/personal_*.csv"),
                    str(Path.home() / "Downloads/personal_*.csv")):
        files.extend(glob.glob(pattern))
    # Drop exact duplicate paths and sort newest first by mtime
    unique = []
    for f in files:
        real = str(Path(f).resolve())
        if real not in unique:
            unique.append(real)
    return sorted(unique, key=lambda p: Path(p).stat().st_mtime, reverse=True)


def latest_studo_export():
    candidates = []
    for pattern in (str(Path.home() / "Documents/export_*.ics"),
                    str(Path.home() / "Downloads/export_*.ics")):
        candidates.extend(glob.glob(pattern))
    if not candidates:
        return None
    return max(candidates, key=lambda p: Path(p).stat().st_mtime)


def calendar(now):
    events = []
    sources = []
    st = None
    url_file = Path.home() / ".config/math-info/studo-ical-url"
    if url_file.exists():
        url = url_file.read_text(encoding="utf-8", errors="replace").strip()
        if url:
            try:
                cache = Path.home() / ".local/state/math-info/studo.ics"
                cache.parent.mkdir(parents=True, exist_ok=True)
                cache.write_text(fetch(url), encoding="utf-8")
                st = str(cache)
            except Exception:
                if (Path.home() / ".local/state/math-info/studo.ics").exists():
                    st = str(Path.home() / ".local/state/math-info/studo.ics")
            sources.append("studo feed")
    if not st:
        st = latest_studo_export()
        if st:
            sources.append(Path(st).name)
    if st:
        events.extend(parse_ics(st, "U"))

    csvs = personal_csv_files()
    for f in csvs:
        events.extend(parse_personal_csv(f, "U"))
    if csvs:
        sources.append(f"{len(csvs)} CSV")

    local = Path.home() / ".local/share/evolution/calendar/system/calendar.ics"
    if local.exists():
        events.extend(parse_ics(local, "L"))

    day_start = now.astimezone(TZ).replace(hour=0, minute=0, second=0, microsecond=0)
    cutoff_past = now.astimezone(TZ) - timedelta(minutes=30)
    upcoming = []
    seen = set()
    for ev in events:
        if not ev["summary"]:
            continue
        if ev["start"] < (day_start if ev["allday"] else cutoff_past):
            continue
        if ev["start"] > now.astimezone(TZ) + timedelta(days=120):
            continue
        key = (ev["start"].astimezone(TZ).isoformat(), canon_title(ev["summary"]))
        if key in seen:
            continue
        seen.add(key)
        start = ev["start"].astimezone(TZ)
        if ev["allday"]:
            when = start.strftime("%a %d %b").upper() + "  ALL DAY"
        else:
            when = start.strftime("%a %d %b  %H:%M").upper()
        upcoming.append((ev["start"], {
            "when": when,
            "title": ev["summary"],
            "where": ev["location"],
            "tag": ev["tag"],
        }))
    upcoming.sort(key=lambda x: x[0])
    return {
        "source": " + ".join(dict.fromkeys(sources)) if sources else "local calendar",
        "events": [e for _, e in upcoming[:7]],
    }

# ---------------- system ----------------

def read(path, default=""):
    try:
        return Path(path).read_text().strip()
    except Exception:
        return default


def sensor_temp(names, preferred):
    for base in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        name = read(base + "/name").lower()
        if not any(p in name for p in preferred):
            continue
        vals = []
        for f in ("temp1_input", "temp2_input", "temp3_input"):
            raw = read(base + "/" + f)
            if raw:
                try:
                    vals.append(int(raw) / 1000.0)
                except Exception:
                    pass
        if vals:
            return round(max(vals))
    return None


_prev_cpu = None


def cpu_pct():
    global _prev_cpu
    fields = [
        "cpu", "user", "nice", "system", "idle", "iowait", "irq", "softirq",
        "steal", "guest", "guest_nice",
    ]
    parts = read("/proc/stat").splitlines()[0].split()[1:]
    vals = list(map(int, parts))
    idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
    total = sum(vals)
    pct = 0
    if _prev_cpu:
        dtotal = total - _prev_cpu[0]
        didle = idle - _prev_cpu[1]
        if dtotal > 0:
            pct = round(100 * (dtotal - didle) / dtotal)
    _prev_cpu = (total, idle)
    return max(0, min(100, pct))


def system():
    up = float(read("/proc/uptime", "0").split()[0] or 0)
    days, rem = divmod(int(up), 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    uptime = (f"{days}d " if days else "") + f"{hours}h {mins:02d}m"

    mem = {}
    for line in read("/proc/meminfo").splitlines():
        if ":" in line:
            k, v = line.split(":", 1)
            mem[k] = int(v.strip().split()[0]) if v.strip() else 0
    total = mem.get("MemTotal", 0) / 1024 / 1024
    avail = mem.get("MemAvailable", mem.get("MemFree", 0)) / 1024 / 1024
    used = max(0, total - avail)
    swap_total = mem.get("SwapTotal", 0) / 1024 / 1024
    swap_used = max(0, swap_total - mem.get("SwapFree", 0) / 1024 / 1024)

    du = shutil.disk_usage("/")
    disk_pct = round(100 * du.used / du.total)

    cpu_t = sensor_temp([], ["k10temp", "coretemp", "zenpower", "cpu"])
    gpu_t = sensor_temp([], ["amdgpu", "nouveau", "radeon"])

    return {
        "uptime": uptime,
        "cpu": cpu_pct(),
        "cpu_temp": f"{cpu_t}°C" if cpu_t is not None else "--",
        "mem": round(100 * used / total) if total else 0,
        "mem_detail": f"{used:.1f}/{total:.1f} GB",
        "swap": f"{swap_used:.1f} GB",
        "disk": disk_pct,
        "disk_detail": f"{du.used/2**30:.0f}/{du.total/2**30:.0f} GB",
        "gpu_temp": f"{gpu_t}°C" if gpu_t is not None else "--",
    }


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    data = {
        "weather": {"temp": 0, "desc": "--", "humidity": 0, "days": []},
        "news": {"source": "--", "items": []},
        "calendar": {"source": "--", "events": []},
        "system": system(),
    }
    last = {"weather": 0, "news": 0, "calendar": 0}
    while True:
        now = time.time()
        nowdt = datetime.now(TZ)
        if now - last["calendar"] > 20:
            try:
                data["calendar"] = calendar(nowdt)
            except Exception:
                pass
            last["calendar"] = now
        if now - last["weather"] > 600:
            try:
                data["weather"] = weather()
            except Exception:
                pass
            last["weather"] = now
        if now - last["news"] > 300:
            try:
                n = news()
                if n["items"]:
                    data["news"] = n
            except Exception:
                pass
            last["news"] = now
        data["system"] = system()
        data["updated"] = nowdt.strftime("%H:%M:%S")
        try:
            tmp = OUT.with_suffix(".tmp")
            tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
            os.replace(tmp, OUT)
        except Exception:
            pass
        time.sleep(5)


if __name__ == "__main__":
    main()
