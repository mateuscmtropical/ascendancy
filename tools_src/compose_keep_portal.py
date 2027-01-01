#!/usr/bin/env python3
"""The sounds of the door of light the beaten knight leaves behind (features/floor/keep_portal.gd), into art/audio.

- portal_open.wav: the seal draws itself on the stone, a bell for each of its rings and the air running in; at TEAR_AT the
  dark is torn (KeepPortal.DRAW_SECONDS) and the open chord of the victory comes through from the other side.
- portal_hum.wav: a loop, the door standing open: the low fifth of that chord, breathing, with the wind of outside in it.
- portal_cross.wav: whoever walks in is drawn through.
- portal_arrive.wav: at the gate (features/floor/light_passage.gd): the seal burns itself on the ground and the beam comes
  down on it, the threads of light run in, at WHOLE_AT he is himself again, at LAND_AT his feet are on the ground.

In D, as compose_boss_triumph: they sound over its tail. CC0 recordings of art/audio/src (sources in CREDITS.md) under
the synthesised bells and voices.

Requires numpy. python3 tools_src/compose_keep_portal.py [OUTPUT_DIR]
"""

import sys
from pathlib import Path

import numpy as np

from compose_boss_triumph import A3, A4, A5, D2, D3, D4, D5, D6, FS4, FS5, FS6, bell, glitter, ramp, voices
from compose_sounds import OUTPUT_DIR, RATE, filtered, normalized, outdoor_reverb, recording, timeline, write_wav
from compose_starter_spells import cut, finished, loop, mixed, woven

SEED = 3112
# KeepPortal.DRAW_SECONDS: the seal takes this long, then the door is torn.
TEAR_AT = 1.5
HUM_SECONDS = 8.0
# LightPassage.BEAM_AFTER, THREADS_AFTER + THREADS_SECONDS, and that plus HANG_SECONDS and the fall from HOVER.
BEAM_AT, WHOLE_AT, LAND_AT = 0.12, 1.12, 1.56


def portal_open(generator: np.random.Generator) -> np.ndarray:
    seconds = 5.4
    chord = sum(share * voices(note, seconds, generator) for note, share in ((D3, 0.9), (A3, 0.9), (D4, 1.0), (FS4, 0.9), (A4, 0.7)))
    chord = normalized(chord, 1.0) * ramp(seconds, ((0.0, 0.0), (TEAR_AT - 0.02, 0.0), (TEAR_AT + 0.28, 1.0), (2.9, 0.62), (seconds, 0.0)))
    # the air runs in to the middle of the seal, and stops dead when it tears
    air = filtered(recording("air_suck", 0.0, 0.8), 180.0, 7000.0)
    air = normalized(np.resize(air, int(TEAR_AT * RATE)), 1.0) * np.linspace(0.0, 1.0, int(TEAR_AT * RATE)) ** 2.2
    rings = tuple((-9.0 + 2.0 * index, 0.06 + 0.46 * index, bell(note, 2.6, 0.7)) for index, note in enumerate((D4, A4, D5)))
    dust = glitter(3.2, (D5, FS5, A5), 34, generator)
    dry = mixed(
        seconds,
        *rings,
        (-8.0, 0.0, air),
        (0.0, TEAR_AT, cut("boom_low_short", 0.10, 0.03, 1.3, (28.0, 420.0), 0.82, 0.5)),
        (-4.0, TEAR_AT, cut("thunder_whip", 0.0, 0.0, 0.9, (160.0, 6500.0), 0.86, 0.2)),
        (-3.0, TEAR_AT, cut("fire_whoosh_deep", 0.35, 0.3, 1.6, (70.0, 4200.0), 0.9, 0.5)),
        (-6.0, TEAR_AT, bell(D3, 3.6, 1.7)),
        (-10.0, TEAR_AT + 0.05, bell(D5, 3.0, 1.0)),
        (-13.0, TEAR_AT + 0.3, dust),
        (-4.0, 0.0, chord),
    )
    wet = outdoor_reverb(dry, 2.6, 4200.0, 0.26, generator)[: int(seconds * RATE)]

    return finished(wet, 1.4, -10.0, 1.3)


