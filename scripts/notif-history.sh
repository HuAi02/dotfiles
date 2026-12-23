#!/usr/bin/env python3
"""Browse notification history with walker; select an entry to re-display it."""

import json
import os
import subprocess
from datetime import datetime

STATE = os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state"))
LOG = os.path.join(STATE, "notification-history.jsonl")
CLEAR = "\u2715 Clear notification history"


def read_items():
    items = []
    try:
        with open(LOG, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    items.append(json.loads(line))
                except json.JSONDecodeError:
                    continue
    except FileNotFoundError:
        pass
    return items


def label(i, it):
    try:
        ts = datetime.fromtimestamp(float(it.get("ts", 0))).strftime("%m-%d %H:%M")
    except (TypeError, ValueError, OSError):
        ts = "??-?? ??:??"
    app = str(it.get("app") or "")
    summary = " ".join(str(it.get("summary") or "").split())
    body = " ".join(str(it.get("body") or "").split())
    text = f"{i + 1:>3}. {ts}  {app}: {summary}" if app else f"{i + 1:>3}. {ts}  {summary}"
    if body:
        text += f" \u2014 {body}"
    return text[:200]


def main():
    items = read_items()[::-1]  # newest first
    if not items:
        subprocess.run(
            ["dunstify", "-a", "Notification History", "-u", "low",
             "-i", "dialog-information", "Notification history",
             "No stored notifications yet"],
            check=False,
        )
        return 0

    labels = [label(i, it) for i, it in enumerate(items)] + [CLEAR]
    try:
        res = subprocess.run(
            ["walker", "--dmenu", "-p", f"Notifications ({len(items)})"],
            input="\n".join(labels) + "\n",
            text=True,
            capture_output=True,
        )
    except FileNotFoundError:
        print("\n".join(labels))
        return 1

    sel = res.stdout.rstrip("\n")
    if not sel:
        return 0

    if sel == CLEAR or sel.strip().endswith("Clear notification history"):
        open(LOG, "w").close()
        subprocess.run(["dunstctl", "history-clear"], check=False)
        subprocess.run(
            ["dunstify", "-a", "Notification History", "-u", "low",
             "-i", "user-trash", "Notification history cleared"],
            check=False,
        )
        return 0

    try:
        idx = int(sel.split(".", 1)[0].strip()) - 1
    except ValueError:
        return 0
    if not (0 <= idx < len(items)):
        return 0

    it = items[idx]
    cmd = ["dunstify", "-a", "Notification History", "-t", "0"]
    urgency = str(it.get("urgency") or "NORMAL").lower()
    if urgency in ("low", "normal", "critical"):
        cmd += ["-u", urgency]
    icon = str(it.get("icon") or "")
    if icon:
        cmd += ["-i", icon]
    app = str(it.get("app") or "")
    summary = str(it.get("summary") or "")
    body = str(it.get("body") or "")
    title = f"{app}: {summary}" if app and summary else (summary or app or "Notification")
    cmd += [title, body]
    subprocess.run(cmd, check=False)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
