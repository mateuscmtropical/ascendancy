"""Creature sounds: hooves on stone and dirt, horse whinnies, the Mula sem cabeça (ghostly cry, chains,
turbo), cow moos, pig grunts and the Boitatá (hiss, roar, slithering loop). Writes the wavs and an
AudioStreamRandomizer .tres per set into art/audio/creatures.

Every animal voice starts from a real recording in art/audio/src (credited in CREDITS.md): horse whinnies (CC BY 4.0
research recordings), a cow moo (CC BY-SA 3.0), a pig grunt (CC BY 3.0), alligator bellows under the Boitatá's roar (public
domain), chain rattles, iron, stone, fire and monster throats from a CC0 RPG pack and hoof hits cut out of a CC0 recording of horses galloping by. Synthesised voices were
tried and sounded like synths (foghorn moos, kazoo grunts, chainsaw roars): only the layers around the recordings
(the flutter of the fire jet, the jaw sweep of the hiss, slithering) are synthesised.

Usage: python tools_src/compose_creature_sounds.py [output_dir]   (default art/audio/creatures)
"""

import functools
import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    RATE,
    OUTPUT_DIR as AUDIO_DIR,
    band,
    decay,
    fade_edges,
    filtered,
    normalized,
    outdoor_reverb,
    placed,
    recording,
    saturated,
    shaped_noise,
    slow_swell,
    sweep,
    timeline,
    write_wav,
)

OUTPUT_DIR = AUDIO_DIR / "creatures"
CALL_PEAK = 0.71  # -3 dBFS
STEP_PEAK = 0.6

# Whinnies cut from the recordings: (file, start s, end s). Picked by energy (the calls stand 24 dB over the floor).
WHINNY_CUTS = [
    ("horse_whinnies_a", 0.0, 2.0),
    ("horse_whinnies_a", 3.9, 8.7),
    ("horse_whinnies_b", 0.2, 3.2),
    ("horse_whinnies_b", 12.1, 16.0),
    ("horse_whinnies_b", 18.3, 20.4),
    ("stallion_call_1", 0.0, 1.5),
    ("stallion_call_3", 0.6, 2.5),
    ("stallion_call_4", 0.8, 2.7),
]
# The cry of the Mula: the longest whinnies, slowed down (deeper) under fire.
MULA_CRY_CUTS = [("horse_whinnies_a", 3.9, 8.7), ("horse_whinnies_b", 12.1, 16.0), ("horse_whinnies_b", 0.2, 3.2)]
GALLOP_RECORDING = ("horses_galloping", 3.0, 11.6)
CHAIN_RECORDINGS = ["rpg_chain_03", "rpg_chain_01", "rpg_chain_03", "rpg_chain_02", "rpg_chain_03", "rpg_chain_01"]
CHAIN_CLANG = "rpg_metal_02"
STONE_TAP = "rpg_item_stone_02"
SHOE_STRIKE = "rpg_metal_03"
FIRE_IGNITION = "rpg_spell_fire_07"
FIRE_BURST = "rpg_spell_fire_04"
FIRE_BURN = "rpg_spell_fire_03"
SERPENT_HISS = "rpg_spell_fire_05"
SERPENT_SNARL = "rpg_creature_monster_04"
ROAR_THROATS = ["rpg_creature_roar_02", "rpg_creature_roar_03"]
# Moos: (file, start s, end s, pace). One real cow, four cows by voice: younger and higher, older and lower.
MOO_CUTS = [
    ("cow_moo_mudchute", 0.15, 2.2, 1.0),
    ("cow_moo_mudchute", 0.15, 2.2, 0.88),
    ("cow_moo_mudchute", 0.45, 1.7, 1.14),
    ("cow_moo_mudchute", 0.15, 1.3, 0.8),
]
# Each moo through its own throat: a different band lifted (bright young cow, nasal, chesty old cow).
MOO_COLOURS = [(0.0, 0.0), (1200.0, 0.0), (2200.0, 0.5), (500.0, 0.5)]
PIG_CUT = ("pig_grunt_erdie", 0.0, 0.68)
GRUNT_PACES = [(1.0,), (1.12,), (0.92,), (1.05, 1.22), (0.9, 1.08), (1.3,)]
# Boitatá roars: the cleanest alligator bellows.
ROAR_CUTS = [("alligator_bellow_1", 0.8, 2.5), ("alligator_bellow_1", 8.9, 10.6), ("alligator_bellow_1", 17.5, 19.2)]
HOOF_VARIANTS = 8
CHAIN_VARIANTS = 6
MOO_VARIANTS = 4
GRUNT_VARIANTS = 6
HISS_VARIANTS = 3
ROAR_VARIANTS = 3
TURBO_SECONDS = 2.6
SLITHER_LOOP_SECONDS = 8.0


