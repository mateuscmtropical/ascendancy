"""The slime vents of the Mire's cistern (features/floor/goo_vent.gd), written into art/audio/goo_vent.wav: for 1.1 s it
gurgles up the pipe, bubble after bubble, faster and higher; then it bursts and falls back in drops.

All synthesised (no recordings). Usage: python tools_src/compose_goo_vent.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, RATE, burst, decay, fade_edges, filtered, normalized, timeline, write_wav

SECONDS = 2.9
BURST_AT = 1.1
PEAK = 0.8
SEED = 2812


def bubble(low: float, high: float, seconds: float) -> np.ndarray:
    """A bubble opening: a tone that climbs as it shrinks."""
    time = timeline(seconds)
    turns = np.cumsum(np.geomspace(low, high, len(time))) / RATE

    return np.sin(2.0 * np.pi * turns) * np.sin(np.pi * time / seconds) ** 0.7


def add(track: np.ndarray, sound: np.ndarray, start: float, gain: float) -> None:
    first = round(start * RATE)
    last = min(first + len(sound), len(track))
    track[first:last] += gain * sound[: last - first]


def goo_vent() -> np.ndarray:
    generator = np.random.default_rng(SEED)
    track = np.zeros(len(timeline(SECONDS)))
    at = 0.0

    while at < BURST_AT - 0.05:
        share = at / BURST_AT
        low = generator.uniform(70.0, 130.0) * (1.0 + 0.9 * share)
        add(track, bubble(low, low * generator.uniform(1.7, 2.6), generator.uniform(0.07, 0.15)), at, 0.35 + 0.5 * share)
        at += generator.uniform(0.05, 0.13) * (1.35 - share)

    # the burst: a wet thump, a hiss of thick spray that dies as the jet does
    hiss = filtered(generator.standard_normal(round(1.2 * RATE)), 260.0, 2600.0)
    add(track, normalized(hiss, 1.0) * decay(1.2, 0.42)[: len(hiss)], BURST_AT, 0.5)
    add(track, bubble(120.0, 46.0, 0.32), BURST_AT, 1.0)
    add(track, normalized(burst(round(0.3 * RATE), 90.0, 700.0, 0.05, generator), 1.0), BURST_AT, 0.8)

    for _ in range(22):
        low = generator.uniform(260.0, 620.0)
        add(track, bubble(low, low * generator.uniform(1.4, 2.2), generator.uniform(0.02, 0.05)), BURST_AT + 0.35 + generator.uniform(0.0, 1.2), generator.uniform(0.08, 0.22))

    return normalized(fade_edges(track, 0.004, 0.2), PEAK)


if __name__ == "__main__":
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    write_wav(folder / "goo_vent.wav", goo_vent())
