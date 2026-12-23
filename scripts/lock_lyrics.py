#!/usr/bin/env python3
"""Print prev/current/next synced lyric lines for hyprlock.

Usage: lock_lyrics.py [prev|current|next]

Caches lyrics from LRCLIB in ~/.cache/hyprlock-lyrics/ and shares a short-lived
state file between the three labels so playerctl/network work happens once per
update tick.
"""

import fcntl
import json
import re
import subprocess
import sys
import time
from pathlib import Path

CACHE_DIR = Path.home() / ".cache" / "hyprlock-lyrics"
STATE_FILE = CACHE_DIR / "state.json"
LOCK_FILE = CACHE_DIR / "state.lock"
POSITIVE_TTL = 7 * 86400
NEGATIVE_TTL = 300
STATE_TTL = 0.45
SEP = "\x1f"

TS_RE = re.compile(r"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]")


def run(cmd, timeout=1.2):
    try:
        return subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL, timeout=timeout).strip()
    except Exception:
        return ""


def current_track():
    """Return the playing (or fallback) player's metadata in one playerctl call per player."""
    players = [p for p in run(["playerctl", "-l"]).splitlines() if p.strip()]
    fmt = SEP.join(["{{status}}", "{{title}}", "{{artist}}", "{{album}}", "{{mpris:length}}", "{{position}}"])
    fallback = None
    for p in players:
        out = run(["playerctl", "-p", p, "metadata", "--format", fmt])
        if not out:
            continue
        parts = out.split(SEP, 5)
        if len(parts) < 6:
            continue
        status, title, artist, album, length, pos = (x.strip() for x in parts)
        if not title:
            continue
        duration = round(int(length) / 1_000_000) if length.isdigit() else 0
        try:
            position = float(pos) / 1_000_000
        except ValueError:
            position = 0.0
        track = {
            "status": status,
            "title": title,
            "artist": artist,
            "album": album,
            "duration": duration,
            "position": position,
        }
        if status.lower() == "playing":
            return track
        if fallback is None:
            fallback = track
    return fallback


def fetch_lyrics(artist, title, album, duration):
    import urllib.error
    import urllib.parse
    import urllib.request

    headers = {"User-Agent": "hyprlock-lyrics/1.0 (dotfiles)"}

    def request(url):
        req = urllib.request.Request(url, headers=headers)
        with urllib.request.urlopen(req, timeout=1.8) as resp:
            return json.load(resp)

    items = []
    params = {"artist_name": artist, "track_name": title}
    if album:
        params["album_name"] = album
    if duration:
        params["duration"] = str(duration)
    try:
        data = request("https://lrclib.net/api/get?" + urllib.parse.urlencode(params))
        if isinstance(data, dict):
            items.append(data)
    except urllib.error.HTTPError:
        pass
    except Exception:
        return {"ok": False, "synced": None, "instrumental": False}

    if not any(i.get("syncedLyrics") for i in items):
        try:
            params = {"track_name": title}
            if artist:
                params["artist_name"] = artist
            data = request("https://lrclib.net/api/search?" + urllib.parse.urlencode(params))
            if isinstance(data, list):
                items.extend(data)
        except Exception:
            pass

    best = None
    for item in items:
        if not item.get("syncedLyrics"):
            continue
        if best is None or abs((item.get("duration") or 0) - duration) < abs((best.get("duration") or 0) - duration):
            best = item
    if best:
        return {"ok": True, "synced": best.get("syncedLyrics"), "instrumental": bool(best.get("instrumental"))}
    if any(i.get("instrumental") for i in items):
        return {"ok": True, "synced": None, "instrumental": True}
    return {"ok": False, "synced": None, "instrumental": False}


def get_cached_synced(artist, title, album, duration):
    import hashlib

    key = hashlib.sha1(f"{artist}|{title}|{album}|{duration}".encode()).hexdigest()
    cache_file = CACHE_DIR / f"{key}.json"
    now = time.time()
    try:
        data = json.loads(cache_file.read_text(encoding="utf-8"))
        ttl = POSITIVE_TTL if data.get("ok") else NEGATIVE_TTL
        if now - data.get("fetched", 0) < ttl:
            return data
    except Exception:
        pass

    data = fetch_lyrics(artist, title, album, duration)
    data["fetched"] = now
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        cache_file.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    except OSError:
        pass
    return data


def parse_lrc(text):
    lines = []
    for raw in text.splitlines():
        raw = raw.strip()
        matches = list(TS_RE.finditer(raw))
        if not matches:
            continue
        lyric = TS_RE.sub("", raw).strip()
        lyric = re.sub(r"<[^>]*>", "", lyric).strip()
        if not lyric:
            continue
        for m in matches:
            minutes = int(m.group(1))
            seconds = int(m.group(2))
            frac = m.group(3) or ""
            if len(frac) == 1:
                ms = int(frac) * 100
            elif len(frac) == 2:
                ms = int(frac) * 10
            elif len(frac) >= 3:
                ms = int(frac[:3])
            else:
                ms = 0
            lines.append((minutes * 60 + seconds + ms / 1000.0, lyric))
    lines.sort(key=lambda x: x[0])
    return lines


def compute_state():
    state = {"ts": time.time(), "prev": "", "current": "", "next": ""}
    track = current_track()
    if not track:
        return state

    data = get_cached_synced(track["artist"], track["title"], track["album"], track["duration"])

    if data.get("synced"):
        lines = parse_lrc(data["synced"])
        if not lines:
            return state
        position = track["position"]
        idx = -1
        for i, (t, _) in enumerate(lines):
            if t <= position + 0.12:
                idx = i
            else:
                break

        if idx < 0:
            state["current"] = "♪"
            state["next"] = lines[0][1]
            return state

        current = lines[idx][1]
        prev_line = ""
        for j in range(idx - 1, -1, -1):
            if lines[j][1] != current:
                prev_line = lines[j][1]
                break
        next_line = ""
        for j in range(idx + 1, len(lines)):
            if lines[j][1] != current:
                next_line = lines[j][1]
                break
        state.update(prev=prev_line, current=current, next=next_line)
    elif data.get("instrumental"):
        state["current"] = "♪ instrumental"
    return state


def main():
    field = sys.argv[1] if len(sys.argv) > 1 else "current"
    if field not in ("prev", "current", "next"):
        field = "current"

    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        with open(LOCK_FILE, "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            state = None
            try:
                state = json.loads(STATE_FILE.read_text(encoding="utf-8"))
            except Exception:
                pass
            if not state or time.time() - state.get("ts", 0) > STATE_TTL:
                state = compute_state()
                try:
                    STATE_FILE.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")
                except OSError:
                    pass
            text = str(state.get(field, "") or "")
            # Plain text may be parsed as Pango markup by hyprlock.
            text = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            sys.stdout.write(text)
    except Exception:
        pass


if __name__ == "__main__":
    main()
