#!/usr/bin/env python3
"""Shares the screen between niri's windows with A4-style halving.

1 window fills the screen; 2 windows are 50/50 side by side; 3 windows are
50/25/25: the left window fills the left half, and the other two are stacked
vertically in the right half. 4+ windows continue A4-style column halving.
Floating and fullscreen windows are left alone, and so are widths changed by
hand until the next window opens or closes.
SIGUSR1 (Mod+E) evens out the focused workspace right away, including the heights of stacked windows.
"""
import json, os, select, signal, socket, time

MIN_WIDTH = 450  # Smallest A4-style column we allow before further windows scroll.
SETTLE = 0.05
TERMINAL_APPS = {"com.mitchellh.ghostty", "ghostty", "Alacritty", "kitty", "foot", "org.wezfurlong.wezterm"}


def connect():
    sock = socket.socket(socket.AF_UNIX)
    sock.connect(os.environ["NIRI_SOCKET"])
    return sock


def request(message):
    with connect() as sock, sock.makefile("rw") as stream:
        stream.write(json.dumps(message) + "\n")
        stream.flush()
        return json.loads(stream.readline())


def update(windows, event):
    """Applies an event and tells whether it may have changed the columns."""
    kind, data = next(iter(event.items()))
    if kind == "WindowsChanged":
        windows.clear()
        windows.update({w["id"]: w for w in data["windows"]})
    elif kind == "WindowOpenedOrChanged":
        windows[data["window"]["id"]] = data["window"]
    elif kind == "WindowClosed":
        windows.pop(data["id"], None)
    elif kind == "WindowLayoutsChanged":
        for key, layout in data["changes"]:
            if key in windows:
                windows[key]["layout"] = layout
    else:
        return False
    return True


def workspace_columns(windows):
    """workspace id -> list of columns, each a top-to-bottom list of windows"""
    found = {}
    for w in windows.values():
        spot = w["layout"]["pos_in_scrolling_layout"]
        if spot and not w["is_floating"]:
            cols = found.setdefault(w["workspace_id"], {})
            cols.setdefault(spot[0], []).append((spot[1], w))
    return {
        workspace: [
            [w for _, w in sorted(cols[key], key=lambda item: item[0])]
            for key in sorted(cols)
        ]
        for workspace, cols in found.items()
    }


def total_windows(cols):
    return sum(len(col) for col in cols)


def layout_key(cols):
    return tuple(len(col) for col in cols)


def ensure_three(cols):
    """Stack the two rightmost windows of a 3-window workspace into one column."""
    if total_windows(cols) == 3 and len(cols) == 3 and all(len(col) == 1 for col in cols):
        target = cols[1][0]
        focused = request("FocusedWindow")["Ok"]["FocusedWindow"]
        previous = focused["id"] if focused else None
        request({"Action": {"FocusWindow": {"id": target["id"]}}})
        request({"Action": {"ConsumeWindowIntoColumn": {}}})
        if previous is not None and previous != target["id"]:
            request({"Action": {"FocusWindow": {"id": previous}}})
        return True
    return False


def sync_floating(windows, prev_floating, exempt):
    """Track terminals the user manually floats (Mod+Shift+T) so we do not fight them."""
    current = {}
    for wid, w in windows.items():
        floating = bool(w["is_floating"])
        if wid in prev_floating:
            if not prev_floating[wid] and floating:
                exempt.add(wid)
            elif prev_floating[wid] and not floating:
                exempt.discard(wid)
        if not floating:
            exempt.discard(wid)
        current[wid] = floating
    for wid in list(prev_floating):
        if wid not in current:
            exempt.discard(wid)
    prev_floating.clear()
    prev_floating.update(current)


def tile_terminals(windows, exempt):
    """Terminals open floating and freely movable; once a workspace has another window,
    tuck eligible floating terminals into the tiled A4 layout."""
    floating = {}
    tiled_counts = {}
    for wid, w in windows.items():
        if w["is_floating"]:
            if w["app_id"] in TERMINAL_APPS and wid not in exempt:
                floating.setdefault(w["workspace_id"], []).append(w)
        else:
            tiled_counts[w["workspace_id"]] = tiled_counts.get(w["workspace_id"], 0) + 1
    focused = request("FocusedWindow")["Ok"]["FocusedWindow"]
    previous = focused["id"] if focused else None
    acted = False
    for workspace, terms in floating.items():
        if tiled_counts.get(workspace, 0) + len(terms) < 2:
            continue
        for w in terms:
            request({"Action": {"FocusWindow": {"id": w["id"]}}})
            request({"Action": {"MoveWindowToTiling": {}}})
            acted = True
    if acted and previous is not None:
        request({"Action": {"FocusWindow": {"id": previous}}})
    return acted


def screen_of(workspace):
    outputs = request("Outputs")["Ok"]["Outputs"]
    names = {w["id"]: w["output"] for w in request("Workspaces")["Ok"]["Workspaces"]}
    return (outputs.get(names.get(workspace)) or {}).get("logical")


def a4_parts(count):
    """Half of the screen for the first column, then half of the remainder, etc.
    1 -> 1; 2 -> 1/2,1/2; 3 -> 1/2,1/4,1/4; 4 -> 1/2,1/4,1/8,1/8."""
    if count <= 1:
        return [1.0]
    return [0.5 ** (i + 1) for i in range(count - 2)] + [0.5 ** (count - 1)] * 2


def visible_count(width, count):
    """How many columns fit before the A4-halved columns get too narrow."""
    visible = 1
    while visible < count and min(a4_parts(visible + 1)) * width >= MIN_WIDTH:
        visible += 1
    return visible


