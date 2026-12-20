"""The blasts of the explosion spell and the cut of the cleave: CC0 recordings from art/audio/src (CREDITS.md) over
synthesised parts, all shaped by blast_shape. The dragon's blast is in compose_dragon_sounds.py and the fireball's in
compose_fireball_tiers.py.

Usage: python tools_src/compose_spell_blasts.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from blast_shape import blasted
from compose_sounds import (
    OUTPUT_DIR,
    PEAK,
    RATE,
    air_push,
    band,
    burst,
    crackle,
    decay,
    delayed,
    falling_rock,
    filtered,
    outdoor_reverb,
    placed,
    recording,
    saturated,
    scattered,
    shaped_noise,
    slow_swell,
    snap,
    stone_clack,
    sub_drop,
    sweep,
    timeline,
    write_randomizer,
    write_wav,
)

VARIANTS = 3
BOOM_SEED = 810
SLASH_SEED = 830
BOOM_MAX_SEED = 890
# The recorded explosion each variant of the boom leans on.
BOOM_BODY_BY_VARIANT = {1: "cannon_blast", 2: "distant_explosion", 3: "synthetic_explosion"}
SWISH_BY_VARIANT = {1: "swish_1", 2: "swish_5", 3: "swish_1"}
BOOM_FALL = ((0.0, 0.0), (0.25, 0.0), (2.5, -10.0), (5.0, -24.0), (8.0, -50.0))
BOOM_TILT = (-12.0, 6.0)
# How hard each variant is pressed under the same peak, so the three come out equally loud (within 0.1 LU).
BOOM_DRIVE_BY_VARIANT = {1: 2.18, 2: 2.0, 3: 2.8}
BOOM_MAX_SECONDS = 10.0
# Full for half a second, 10 dB down by 3.5 s, then the mountains roll it away.
BOOM_MAX_FALL = ((0.0, 0.0), (0.5, 0.0), (3.5, -10.0), (7.0, -20.0), (BOOM_MAX_SECONDS, -36.0))
BOOM_MAX_TILT = (-8.0, 6.0)
# The blast coming back from the mountains: (delay in seconds, gain, highs kept in Hz).
BOOM_MAX_ECHOES = ((1.1, 0.34, 1400.0), (2.3, 0.26, 900.0), (3.9, 0.2, 600.0))
SLASH_SECONDS = 3.0
# Under the blasts: the cut is the quickest spell to cast.
SLASH_PEAK = 0.58
SLASH_FALL = ((0.0, 0.0), (0.2, 0.0), (0.7, -7.0), (2.0, -14.0), (SLASH_SECONDS, -32.0))
SLASH_TILT = (-8.0, 7.0)
# The cut coming back from the far trees.
SLASH_ECHOES = ((0.32, 0.35, 3500.0), (0.7, 0.24, 2400.0), (1.2, 0.16, 1600.0))


def echoed(sound: np.ndarray, echoes: tuple) -> np.ndarray:
    """Sound and the times it comes back, each as (delay in seconds, gain, highs kept in Hz)."""
    back = [gain * placed(filtered(sound, 60.0, high), len(sound), int(delay * RATE)) for delay, gain, high in echoes]

    return sound + sum(back)


def explosion_boom(variant: int, drive: float = 1.6) -> np.ndarray:
    """The blast (~8 s): a sharp crack and a punch over a sub-bass drop, a recorded explosion as the body, the
    pressure wave of air, a long rumble and roar, then recorded rock and debris raining down and crackling, all in a
    wide outdoor reverb. The game plays it louder the stronger the spell; a full charge plays explosion_boom_max."""
    generator = np.random.default_rng(BOOM_SEED + variant)
    seconds = 5.0
    length = int(seconds * RATE)
    sub = sub_drop(seconds, generator.uniform(52.0, 60.0), 26.0, 0.9)
    punch = sub_drop(seconds, 150.0, 45.0, 0.07)
    crack = snap(length, 900.0, 7000.0, generator)
    pressure = air_push(length, 300.0, 4500.0, 0.06, 0.45, generator)
    rumble = burst(length, 25.0, 260.0, 1.4, generator, int(0.02 * RATE))
    roar = burst(length, 150.0, 1500.0, 0.6, generator, int(0.01 * RATE))
    shell = recording(BOOM_BODY_BY_VARIANT[variant], 0.0, generator.uniform(0.85, 1.0))
    body = placed(filtered(shell, 30.0, 6000.0), length, 0)
    rain = scattered(length, 40, 0.4, 4.4, stone_clack, generator)
    rocks = scattered(length, 6, 0.5, 3.0, falling_rock, generator)
    sizzle = crackle(length, 120.0, 1.3, generator, int(0.15 * RATE))
    blast = saturated(1.0 * sub + 0.8 * punch + 0.9 * body + 0.5 * pressure + 0.7 * rumble + 0.4 * roar, 2.4)
    layered = blast + 0.25 * rain + 0.3 * rocks + 0.15 * sizzle
    wide = outdoor_reverb(layered, 3.2, 3500.0, 0.5, generator)

    return blasted(wide, crack, BOOM_FALL, BOOM_TILT, PEAK, drive)


def explosion_boom_max() -> np.ndarray:
    """The full-charge blast, a fireball as wide as a hill 200 m away (10 s): a hard crack with nothing before it, a
    punch under three recorded explosions slowed down for size, a wall of fire tearing through the middle, and the
    whole of it falling away while the mountains give it back, thunder and the shaking ground under rock raining
    down."""
    generator = np.random.default_rng(BOOM_MAX_SEED)
    seconds = BOOM_MAX_SECONDS
    length = int(seconds * RATE)
    time = timeline(seconds)
    sub = sub_drop(seconds, 48.0, 24.0, 1.6)
    punch = sub_drop(seconds, 120.0, 42.0, 0.24)
    knock = filtered(np.tanh(5.0 * punch), 120.0, 450.0)
    crack = (
        burst(length, 900.0, 6000.0, 0.014, generator)
        + 1.2 * burst(length, 300.0, 2500.0, 0.06, generator)
        + 0.5 * burst(length, 2500.0, 11000.0, 0.06, generator)
        + 0.6 * placed(recording("fire_burst_flash"), length, 0) * decay(seconds, 0.08)
    )
    bolt = placed(filtered(recording("thunder_crack", 0.0, 0.8), 250.0, 9000.0), length, 0) * decay(seconds, 0.9)
    cannon = placed(filtered(recording("cannon_blast", 0.0, 0.58), 60.0, 6000.0), length, 0)
    distant = placed(filtered(recording("distant_explosion", 0.0, 0.62), 40.0, 6000.0), length, int(0.012 * RATE))
    synthetic = placed(filtered(recording("synthetic_explosion", 0.0, 0.45), 60.0, 5000.0), length, int(0.02 * RATE))
    tearing = slow_swell(length, (47, 83, 131), 0.5, generator)
    fire = (
        shaped_noise(length, band(180.0, 1100.0, 2.0), generator) * decay(seconds, 1.6)
        + 0.9 * shaped_noise(length, band(900.0, 4500.0, 2.0), generator) * decay(seconds, 1.1)
    ) * tearing
    jet = placed(recording("flamethrower_blast", 0.08, 0.6), length, int(0.03 * RATE)) * decay(seconds, 1.2)
    roll = placed(filtered(recording("thunder_roll", 0.0, 0.75), 40.0, 2500.0), length, int(0.12 * RATE))
    quake = placed(filtered(recording("earthquake_rumble", 0.0, 0.6), 30.0, 400.0), length, int(0.25 * RATE))
    rocks = scattered(length, 26, 1.2, 7.0, falling_rock, generator)
    rain = scattered(length, 70, 1.0, 7.5, stone_clack, generator)
    shells = saturated(0.5 * sub + 1.2 * punch + 1.0 * knock + 0.9 * cannon + distant + 0.6 * synthetic, 2.6)
    blast = echoed(shells + 0.8 * bolt + 1.6 * fire + 0.8 * jet, BOOM_MAX_ECHOES)
    rolling = (0.5 * roll + 0.25 * quake) * np.minimum(1.0, time / 0.5) * decay(seconds, 5.0)
    layered = blast + rolling + 0.2 * filtered(rocks, 40.0, 5000.0) + 0.08 * rain
    wide = outdoor_reverb(layered, 2.4, 2600.0, 0.3, generator)[:length]

    return blasted(wide, crack, BOOM_MAX_FALL, BOOM_MAX_TILT, PEAK, 2.6)


def cleave_slash(variant: int) -> np.ndarray:
    """The cut (3 s): a hard crack as the blade leaves, the air torn open behind it with the weight of a huge blade
    (a recorded swish slowed down, and a growl of wind), a ringing shing, earth splitting and the cut side dropping, rubble,
    and the cut coming back from the trees. The game plays it louder the stronger the spell."""
    generator = np.random.default_rng(SLASH_SEED + variant)
    seconds = SLASH_SECONDS
    length = int(seconds * RATE)
    ring_hz = generator.uniform(2300.0, 2700.0)
    ring = sweep(ring_hz, ring_hz * 0.92, seconds) + 0.5 * sweep(ring_hz * 1.51, ring_hz * 1.4, seconds)
    crack = snap(length, 1200.0, 6000.0, generator)
    sub = sub_drop(seconds, generator.uniform(95.0, 110.0), 45.0, 0.2)
    knock = filtered(np.tanh(5.0 * sub), 130.0, 500.0)
    whoosh = air_push(length, 800.0, 7000.0, 0.02, 0.14, generator)
    swish = placed(recording(SWISH_BY_VARIANT[variant], 0.0, generator.uniform(0.8, 0.95)), length, 0)
    heavy_swish = placed(recording(SWISH_BY_VARIANT[variant], 0.0, generator.uniform(0.34, 0.4)), length, 0)
    torn_air = air_push(length, 140.0, 1300.0, 0.03, 0.3, generator) * slow_swell(length, (61, 97, 139), 0.6, generator)
    split = burst(length, 120.0, 1800.0, 0.3, generator, int(0.18 * RATE))
    drop = delayed(length, sub_drop(seconds, 90.0, 45.0, 0.3), int(0.25 * RATE))
    rubble = scattered(length, 16, 0.4, 2.2, stone_clack, generator)
    blade = 0.4 * sub + 0.9 * knock + 0.8 * swish + 1.0 * heavy_swish + 0.45 * whoosh + 1.3 * torn_air
    hit = saturated(blade + 0.6 * split + 0.5 * drop, 2.0) + 0.35 * ring * decay(seconds, 0.35) + 0.25 * rubble
    wide = outdoor_reverb(echoed(hit, SLASH_ECHOES), 1.8, 4000.0, 0.3, generator)[:length]

    return blasted(wide, crack, SLASH_FALL, SLASH_TILT, SLASH_PEAK)


def write_set(directory: Path, name: str, make, pitch_spread: float, volume_spread: float) -> None:
    """The variants of one sound and the randomizer that plays one of them."""
    for variant in range(1, VARIANTS + 1):
        write_wav(directory / f"{name}_{variant}.wav", make(variant))

    write_randomizer(directory / f"{name}.tres", name, VARIANTS, pitch_spread, volume_spread)


def main() -> None:
    directory = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    directory.mkdir(parents=True, exist_ok=True)
    write_set(directory, "explosion_boom", lambda variant: explosion_boom(variant, BOOM_DRIVE_BY_VARIANT[variant]), 1.04, 1.0)
    write_set(directory, "cleave_slash", cleave_slash, 1.05, 1.0)
    write_wav(directory / "explosion_boom_max.wav", explosion_boom_max())


if __name__ == "__main__":
    main()