def cut(name: str, start: float, end: float, pace: float = 1.0) -> np.ndarray:
    """A stretch of a recording with soft edges and the hum and hiss under the call filtered out."""
    sound = recording(name, start, pace)[: int((end - start) / pace * RATE)]

    return fade_edges(filtered(sound, 180.0, 9000.0), 0.02, 0.12)


def gated(sound: np.ndarray, floor_db: float) -> np.ndarray:
    """Quiets what stays under floor_db below the peak (the room between the calls), with a 20 ms smoothed envelope."""
    window = np.hanning(int(0.02 * RATE))
    envelope = np.convolve(np.abs(sound), window / window.sum(), mode="same")
    threshold = envelope.max() * 10.0 ** (floor_db / 20.0)

    return sound * np.clip(envelope / threshold, 0.0, 1.0) ** 2


# ---------- hooves ----------

@functools.cache
def gallop_hits() -> list:
    """The strongest hoof hits in the gallop recording, each cut 140 ms from just before its onset."""
    name, start, end = GALLOP_RECORDING
    sound = recording(name, start)[: int((end - start) * RATE)]
    hop = int(0.005 * RATE)
    energy = np.array([np.sum(sound[index:index + hop] ** 2) for index in range(0, len(sound) - hop, hop)])
    rise = np.diff(np.log(energy + 1e-9))
    onsets = []

    for index in np.argsort(rise)[::-1]:
        if all(abs(index - other) > 24 for other in onsets):
            onsets.append(index)
        if len(onsets) == HOOF_VARIANTS * 2:
            break

    hits = [sound[max(0, onset * hop - int(0.01 * RATE)):][: int(0.14 * RATE)] for onset in sorted(onsets)]
    loudest = sorted(hits, key=lambda hit: np.abs(hit).max(), reverse=True)[:HOOF_VARIANTS]

    return [fade_edges(hit, 0.002, 0.05) for hit in loudest]


def hoof_dirt(variant: int) -> np.ndarray:
    """A real hoof hit on packed ground, with a little synthesised weight under it."""
    generator = np.random.default_rng(1200 + variant)
    hit = gallop_hits()[variant - 1]
    seconds = len(hit) / RATE
    weight = sweep(150.0, 95.0, seconds) * decay(seconds, 0.03) * generator.uniform(0.35, 0.5)

    return normalized(fade_edges(filtered(hit, 70.0, 7000.0) + weight, 0.001, 0.04), STEP_PEAK)