def target_parts(width, count):
    """A4 proportions for the visible columns; extra columns keep the narrowest width and scroll."""
    visible = visible_count(width, count)
    parts = a4_parts(visible)
    if count > visible:
        parts += [parts[-1]] * (count - visible)
    return parts


def column_parts(width, cols):
    total = total_windows(cols)
    if total == 3 and len(cols) == 2:
        return [0.5, 0.5]
    return target_parts(width, len(cols))


def share(workspace, cols):
    screen = screen_of(workspace)
    if not screen:
        return
    parts = column_parts(screen["width"], cols)
    for col, part in zip(cols, parts):
        w = col[0]
        if w["layout"]["window_size"] != [screen["width"], screen["height"]]:
            request({"Action": {"SetWindowWidth": {"id": w["id"], "change": {"SetProportion": part * 100}}}})


def make_room(workspace, cols, state):
    """Some apps refuse to get narrow. Lets the other columns share what is left, call again until it fits."""
    screen = screen_of(workspace)
    if not screen or len(cols) > visible_count(screen["width"], len(cols)):
        return
    width = screen["width"]
    tiles = {col[0]["id"]: col[0]["layout"]["tile_size"][0] for col in cols}
    if not state:
        targets = {col[0]["id"]: part for col, part in zip(cols, column_parts(width, cols))}
        # niri: tile = (screen - gap) * proportion - gap
        narrow = min(targets, key=targets.get)
        state.update(
            targets=targets,
            gap=max(0, (width * targets[narrow] - tiles[narrow]) / (1 + targets[narrow])),
            stubborn=set(),
        )
    gap = state["gap"]
    targets = state["targets"]
    actual = {key: (tile + gap) / (width - gap) for key, tile in tiles.items()}
    state["stubborn"] |= {key for key in actual if actual[key] > targets[key] + 0.005}
    flexible = [key for key in tiles if key not in state["stubborn"]]
    if not flexible:
        return
    rest = 1 - sum(actual[key] for key in state["stubborn"])
    base = rest / sum(targets[key] for key in flexible)
    new_parts = {key: targets[key] * base for key in flexible}
    if min(new_parts.values()) * width >= MIN_WIDTH / 2:
        for key, part in new_parts.items():
            request({"Action": {"SetWindowWidth": {"id": key, "change": {"SetProportion": part * 100}}}})


def scroll_back(workspace, cols):
    """niri keeps its scroll position, which can cut off the first column. Returns False while columns are still resizing."""
    screen = screen_of(workspace)
    focused = request("FocusedWindow")["Ok"]["FocusedWindow"]
    if not screen or not focused or focused["workspace_id"] != workspace or len(cols) > visible_count(screen["width"], len(cols)):
        return True
    if sum(col[0]["layout"]["tile_size"][0] for col in cols) > screen["width"]:
        return False
    for key in (cols[0][0]["id"], focused["id"]):
        request({"Action": {"FocusWindow": {"id": key}}})
    return True


def reset_focused(windows, counts):
    focused = next((w["id"] for w in request("Workspaces")["Ok"]["Workspaces"] if w["is_focused"]), None)
    counts.pop(focused, None)
    for w in windows.values():
        if w["workspace_id"] == focused and not w["is_floating"]:
            request({"Action": {"ResetWindowHeight": {"id": w["id"]}}})


def main():
    windows, counts, buffer, dirty = {}, None, b"", False
    scrolling = {}  # workspace id -> when its columns were shared out
    crowded = {}  # workspace id -> (rounds of make_room, its state)
    prev_floating = {}  # window id -> was floating last time we saw it
    exempt = set()  # terminals manually floated by the user
    sock = connect()
    sock.sendall(b'"EventStream"\n')
    wake, waker = os.pipe()
    signal.signal(signal.SIGUSR1, lambda *_: os.write(waker, b"x"))
    while True:
        if (dirty or scrolling) and not select.select([sock, wake], [], [], SETTLE)[0]:
            dirty = False
            sync_floating(windows, prev_floating, exempt)
            tile_terminals(windows, exempt)
            scrolling = {k: v for k, v in scrolling.items() if k in workspace_columns(windows)}
            now = workspace_columns(windows)
            if counts is not None:
                for workspace, cols in now.items():
                    key = layout_key(cols)
                    if counts.get(workspace) != key:
                        ensure_three(cols)
                        share(workspace, cols)
                        scrolling[workspace] = time.monotonic()
                        crowded[workspace] = (0, {})
                    elif workspace in scrolling:
                        waited = time.monotonic() - scrolling[workspace]
                        if waited > 2.5 or scroll_back(workspace, cols):
                            del scrolling[workspace]
                        elif waited > 0.5 * (crowded[workspace][0] + 1):
                            rounds, state = crowded[workspace]
                            crowded[workspace] = (rounds + 1, state)
                            make_room(workspace, cols, state)
            counts = {workspace: layout_key(cols) for workspace, cols in now.items()}
            if scrolling:
                continue
        ready = select.select([sock, wake], [], [])[0]
        if wake in ready:
            os.read(wake, 64)
            if counts is not None:
                reset_focused(windows, counts)
                dirty = True
        if sock not in ready:
            continue
        chunk = sock.recv(65536)
        if not chunk:
            return
        *lines, buffer = (buffer + chunk).split(b"\n")
        for line in lines:
            event = json.loads(line)
            if "Ok" not in event:
                dirty |= update(windows, event)


main()
