#!/usr/bin/env python3
"""Where the time of a frame went, per second, from a VIctory-NVIDIA log.

    python scripts/run-stats.py <log> [--from 11:52 --to 11:59] [--every 10]

Reads the lines the engine already writes once a frame-rate line
(`N fps, X ms/frame (preparing: copies, textures; on the GPU; copying back)`),
plus the lines around them, and prints a table:

    t        fps   ms    prep  copies  MB    tex   gpu   back  draws   card       FG on/shown
    11:55:03 6.4   155.3  88.4  42.8  72.6  5.9   0.0   18.6  11119   7457/7039  7/0

`card` is the texture queue's room line (in use / budget): the runs end when the
card is over its budget, so it belongs next to the frame times. `FG on/shown`
is what frame generation reported in the same second: 0 shown with presents on
means it is holding 1.5 GB for nothing (see `give_up_showing_nothing`).

The `--every` seconds aggregate (median of the fps/ms shown), so a whole run
fits on a screen. Nothing is uploaded and no run is started: this only reads a
log file.
"""

import argparse
import re
import statistics
import sys
from datetime import datetime

FPS = re.compile(
    r"^(?P<t>\S+)\s+INFO\s+victory_gpu::host: (?P<fps>[\d.]+) fps, (?P<ms>[\d.]+) ms/frame "
    r"\((?P<prep>[\d.]+) preparing: copies (?P<copies>[\d.]+) ms (?P<mb>[\d.]+) MB, "
    r"textures (?P<tex>[\d.]+) ms [\d.]+ MB; (?P<gpu>[\d.]+) on the GPU; (?P<back>[\d.]+) copying back"
    r"[^)]*?\), (?P<draws>\d+) dr"
)
ROOM = re.compile(r"the texture queue's room: (?P<used>\d+) MB in use .* budget of (?P<budget>\d+) MB")
FG = re.compile(r"DLSS Frame Generation: (?P<on>\d+) presents with it on, \d+ off, (?P<shown>\d+) frames shown")
FRAMES = re.compile(r"frame times: \d+ frames, median (?P<median>[\d.]+) ms")


def clock(stamp):
    """The local time of a log line (the log keeps UTC), to filter by."""
    try:
        return datetime.fromisoformat(stamp.replace("Z", "+00:00")).astimezone()
    except ValueError:
        return None


# The log writes its level and target in bold/grey: those escapes would keep every
# pattern above from matching.
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("log")
    ap.add_argument("--from", dest="start", help="only from this local time, HH:MM[:SS]")
    ap.add_argument("--to", dest="end", help="only up to this local time, HH:MM[:SS]")
    ap.add_argument("--every", type=int, default=10, help="seconds per row (default 10)")
    args = ap.parse_args()

    def wanted(t):
        if t is None:
            return True
        hhmm = t.strftime("%H:%M:%S")
        return (args.start is None or hhmm >= args.start) and (args.end is None or hhmm <= args.end)

    rows = []
    room = None
    fg = None
    with open(args.log, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = ANSI.sub("", line)
            if "the texture queue's room" in line:
                m = ROOM.search(line)
                if m:
                    room = (int(m["used"]), int(m["budget"]))
                continue
            if "DLSS Frame Generation:" in line:
                m = FG.search(line)
                if m:
                    fg = (int(m["on"]), int(m["shown"]))
                continue
            m = FPS.search(line)
            if not m:
                continue
            t = clock(m["t"])
            if not wanted(t):
                continue
            rows.append(
                {
                    "t": (t.strftime("%H:%M:%S") if t else m["t"][11:19]),
                    "fps": float(m["fps"]),
                    "ms": float(m["ms"]),
                    "prep": float(m["prep"]),
                    "copies": float(m["copies"]),
                    "mb": float(m["mb"]),
                    "tex": float(m["tex"]),
                    "gpu": float(m["gpu"]),
                    "back": float(m["back"]),
                    "draws": int(m["draws"]),
                    "room": room,
                    "fg": fg,
                }
            )
    if not rows:
        print("no frame-rate line in that log (or outside the times asked)", file=sys.stderr)
        return 1

    print(f"{'t':>8} {'fps':>5} {'ms':>6} {'prep':>6} {'copies':>6} {'MB':>6} {'tex':>5} {'gpu':>5} {'back':>5} {'draws':>7}  {'card':>11}  {'FG on/shown':>11}")
    for i in range(0, len(rows), args.every):
        group = rows[i : i + args.every]
        med = lambda key: statistics.median(r[key] for r in group)  # noqa: E731
        first, last = group[0], group[-1]
        room = last["room"]
        fg = last["fg"]
        print(
            f"{first['t']:>8} {med('fps'):5.1f} {med('ms'):6.1f} {med('prep'):6.1f} {med('copies'):6.1f} "
            f"{med('mb'):6.1f} {med('tex'):5.1f} {med('gpu'):5.1f} {med('back'):5.1f} {int(med('draws')):7d}  "
            f"{(f'{room[0]}/{room[1]}' if room else '-'):>11}  {(f'{fg[0]}/{fg[1]}' if fg else '-'):>11}"
        )

    # What the whole window cost, and where it went.
    ms = statistics.median(r["ms"] for r in rows)
    prep = statistics.median(r["prep"] for r in rows)
    copies = statistics.median(r["copies"] for r in rows)
    print(
        f"\n{len(rows)} lines: median {ms:.1f} ms/frame ({1000 / ms:.1f} fps), of which {prep:.1f} ms preparing, "
        f"{copies:.1f} ms of it copies of the title's buffers ({100 * copies / max(prep, 0.1):.0f} % of the preparation)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
