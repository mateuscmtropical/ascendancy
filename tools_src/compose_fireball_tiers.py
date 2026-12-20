"""The fireball's sounds by how long it was charged: three tiers of throw and of burst (small, medium, full) and the cue
that plays once when the charge first reaches full. Before this the throw and the burst always sounded like the
maximum, so charging to the top had no reward in the ears (the owner's note).

References (clips in refs/som, see docs/review/noite_sons_referencias.md): the charge shots of Mega Man X (a tiny pellet
pop, a rounder blast, a big blast, and a ping the moment the buster is full), the charge beam of Metroid Prime and
the full-charge ting of Zelda's spin attack: each tier is a different SHAPE, not the same sound louder, and the full-charge
cue is short, bright and tonal so it stands out from the noisy fire.

small   throw: a short light whoosh and a little ignition puff (0.7 s); burst: a dry pop with crackle (1 s).
medium  throw: a fuller surge with a crack (1.5 s); burst: a round thump, a bright blast and frying (2.2 s).
full    throw: the big fireball throw (compose_fireball_sounds.throw) with a short sub knock under it; burst: the
        bomb boom of the explosion (compose_spell_blasts.explosion_boom) torn open by a wall of fire.
cue     fireball_full_charge: a bright inharmonic bell with a rising spark sweep and a small sub knock.

Usage: python tools_src/compose_fireball_tiers.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from blast_shape import blasted, level
from compose_fireball_sounds import (
    SPECTRUM,
    bright_recording,
    dark_wet,
    gain,
    bell,
    ignition_thump,
    leveled,
    path_through,
    pitch_drop,
    pops,
    sliding_filter,
    throw,
    unit,
    with_spectrum,
)
from compose_sounds import (
    OUTPUT_DIR,
    RATE,
    band,
    burst,
    fade_edges,
    filtered,
    normalized,
    placed,
    recording,
    saturated,
    shaped_noise,
    snap,
    timeline,
    write_randomizer,
    write_wav,
)
from compose_spell_blasts import explosion_boom

VARIANTS = 3
TIERS = ("small", "medium", "full")
SEED = 6100
# Peak of each tier (the full tier keeps the old peak, the others sit well under it so the difference is heard).
THROW_PEAK_BY_TIER = {"small": 0.4, "medium": 0.72, "full": 0.76}
BURST_PEAK_BY_TIER = {"small": 0.45, "medium": 0.8, "full": 0.891}
# The extra sub of the full tier: (start Hz, end Hz, seconds, decay constant, level relative to unit RMS body).
FULL_THROW_SUB = (72.0, 44.0, 1.0, 0.25, 0.4)
# How the bursts die away, (second, dB), and their (low, middle) tilt in dB: see blast_shape.
MEDIUM_BURST_FALL = ((0.0, 0.0), (0.12, 0.0), (1.2, -12.0), (2.2, -30.0))
MEDIUM_BURST_TILT = (-6.0, 4.0)
FULL_BURST_SECONDS = 4.0
FULL_BURST_FALL = ((0.0, 0.0), (0.3, 0.0), (3.0, -10.0), (FULL_BURST_SECONDS, -22.0))
FULL_BURST_TILT = (-6.0, 4.0)


def generator_for(kind: int, variant: int) -> np.random.Generator:
    return np.random.default_rng(SEED + 10 * kind + variant)


def extra_sub(length: int, recipe: tuple, level: float) -> np.ndarray:
    """The sub knock under the full tier: a sine falling from start to end Hz, dying with the decay constant."""
    start_hz, end_hz, seconds, decay_constant, share = recipe
    drop = pitch_drop(seconds, start_hz, end_hz, 0.3) * np.exp(-timeline(seconds) / decay_constant)
    drop *= np.minimum(1.0, timeline(seconds) / 0.006)

    return placed(drop, length, 0) * level * share


def small_throw(variant: int) -> np.ndarray:
    """A light whoosh: bright air sweeping away fast, a thin fire hiss and a small puff of ignition."""
    generator = generator_for(1, variant)
    length = len(timeline(0.7))
    time = timeline(0.7)
    path = path_through(length, [(0.0, 7000.0), (0.25, 3500.0), (0.7, 1800.0)])
    whoosh = unit(sliding_filter(generator.standard_normal(length), path, 1.5, steps=10)) * np.minimum(1.0, time / 0.03) * np.exp(-time / 0.22)
    hiss = unit(bright_recording("rpg_spell_fire_03", 0.0, 1.3 + 0.1 * variant, length, SPECTRUM["throw"])) * np.exp(-time / 0.2)
    puff = unit(placed(ignition_thump(0.2, 150.0, 90.0, 0.06, 0.15, 0.003, generator), length, 0)) * np.exp(-time / 0.08)
    mix = gain(0.0) * whoosh + gain(-3.0) * hiss + gain(-4.0) * puff

    return normalized(fade_edges(saturated(mix, 1.6), 0.001, 0.2), THROW_PEAK_BY_TIER["small"])


def medium_throw(variant: int) -> np.ndarray:
    """A fuller surge: a crack and a thump at the start, a fire roar sweeping from bright to dull and a short space."""
    generator = generator_for(2, variant)
    seconds = 1.5
    length = len(timeline(seconds))
    time = timeline(seconds)
    path = path_through(length, [(0.0, 8000.0), (0.4, 3000.0), (1.2, 700.0), (seconds, 500.0)])
    whoosh = unit(sliding_filter(generator.standard_normal(length), path, 1.5, steps=12)) * np.minimum(1.0, time / 0.04) * np.exp(-time / 0.4)
    spell = unit(bright_recording("rpg_spell_fire_04", 0.1 * variant, 1.0, length, SPECTRUM["throw"])) * np.exp(-time / 0.5)
    crack = unit(snap(length, 1200.0, 9000.0, generator) * np.exp(-time / 0.03))
    thump = unit(placed(ignition_thump(0.4, 120.0, 55.0, 0.12, 0.25, 0.004, generator), length, 0)) * np.exp(-time / 0.12)
    body = unit(with_spectrum(placed(recording("flamethrower_roar", 0.5 * variant, 1.0), length, 0), SPECTRUM["throw"])) * np.minimum(1.0, time / 0.02) * np.exp(-time / 0.45)
    mix = gain(1.0) * whoosh + gain(1.0) * spell + gain(-1.0) * crack + gain(2.0) * thump + gain(-1.0) * body
    dry = saturated(mix, 2.6)
    wet = dark_wet(dry, 0.5, 5500.0, -11.0, 0.01, generator)
    out = np.zeros(len(wet))
    out[:length] = dry

    return normalized(tightened(fade_edges(out + wet, 0.0005, 0.4), "medium_throw"), THROW_PEAK_BY_TIER["medium"])


# Review by ear (2026-12-07): the full throw ran 3.3 s with a metallic screech on top, the full burst 8.2 s of tail and
# the medium throw 2 s. A throw is a flick and a burst a punch: cut each to (seconds, release fade). Each tier still
# outgrows the one below (test_fireball_tiers). 2026-12-20: the full throw shorter still, it ran into its own burst.
TIGHT = {"medium_throw": (1.3, 0.4), "full_throw": (1.4, 0.7)}
# The screech of the full throw: a gentle low-pass from 4.5 kHz took the hiss, and the metallic clang left at the attack
# (1.5-4 kHz, second ear review) is dipped with a wide bell, so the roar and the sub carry it.
FULL_THROW_TOP_HZ = 4500.0
FULL_THROW_SCREECH = (2500.0, -9.0, 1.4)  # bell centre Hz, gain dB, width in octaves


def tightened(sound: np.ndarray, key: str) -> np.ndarray:
    """The sound cut to its TIGHT length and faded out over the release, so it ends instead of trailing."""
    seconds, release = TIGHT[key]

    return fade_edges(sound[: int(seconds * RATE)], 0.0, release)


# The clang sits in the big throw's own attack across several bands (third ear review): EQ only took it to 7. The full
# throw now opens with the clean attack of the medium throw (scored 8) and brings the big roar in after the clang.
CLANG_SECONDS = 0.12
ROAR_FADE_IN = 0.03
ROAR_GAIN = 0.85


def full_throw(variant: int) -> np.ndarray:
    """The medium throw's attack with the big throw's roar after its clang, the extra sub under both, cut short."""
    roar = fade_edges(throw(variant)[int(CLANG_SECONDS * RATE):], ROAR_FADE_IN, 0.0)
    head = medium_throw(variant)
    length = max(len(roar), len(head))
    mix = placed(head / np.abs(head).max(), length, 0) + ROAR_GAIN * placed(roar / np.abs(roar).max(), length, 0)
    tamed = bell(filtered(mix, 20.0, FULL_THROW_TOP_HZ), *FULL_THROW_SCREECH)
    big = tightened(tamed, "full_throw")

    return normalized(big + extra_sub(len(big), FULL_THROW_SUB, float(np.abs(big).max())), THROW_PEAK_BY_TIER["full"])


def small_burst(variant: int) -> np.ndarray:
    """A pop with crackle: a dry snap, a little thump and a burst of sparks ticking away."""
    generator = generator_for(3, variant)
    seconds = 1.0
    length = len(timeline(seconds))
    time = timeline(seconds)
    pop = unit(snap(length, 1500.0, 9000.0, generator) * np.exp(-time / 0.025))
    thump = unit(placed(ignition_thump(0.25, 170.0 - 10.0 * variant, 80.0, 0.06, 0.15, 0.003, generator), length, 0)) * np.exp(-time / 0.08)
    sparks = unit(pops(length, 70, 0.02, 0.8, 0.25, 1800.0, 9000.0, generator)) * np.exp(-time / 0.35)
    crackle = unit(with_spectrum(placed(recording("fire_crackle", 0.4 * variant, 1.0), length, 0), [(1500.0, 0.0), (8000.0, 0.0), (12000.0, -10.0)])) * np.exp(-time / 0.3)
    mix = gain(2.0) * pop + gain(1.0) * thump + gain(0.0) * sparks + gain(-3.0) * crackle

    return normalized(fade_edges(saturated(mix, 2.0), 0.0005, 0.3), BURST_PEAK_BY_TIER["small"])


def medium_burst(variant: int) -> np.ndarray:
    """A round thump with a bright blast of fire, frying away: a smaller cousin of the bomb boom."""
    generator = generator_for(4, variant)
    seconds = 2.2
    length = len(timeline(seconds))
    time = timeline(seconds)
    crack = unit(snap(length, 1000.0, 9000.0, generator) * np.exp(-time / 0.05))
    thump = unit(placed(filtered(recording("distant_explosion", 0.0, 1.1 + 0.05 * variant), 35.0, 450.0), length, 0)) * np.exp(-time / 0.5)
    sub = unit(pitch_drop(seconds, 75.0, 38.0, 0.25)) * np.exp(-time / 0.35) * np.minimum(1.0, time / 0.006)
    blast = unit(bright_recording("rpg_spell_fire_04", 0.0, 0.85, length, SPECTRUM["boom"])) * np.exp(-time / 0.5)
    fry = unit(pops(length, 130, 0.03, 1.4, 0.4, 2200.0, 9500.0, generator)) * np.exp(-time / 0.55)
    mix = gain(1.0) * crack + gain(3.0) * thump + gain(2.0) * sub + gain(2.0) * blast + gain(-2.0) * fry
    dry = saturated(mix, 3.0)
    wet = dark_wet(dry, 1.2, 4500.0, -8.0, 0.015, generator)
    out = np.zeros(len(wet))
    out[:length] = dry

    return blasted(leveled(out + wet, 0.4), crack, MEDIUM_BURST_FALL, MEDIUM_BURST_TILT, BURST_PEAK_BY_TIER["medium"], 2.6)


def full_burst(variant: int) -> np.ndarray:
    """The bomb boom of the explosion under a crack of its own and a wall of fire: the fireball bursting open, flames
    roaring out of it and frying away."""
    generator = generator_for(5, variant)
    length = len(timeline(FULL_BURST_SECONDS))
    time = timeline(FULL_BURST_SECONDS)
    boom = placed(explosion_boom(variant), length, 0)
    crack = snap(length, 900.0, 8000.0, generator) + 0.8 * burst(length, 400.0, 3000.0, 0.05, generator)
    blast = bright_recording("rpg_spell_fire_04", 0.0, 0.7, length, SPECTRUM["boom"]) * np.exp(-time / 0.7)
    jet = placed(recording("flamethrower_blast", 0.08, 0.75 + 0.05 * variant), length, int(0.03 * RATE)) * np.exp(-time / 1.0)
    flames = placed(recording("flamethrower_roar", 0.5 * variant, 0.9), length, int(0.05 * RATE)) * np.exp(-time / 1.6)
    fry = pops(length, 190, 0.1, 3.2, 0.9, 1800.0, 8000.0, generator)
    body = level(boom) + gain(-2.0) * level(blast) + gain(-3.0) * level(jet) + gain(-5.0) * level(flames) + gain(-10.0) * level(fry)

    return blasted(body, crack, FULL_BURST_FALL, FULL_BURST_TILT, BURST_PEAK_BY_TIER["full"], 2.2)


def full_charge_cue() -> np.ndarray:
    """The ping when the charge reaches full (Mega Man X's full-charge chime, Zelda's spin-attack ting): a bright
    inharmonic bell that rings clear over the roar of the charge, a quick rising sweep of sparks into it and a small sub
    knock so it is felt in the hands as well as heard."""
    generator = np.random.default_rng(SEED + 99)
    seconds = 0.9
    length = len(timeline(seconds))
    time = timeline(seconds)
    bell = np.zeros(length)

    for ratio, level, decay_constant in ((1.0, 1.0, 0.32), (2.0, 0.55, 0.2), (2.76, 0.4, 0.14), (5.4, 0.2, 0.08)):
        bell += level * np.sin(2.0 * np.pi * 1318.5 * ratio * time) * np.exp(-time / decay_constant)

    bell *= np.minimum(1.0, time / 0.002)
    sweep_path = path_through(length, [(0.0, 700.0), (0.12, 6500.0), (seconds, 6500.0)])
    sweep = unit(sliding_filter(generator.standard_normal(length), sweep_path, 1.2, steps=10)) * np.minimum(1.0, time / 0.01) * np.exp(-time / 0.1)
    sparks = unit(pops(length, 40, 0.0, 0.5, 0.15, 3000.0, 10000.0, generator)) * np.exp(-time / 0.25)
    knock = unit(pitch_drop(seconds, 110.0, 55.0, 0.08)) * np.exp(-time / 0.12) * np.minimum(1.0, time / 0.004)
    mix = gain(0.0) * unit(bell) + gain(-5.0) * sweep + gain(-9.0) * sparks + gain(-4.0) * knock

    return normalized(fade_edges(mix, 0.0005, 0.35), 0.75)


MAKERS = {
    "throw": {"small": small_throw, "medium": medium_throw, "full": full_throw},
    "burst": {"small": small_burst, "medium": medium_burst, "full": full_burst},
}
# Godot AudioStreamRandomizer per set: (pitch spread, volume spread in dB)
SPREAD_BY_KIND = {"throw": (1.06, 1.0), "burst": (1.05, 1.0)}


def main() -> None:
    directory = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    directory.mkdir(parents=True, exist_ok=True)

    for kind, makers in MAKERS.items():
        for tier, make in makers.items():
            write_tier(directory, kind, tier, make)

    cue = full_charge_cue()
    write_wav(directory / "fireball_full_charge.wav", cue)
    print(f"SOUND fireball_full_charge: {len(cue) / RATE:.2f} s")


def write_tier(directory: Path, kind: str, tier: str, make) -> None:
    """The variants of one tier of one kind and the randomizer that plays one of them."""
    name = f"fireball_{kind}_{tier}"

    for variant in range(1, VARIANTS + 1):
        sound = make(variant)
        write_wav(directory / f"{name}_{variant}.wav", sound)
        print(f"SOUND {name}_{variant}: {len(sound) / RATE:.2f} s")

    write_randomizer(directory / f"{name}.tres", name, VARIANTS, *SPREAD_BY_KIND[kind])


if __name__ == "__main__":
    main()
