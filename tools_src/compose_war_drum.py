"""The war drum of the goblin citadel (features/floor/war_drum.gd), written into art/audio/war_drum.wav: one beat on two
metres of hide, as heard in a cave. The skin (a drumhead's inharmonic modes, the pitch falling as it slackens), the
knuckle on the leather and the air it pushes; the cavern answers after.

All synthesised (no recordings). Usage: python tools_src/compose_war_drum.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, RATE, burst, decay, fade_edges, normalized, outdoor_reverb, saturated, sweep, timeline, write_wav

SECONDS = 2.6
SKIN_HZ = 52.0
# the modes of a round skin against the first, how loud and how long (s) each rings
MODES = ((1.0, 1.0, 0.42), (1.59, 0.55, 0.24), (2.14, 0.34, 0.16), (2.65, 0.2, 0.11), (3.6, 0.1, 0.07))
SLACK = 0.22
PEAK = 0.85
SEED = 2512


def skin() -> np.ndarray:
    time = timeline(SECONDS)
    # the blow stretches the skin: it starts sharp and settles
    turns = np.cumsum(1.0 + SLACK * np.exp(-time / 0.045)) / RATE
    tones = [gain * np.sin(2.0 * np.pi * SKIN_HZ * ratio * turns) * decay(SECONDS, ring) for ratio, gain, ring in MODES]

    return np.sum(tones, axis=0)


def war_drum() -> np.ndarray:
    generator = np.random.default_rng(SEED)
    length = len(timeline(SECONDS))
    knock = burst(length, 180.0, 1400.0, 0.018, generator)
    rattle = burst(length, 900.0, 3800.0, 0.05, generator, round(0.012 * RATE))
    dry = skin() + 0.5 * normalized(knock, 1.0) + 0.06 * normalized(rattle, 1.0)
    dry[: round(0.12 * RATE)] += 0.5 * sweep(120.0, 45.0, 0.12)[: round(0.12 * RATE)] * decay(0.12, 0.05)[: round(0.12 * RATE)]
    wet = outdoor_reverb(saturated(dry, 1.6), 1.8, 700.0, 0.35, generator)

    return normalized(fade_edges(wet[:length], 0.001, 0.5), PEAK)


if __name__ == "__main__":
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    write_wav(folder / "war_drum.wav", war_drum())