def hoof_stone(variant: int) -> np.ndarray:
    """Iron shoe on cobbles: the real hoof hit for the weight, a recorded stone tap for the crack of the cobble and a
    recorded dry iron strike for the shoe, each a little different in pitch per variant, plus a faint slap off the
    walls 40 ms later. Nothing tuned by synthesis: a pitched resonance here reads as coconut shells."""
    generator = np.random.default_rng(1300 + variant)
    hit = filtered(gallop_hits()[variant - 1], 150.0, 6000.0)
    length = len(hit)
    stone = recording(STONE_TAP, 0.0, generator.uniform(0.9, 1.12))
    shoe = filtered(recording(SHOE_STRIKE, 0.0, generator.uniform(0.85, 1.1)), 1500.0, 12000.0)
    hoof = 0.7 * hit / (np.abs(hit).max() + 1e-9)
    hoof += 0.8 * placed(stone * decay(len(stone) / RATE, 0.05), length, 0)
    hoof += 0.3 * placed(shoe * decay(len(shoe) / RATE, 0.02), length, int(generator.uniform(0.0, 0.004) * RATE))
    slap = placed(filtered(hoof, 400.0, 4000.0), length, int(0.04 * RATE)) * 0.15

    return normalized(fade_edges(hoof + slap, 0.0005, 0.04), STEP_PEAK)


# ---------- horses ----------

def whinny(variant: int) -> np.ndarray:
    name, start, end = WHINNY_CUTS[variant - 1]
    generator = np.random.default_rng(1400 + variant)

    return normalized(outdoor_reverb(gated(cut(name, start, end), -30.0), 0.9, 4000.0, 0.12, generator), CALL_PEAK)


# ---------- Mula sem cabeça ----------

def fire_layer(length: int, generator: np.random.Generator) -> np.ndarray:
    """Real fire: crackling and a fireplace roar from the recordings, looped to length."""
    crackle = np.resize(recording("fire_crackle", generator.uniform(0.0, 1.0)), length)
    hearth = np.resize(recording("fireplace", generator.uniform(0.0, 3.0)), length)

    return 0.7 * crackle + 0.5 * filtered(hearth, 120.0, 6000.0)


def envelope_of(sound: np.ndarray, smoothing: float) -> np.ndarray:
    window = np.hanning(int(smoothing * RATE))
    envelope = np.convolve(np.abs(sound), window / window.sum(), mode="same")

    return envelope / (envelope.max() + 1e-9)


def mula_cry(variant: int) -> np.ndarray:
    """No head, no throat: the whinny comes out of the burning stump slowed and deep, its loud parts flaring the fire
    (the flames follow the cry's envelope), with a bright saturated edge and a tail without mud."""
    generator = np.random.default_rng(1600 + variant)
    name, start, end = MULA_CRY_CUTS[variant - 1]
    voice = gated(cut(name, start, min(end, start + 3.6), pace=0.8), -30.0)
    length = len(voice)
    follow = envelope_of(voice, 0.06)
    edge = saturated(filtered(voice, 2000.0, 5000.0), 4.0) * 0.25
    flames = filtered(fire_layer(length, generator), 400.0, 9000.0) * (0.15 + 0.85 * follow)
    body = voice + edge + 0.55 * flames / (np.abs(flames).max() + 1e-9)
    tail = outdoor_reverb(fade_edges(body, 0.02, 0.25), 1.6, 3500.0, 0.3, generator)

    return normalized(fade_edges(filtered(tail, 150.0, 12000.0), 0.002, 0.3), CALL_PEAK)


def chains(variant: int) -> np.ndarray:
    """The broken chains swinging on the running body: a recorded chain rattle pitched 3-6 semitones down for iron
    weight, with a recorded dull iron clang under it, also pitched down."""
    generator = np.random.default_rng(1700 + variant)
    name = CHAIN_RECORDINGS[(variant - 1) % len(CHAIN_RECORDINGS)]
    rattle = filtered(recording(name, 0.0, generator.uniform(0.7, 0.84)), 200.0, 6000.0)
    clang = filtered(recording(CHAIN_CLANG, 0.0, generator.uniform(0.6, 0.75)), 200.0, 5000.0)
    length = max(len(rattle), len(clang)) + int(0.1 * RATE)
    mix = placed(rattle, length, 0) + 0.45 * placed(clang, length, int(generator.uniform(0.0, 0.08) * RATE))

    return normalized(fade_edges(mix, 0.001, 0.08), STEP_PEAK * 0.8)


