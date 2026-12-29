"""Make numbered contact sheets from the game, including the real hit freeze.

Record tests/shots/eclipse_combo.tscn at 30 fps with Movie Maker and
-- --only=0 --review=first --measure (or --review=all), keeping stdout.
Run python tools_src/eclipse_review.py movie.avi stdout.log output_folder
For a single take already trimmed to four frames before the marker, add --preroll 4.
"""

import argparse
from pathlib import Path
import subprocess


def contacts(log, preroll):
    """Use the first crossing of zero after a wind-up, ignoring burns and held coils."""
    offset = 0
    winding = False
    for line in log.read_text(errors="replace").splitlines():
        if line.startswith("combo starts at frame "):
            if preroll is not None:
                offset = int(line.split()[-1]) - preroll
            winding = False
        elif line.startswith("EDGE "):
            _, frame, seconds, *_ = line.split()
            if float(seconds) < -0.02:
                winding = True
            elif winding and float(seconds) >= -0.00001:
                yield int(frame) - offset
                winding = False


def sheet(movie, hit, target):
    # Four rows: preparation, strike, contact and carry, then the exit or next attack.
    times = (-12, -9, -6, -4, -3, -2, -1, 0, 1, 3, 5, 7, 9, 12, 17, 22)
    selected = "+".join(f"eq(n,{hit + t})" for t in times)
    filters = (
        "scale=384:-2,drawtext=text='%{n}':x=8:y=8:fontsize=14:fontcolor=white:"
        "box=1:boxcolor=black@0.75:boxborderw=4,"
        f"select='{selected}',tile=4x4:padding=2:color=#171727"
    )
    subprocess.run(
        ["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", movie,
         "-vf", filters, "-frames:v", "1", "-q:v", "2", target],
        check=True,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("movie", type=Path)
    parser.add_argument("log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--preroll", type=int)
    args = parser.parse_args()
    hits = list(contacts(args.log, args.preroll))
    if not hits:
        parser.error("No strikes found. Record with --measure and keep the log.")
    args.output.mkdir(parents=True, exist_ok=True)
    for number, hit in enumerate(hits, 1):
        print(args.movie.stem, number, hit)
        sheet(args.movie, hit, args.output / f"{args.movie.stem}_{number}.jpg")


if __name__ == "__main__":
    main()
