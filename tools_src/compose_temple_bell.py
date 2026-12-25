"""The great bell of the drowned temple (features/floor/great_bell.gd), written into art/audio/temple_bell.wav: three metres
of bronze struck once under the hill. The blow, the partials of a cast bell (a slow beat between twins, because no bell is
round) and the wet hall that answers.

All synthesised (no recordings). Usage: python tools_src/compose_temple_bell.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR, RATE, burst, decay, fade_edges, normalized, outdoor_reverb, timeline, write_wav

SECONDS = 7.0
STRIKE_HZ = 98.0
# hum, prime, tierce, quint, nominal and above: against the strike note, how loud and how long (s) each rings
PARTIALS = ((0.5, 0.75, 4.2), (1.0, 1.0, 2.6), (1.19, 0.62, 2.0), (1.5, 0.34, 1.3), (2.0, 0.6, 1.1), (2.66, 0.28, 0.6), (3.01, 0.24, 0.45), (4.1, 0.16, 0.25), (5.4, 0.1, 0.14))
BEAT_HZ = 0.7
PEAK = 0.85
SEED = 2712


def temple_bell() -> np.ndarray:
    generator = np.random.default_rng(SEED)
    time = timeline(SECONDS)
    bell = np.zeros(len(time))

    for ratio, gain, ring in PARTIALS:
        for twin in (-0.5, 0.5):
            bell += 0.5 * gain * np.sin(2.0 * np.pi * (STRIKE_HZ * ratio + twin * BEAT_HZ) * time + generator.uniform(0.0, 0.4)) * decay(SECONDS, ring)

    clapper = burst(len(time), 300.0, 2400.0, 0.03, generator)
    dry = bell + 0.35 * normalized(clapper, 1.0)
    wet = outdoor_reverb(dry, 2.6, 900.0, 0.4, generator)

    return normalized(fade_edges(wet[: len(time)], 0.001, 1.5), PEAK)


if __name__ == "__main__":
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    write_wav(folder / "temple_bell.wav", temple_bell())