def mula_turbo() -> np.ndarray:
    """The fire jet out of the back: a recorded flame ignition 'whump', a recorded roaring burst and a sustained
    crackling burn looped under a flame jet that flutters like a torch in the wind (irregular 15-30 Hz), fading out
    as the jet dies."""
    generator = np.random.default_rng(1800)
    time = timeline(TURBO_SECONDS)
    length = len(time)
    envelope = np.minimum(1.0, time / 0.08) * np.clip((TURBO_SECONDS - time) / 0.7, 0.0, 1.0)
    flutter = 0.6 + 0.4 * (0.5 + 0.5 * shaped_noise(length, band(15.0, 30.0, 3.0), generator))
    jet = shaped_noise(length, band(150.0, 3000.0, 1.5), generator) * flutter * envelope
    ignition = placed(recording(FIRE_IGNITION), length, 0)
    burst = placed(recording(FIRE_BURST, 0.0, 0.9), length, int(0.03 * RATE))
    burn = np.resize(recording(FIRE_BURN), length) * envelope
    crackle = fire_layer(length, generator) * envelope
    blast = 0.35 * jet + 1.0 * ignition + 0.8 * burst + 0.6 * burn + 0.4 * crackle

    return normalized(outdoor_reverb(saturated(blast, 1.3), 1.2, 4000.0, 0.15, generator), CALL_PEAK)


# ---------- cow, pig ----------

def moo(variant: int) -> np.ndarray:
    """A real cow, a little higher or lower so the four don't repeat."""
    generator = np.random.default_rng(1900 + variant)
    name, start, end, pace = MOO_CUTS[variant - 1]
    colour_hz, colour_gain = MOO_COLOURS[variant - 1]
    call = gated(cut(name, start, end, pace), -32.0)

    if colour_gain > 0.0:
        call = call + colour_gain * filtered(call, colour_hz * 0.7, colour_hz * 1.4)

    return normalized(outdoor_reverb(fade_edges(call, 0.05, 0.05), 1.0, 3500.0, 0.12, generator), CALL_PEAK)


def grunt(variant: int) -> np.ndarray:
    """A real pig grunt, once or twice in a row, at a slightly different pitch each time."""
    generator = np.random.default_rng(2000 + variant)
    name, start, end = PIG_CUT
    paces = GRUNT_PACES[variant - 1]
    pieces = []

    for pace in paces:
        length = generator.uniform(0.6, 1.0) * (end - start)
        grunt_sound = cut(name, start, start + length, pace * generator.uniform(0.95, 1.05))
        nasal = filtered(grunt_sound, 1000.0, 3000.0)
        pieces.append((grunt_sound + 0.6 * nasal) * generator.uniform(0.6, 1.0))
        pieces.append(np.zeros(int(generator.uniform(0.05, 0.12) * RATE)))

    return normalized(outdoor_reverb(np.concatenate(pieces), 0.6, 4000.0, 0.08, generator), CALL_PEAK * 0.85)


# ---------- Boitatá ----------

