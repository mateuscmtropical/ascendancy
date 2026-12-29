"""Cuts the theme of the black fire sword out of the whole song: the chorus alone, from the warning
blow just before it, so that its great blow falls when the blade is whole (EclipseMotion.BORN).

    python3 tools_src/cut_eclipse_theme.py SONG art/audio/music/temas/godfall.ogg

The end of the chorus melts into the breath before the great blow, and the .import goes back there
(loop_offset = LOOP, printed at the end): the seam is inside the file, not in the game.
"""

import subprocess
import sys

import numpy as np

RATE = 48000
# Where the cut begins, the great blow and the end of the last chord, in the song (s).
START, BLOW, END = 21.2, 22.985, 56.5
# How long the end takes to melt into the breath before the blow, and the ease of the first sound.
MELT, EASE = 0.4, 0.015
# Where it goes back to: just before the blow.
BACK = 22.9
PEAK = 0.89


def main(song, out):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", song, "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"],
        capture_output=True,
        check=True,
    ).stdout
    whole = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)
    start, back, end = (round(at * RATE) for at in (START, BACK, END))
    melt, ease = round(MELT * RATE), round(EASE * RATE)
    cut = whole[start:end].copy()
    turn = np.linspace(0.0, np.pi / 2.0, melt)[:, None]

    cut[-melt:] = cut[-melt:] * np.cos(turn) + whole[back - melt : back] * np.sin(turn)
    cut[:ease] *= np.linspace(0.0, 1.0, ease)[:, None]
    cut *= PEAK / np.abs(cut).max()
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-"]
        + ["-c:a", "libvorbis", "-q:a", "7", out],
        input=cut.astype(np.float32).tobytes(),
        check=True,
    )
    print(f"blow at {BLOW - START:.3f} s, loop_offset={BACK - START:.3f}, whole {len(cut) / RATE} s")


if __name__ == "__main__":
    main(*sys.argv[1:3])