def portal_hum(generator: np.random.Generator) -> np.ndarray:
    time = timeline(HUM_SECONDS)
    drone = np.zeros(len(time))

    # Whole turns in the loop: no seam. Two of each, a hair apart, beat against each other.
    for note, share in ((D2, 0.8), (D2 * 1.5, 0.6), (D3, 0.62), (D3 * 1.5, 0.36), (D3 * 2.0, 0.2)):
        for drift in (0, 2):
            turns = round(note * HUM_SECONDS) + drift
            drone += share * np.sin(2.0 * np.pi * turns * time / HUM_SECONDS + generator.uniform(0.0, 6.28))

    wind = woven(filtered(recording("wind_whirl_loop", 0.0, 0.9)[: 3 * RATE], 160.0, 2400.0), HUM_SECONDS)
    shine = woven(filtered(recording("crystal_air", 0.0, 1.0)[: 2 * RATE], 1800.0, 9000.0), HUM_SECONDS)

    return loop(HUM_SECONDS, -23.0, (0.0, normalized(drone, 1.0)), (-5.0, normalized(wind, 1.0)), (-16.0, normalized(shine, 1.0)))


def portal_cross(generator: np.random.Generator) -> np.ndarray:
    seconds = 2.6
    pull = cut("magic_whoosh", 0.25, 0.25, 1.1, (140.0, 7000.0), 0.8, 0.4)
    light = normalized(sum(voices(note, seconds, generator) for note in (D4, A4, FS5)), 1.0)
    light *= ramp(seconds, ((0.0, 0.0), (0.18, 1.0), (0.8, 0.5), (seconds, 0.0)))
    dry = mixed(
        seconds,
        (0.0, 0.0, pull),
        (-3.0, 0.0, cut("fire_whoosh_deep", 0.35, 0.2, 1.4, (60.0, 2600.0), 1.05, 0.4)),
        (-5.0, 0.12, cut("boom_low_short", 0.10, 0.04, 1.0, (30.0, 300.0), 0.9, 0.35)),
        (-9.0, 0.08, bell(D6, 1.8, 0.6)),
        (-11.0, 0.16, bell(FS6, 1.8, 0.7)),
        (-6.0, 0.0, light),
    )
    wet = outdoor_reverb(dry, 1.8, 5200.0, 0.22, generator)[: int(seconds * RATE)]

    return finished(wet, 1.4, -12.0, 0.9)


def portal_arrive(generator: np.random.Generator) -> np.ndarray:
    seconds = 4.2
    chord = normalized(sum(share * voices(note, seconds, generator) for note, share in ((D3, 0.7), (D4, 1.0), (A4, 0.8), (FS5, 0.6))), 1.0)
    chord *= ramp(seconds, ((0.0, 0.0), (BEAM_AT, 0.25), (WHOLE_AT - 0.06, 0.45), (WHOLE_AT + 0.05, 1.0), (2.2, 0.5), (seconds, 0.0)))
    air = normalized(np.resize(filtered(recording("air_suck", 0.0, 0.8), 260.0, 8000.0), int(WHOLE_AT * RATE)), 1.0)
    air = air * np.linspace(0.05, 1.0, len(air)) ** 1.8
    rings = tuple((-11.0 + index, 0.03 + 0.15 * index, bell(note, 2.0, 0.6)) for index, note in enumerate((D4, A4, D5)))
    dry = mixed(
        seconds,
        *rings,
        (-2.0, BEAM_AT, cut("thunder_whip", 0.0, 0.0, 0.8, (200.0, 5200.0), 0.95, 0.2)),
        (-2.0, BEAM_AT, cut("boom_low_short", 0.10, 0.03, 1.1, (30.0, 380.0), 0.88, 0.45)),
        (-7.0, 0.0, air),
        (-4.0, WHOLE_AT - 0.02, cut("magic_whoosh", 0.25, 0.1, 0.9, (300.0, 8000.0), 1.12, 0.3)),
        (-7.0, WHOLE_AT, bell(D6, 2.2, 0.8)),
        (-9.0, WHOLE_AT + 0.07, bell(FS6, 2.0, 0.8)),
        (-12.0, WHOLE_AT + 0.02, glitter(2.4, (D5, FS5, A5), 30, generator)),
        (-3.0, LAND_AT, cut("boom_low_short", 0.10, 0.02, 0.9, (26.0, 260.0), 1.05, 0.4)),
        (-5.0, 0.0, chord),
    )
    wet = outdoor_reverb(dry, 2.2, 5200.0, 0.24, generator)[: int(seconds * RATE)]

    return finished(wet, 1.4, -11.0, 1.1)


SOUNDS = (portal_open, portal_hum, portal_cross, portal_arrive)


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for make in SOUNDS:
        write_wav(output_dir / f"{make.__name__}.wav", make(np.random.default_rng(SEED)))


if __name__ == "__main__":
    main()