def hiss(variant: int) -> np.ndarray:
    """The fire serpent's hiss: a recorded raspy snarl for the bite, then a recorded bright flame hiss stretched
    into breath through a mouth that opens (a resonance sweeping 1.5 -> 5 kHz in eight steps), rattling irregularly,
    with embers sizzling inside."""
    generator = np.random.default_rng(2100 + variant)
    flame = recording(SERPENT_HISS, 0.0, generator.uniform(0.55, 0.7))
    length = len(flame)
    time = np.arange(length) / RATE
    seconds = length / RATE
    frequencies = np.fft.rfftfreq(length, 1.0 / RATE)
    rattle = 0.7 + 0.3 * shaped_noise(length, band(18.0, 45.0, 3.0), generator)
    air = np.zeros(length)

    for piece in range(8):
        low, high = int(piece * length / 8), int((piece + 1) * length / 8)
        centre = 1500.0 + 3500.0 * min(1.0, (piece + 0.5) / 8 * 1.6)
        resonance = 0.4 + 1.0 / (1.0 + ((frequencies - centre) / 900.0) ** 2)
        shaped = np.fft.irfft(np.fft.rfft(flame) * resonance, length)
        air[low:high] = shaped[low:high]

    envelope = np.minimum(1.0, time / 0.015) * np.clip((seconds - time) / 0.3, 0.0, 1.0)
    snarl = placed(recording(SERPENT_SNARL, 0.0, generator.uniform(0.75, 0.9)), length, 0)
    sizzle = fire_layer(length, generator) * 0.25
    call = (air / (np.abs(air).max() + 1e-9) * rattle + sizzle) * envelope + 0.6 * snarl

    return normalized(outdoor_reverb(fade_edges(call, 0.002, 0.2), 1.0, 6000.0, 0.12, generator), CALL_PEAK)


def roar(variant: int) -> np.ndarray:
    """The Boitatá's roar: a recorded monster roar for the throat, a real alligator bellow slowed under it for the
    size, a recorded flame hiss over it and fire flaring with its loud parts, ending in a long open-air tail."""
    generator = np.random.default_rng(2200 + variant)
    name, start, end = ROAR_CUTS[variant - 1]
    bellow = gated(cut(name, start, end, pace=0.82), -30.0)
    throat = recording(ROAR_THROATS[(variant - 1) % len(ROAR_THROATS)], 0.0, generator.uniform(0.7, 0.8))
    length = max(len(bellow), len(throat))
    bellow = placed(bellow, length, 0)
    throat = placed(throat, length, 0)
    follow = envelope_of(bellow + throat, 0.08)
    breath = placed(recording(SERPENT_HISS, 0.0, 0.8), length, int(0.05 * RATE)) * 0.3
    flames = fire_layer(length, generator) * (0.2 + 0.8 * follow)
    body = 0.8 * throat + 0.7 * bellow / (np.abs(bellow).max() + 1e-9) + breath + 0.4 * flames / (np.abs(flames).max() + 1e-9)
    tail = outdoor_reverb(fade_edges(saturated(body, 1.3), 0.01, 0.3), 2.0, 3500.0, 0.3, generator)

    return normalized(filtered(tail, 60.0, 12000.0), CALL_PEAK)


def slither_loop() -> np.ndarray:
    """Seamless loop of a long body sliding over grass and dirt: scales scraping in slow waves, gritty friction ticks
    on the peaks, the weight of the body underneath and embers crackling where it passes."""
    generator = np.random.default_rng(2300)
    length = int(SLITHER_LOOP_SECONDS * RATE)
    waves = slow_swell(length, (5, 8, 13), 0.7, generator)
    scrape = shaped_noise(length, band(900.0, 5000.0, 2.0), generator) * waves
    tick_count = int(SLITHER_LOOP_SECONDS * 120)
    positions = generator.integers(0, length, tick_count)
    keep = generator.uniform(0.0, 1.0, tick_count) < waves[positions] ** 2
    grit = np.zeros(length)
    grit[positions[keep]] = generator.uniform(-1.0, 1.0, int(keep.sum()))
    grit = filtered(np.convolve(grit, np.hanning(7), mode="same"), 2000.0, 7000.0)
    body = shaped_noise(length, band(40.0, 160.0, 2.0), generator) * waves
    embers = np.resize(recording("fire_crackle"), length) * 0.25
    loop = 0.5 * scrape + 0.8 * grit / (np.abs(grit).max() + 1e-9) + 0.5 * body + embers

    return normalized(loop, STEP_PEAK)


SOUNDS = {
    **{f"hoof_dirt_{variant}": (lambda variant=variant: hoof_dirt(variant)) for variant in range(1, HOOF_VARIANTS + 1)},
    **{f"hoof_stone_{variant}": (lambda variant=variant: hoof_stone(variant)) for variant in range(1, HOOF_VARIANTS + 1)},
    **{f"horse_whinny_{variant}": (lambda variant=variant: whinny(variant)) for variant in range(1, len(WHINNY_CUTS) + 1)},
    **{f"mula_cry_{variant}": (lambda variant=variant: mula_cry(variant)) for variant in range(1, len(MULA_CRY_CUTS) + 1)},
    **{f"mula_chains_{variant}": (lambda variant=variant: chains(variant)) for variant in range(1, CHAIN_VARIANTS + 1)},
    "mula_turbo": mula_turbo,
    **{f"cow_moo_{variant}": (lambda variant=variant: moo(variant)) for variant in range(1, MOO_VARIANTS + 1)},
    **{f"pig_grunt_{variant}": (lambda variant=variant: grunt(variant)) for variant in range(1, GRUNT_VARIANTS + 1)},
    **{f"boitata_hiss_{variant}": (lambda variant=variant: hiss(variant)) for variant in range(1, HISS_VARIANTS + 1)},
    **{f"boitata_roar_{variant}": (lambda variant=variant: roar(variant)) for variant in range(1, ROAR_VARIANTS + 1)},
    "boitata_slither_loop": slither_loop,
}

# Godot AudioStreamRandomizer per set: (wav names, pitch spread, volume spread in dB)
RANDOMIZERS = {
    "hoof_dirt": ([f"hoof_dirt_{variant}" for variant in range(1, HOOF_VARIANTS + 1)], 1.08, 3.0),
    "hoof_stone": ([f"hoof_stone_{variant}" for variant in range(1, HOOF_VARIANTS + 1)], 1.08, 3.0),
    "horse_calls": (
        [f"horse_whinny_{variant}" for variant in range(1, len(WHINNY_CUTS) + 1)],
        1.05,
        2.0,
    ),
    "mula_cry": ([f"mula_cry_{variant}" for variant in range(1, len(MULA_CRY_CUTS) + 1)], 1.06, 1.5),
    "mula_chains": ([f"mula_chains_{variant}" for variant in range(1, CHAIN_VARIANTS + 1)], 1.1, 3.0),
    "cow_moo": ([f"cow_moo_{variant}" for variant in range(1, MOO_VARIANTS + 1)], 1.06, 2.0),
    "pig_grunt": ([f"pig_grunt_{variant}" for variant in range(1, GRUNT_VARIANTS + 1)], 1.1, 2.0),
    "boitata_hiss": ([f"boitata_hiss_{variant}" for variant in range(1, HISS_VARIANTS + 1)], 1.06, 1.5),
    "boitata_roar": ([f"boitata_roar_{variant}" for variant in range(1, ROAR_VARIANTS + 1)], 1.04, 1.0),
}


def write_randomizer(path: Path, names: list, pitch_spread: float, volume_spread: float) -> None:
    """Godot resource that plays one of the set's wavs at random, with pitch and volume jitter."""
    resources = [f'[ext_resource type="AudioStream" path="res://art/audio/creatures/{name}.wav" id="{index}"]' for index, name in enumerate(names, 1)]
    streams = [f'stream_{index - 1}/stream = ExtResource("{index}")' for index in range(1, len(names) + 1)]
    header = [f'[gd_resource type="AudioStreamRandomizer" load_steps={len(names) + 1} format=3]', ""]
    body = ["", "[resource]", f"random_pitch = {pitch_spread}", f"random_volume_offset_db = {volume_spread}", f"streams_count = {len(names)}"]

    path.write_text("\n".join(header + resources + body + streams) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(output_dir / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")

    for name, settings in RANDOMIZERS.items():
        write_randomizer(output_dir / f"{name}.tres", *settings)


if __name__ == "__main__":
    main()
