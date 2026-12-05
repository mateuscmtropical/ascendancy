"""Synthesise the game's sound effects and ambience loops: footsteps, jump take-offs and landings on stone, grass,
wood and dirt (with a Godot AudioStreamRandomizer .tres per set), the air cut by a punch or a kick, the spells, the
fountain's water, the town's breeze and birdsong, the cathedral bell and the menu sounds. Almost all of it is
synthesised; the spells and the fire also layer CC0 recordings (explosions, thunder, rumble, falling rock, fireball
whoosh, crackling fire, fireplace, swishes, flamethrower, fuel fire rush, flame burst) trimmed into
art/audio/src (credited in CREDITS.md, ignored by Godot), mixed with the synthesised sub-bass, crack and tail.

Noise is shaped in the frequency domain (FFT of white noise times a spectral envelope), which makes every loop
periodic: the end flows into the start with no seam. Events (droplets, chirps) are placed modulo the loop length.

Usage: python tools_src/compose_sounds.py [output_dir]   (default art/audio)
"""

import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100
PEAK = 0.89  # -1 dBFS
OUTPUT_DIR = Path(__file__).resolve().parent.parent / "art" / "audio"
RECORDINGS_DIR = OUTPUT_DIR / "src"


def timeline(seconds: float) -> np.ndarray:
    return np.arange(round(seconds * RATE)) / RATE


def shaped_noise(length: int, envelope, generator: np.random.Generator) -> np.ndarray:
    """White noise filtered by envelope(frequencies) -> gain; periodic over length."""
    spectrum = np.fft.rfft(generator.standard_normal(length))
    frequencies = np.fft.rfftfreq(length, 1.0 / RATE)
    shaped = np.fft.irfft(spectrum * envelope(frequencies), length)

    return shaped / (np.abs(shaped).max() + 1e-9)


def band(low: float, high: float, slope: float = 2.0):
    """Smooth band-pass gain: flat between low and high, falling off as a power law outside."""
    def envelope(frequencies: np.ndarray) -> np.ndarray:
        safe = np.maximum(frequencies, 1.0)
        rise = 1.0 / (1.0 + (low / safe) ** slope)
        fall = 1.0 / (1.0 + (safe / high) ** slope)

        return rise * fall

    return envelope


def slow_swell(length: int, cycles: tuple, depth: float, generator: np.random.Generator) -> np.ndarray:
    """Gentle periodic modulation: a sum of sines with whole cycles per loop, between 1 - depth and 1."""
    phase = np.arange(length) / length * 2.0 * np.pi
    wave_sum = sum(np.sin(cycle * phase + generator.uniform(0.0, 2.0 * np.pi)) / (index + 1) for index, cycle in enumerate(cycles))
    normalized = (wave_sum - wave_sum.min()) / (wave_sum.max() - wave_sum.min() + 1e-9)

    return 1.0 - depth + depth * normalized


def add_wrapped(target: np.ndarray, sound: np.ndarray, start: int) -> None:
    """Mix sound into target at start, wrapping past the end so loops stay seamless."""
    indices = (start + np.arange(len(sound))) % len(target)
    np.add.at(target, indices, sound)


def decay(seconds: float, time_constant: float) -> np.ndarray:
    return np.exp(-timeline(seconds) / time_constant)


def sweep(start_hz: float, end_hz: float, seconds: float) -> np.ndarray:
    """Sine gliding exponentially from start_hz to end_hz."""
    time = timeline(seconds)
    frequency = start_hz * (end_hz / start_hz) ** (time / seconds)

    return np.sin(2.0 * np.pi * np.cumsum(frequency) / RATE)


def fade_edges(sound: np.ndarray, attack: float, release: float) -> np.ndarray:
    count = len(sound)
    ramp_in = np.minimum(1.0, np.arange(count) / max(1, attack * RATE))
    ramp_out = np.minimum(1.0, (count - np.arange(count)) / max(1, release * RATE))

    return sound * ramp_in * ramp_out


def normalized(sound: np.ndarray, peak: float = PEAK) -> np.ndarray:
    return sound / (np.abs(sound).max() + 1e-9) * peak


# ---------- one-shots ----------

def thud(seconds: float, hz: float, time_constant: float) -> np.ndarray:
    """Low body thump of a foot landing: a sine dropping a little in pitch as it dies."""
    return sweep(hz * 1.3, hz, seconds) * decay(seconds, time_constant)


def burst(length: int, low: float, high: float, time_constant: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Band of noise starting at delay with an exponential decay."""
    sound = np.zeros(length)
    sound[delay:] = shaped_noise(length - delay, band(low, high, 2.0), generator) * decay((length - delay) / RATE, time_constant)

    return sound


def delayed(length: int, sound: np.ndarray, delay: int) -> np.ndarray:
    placed = np.zeros(length)
    placed[delay:] = sound[:length - delay]

    return placed


def crackle(length: int, density: float, time_constant: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Many tiny bright ticks thinning out over time: blades of grass and twigs bending under the sole."""
    ticks = np.zeros(length)
    count = int(density * time_constant * 4.0)
    positions = delay + (generator.exponential(time_constant, count) * RATE).astype(int)
    positions = positions[positions < length]
    ticks[positions] = generator.uniform(-1.0, 1.0, len(positions))

    return np.convolve(ticks, np.hanning(9), mode="same")


def wood_knock(length: int, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Hollow board: a few resonant modes of a plank over a joist, each with its own short decay."""
    time = timeline(length / RATE)
    base_hz = generator.uniform(105.0, 165.0)
    modes = ((1.0, 1.0, 0.07), (2.32, 0.55, 0.045), (3.9, 0.3, 0.03), (6.1, 0.15, 0.02))
    tone = sum(amplitude * np.sin(2.0 * np.pi * base_hz * ratio * generator.uniform(0.97, 1.03) * time) * np.exp(-time / time_constant) for ratio, amplitude, time_constant in modes)

    return delayed(length, tone, delay)


def creak(length: int, generator: np.random.Generator) -> np.ndarray:
    """Short creak of a loose board: a narrow tone gliding down, rough with fast amplitude flutter."""
    seconds = generator.uniform(0.12, 0.2)
    time = timeline(seconds)
    flutter = 0.6 + 0.4 * np.sin(2.0 * np.pi * generator.uniform(35.0, 60.0) * time)
    tone = sweep(generator.uniform(500.0, 800.0), generator.uniform(380.0, 520.0), seconds) * flutter * np.hanning(len(time))

    return delayed(length, np.pad(tone, (0, length)), int(generator.uniform(0.04, 0.08) * RATE))


def stone_contact(length: int, weight: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Leather sole on stone: a soft muffled knock and a short gritty scrape."""
    knock = delayed(length, thud(length / RATE, generator.uniform(80.0, 120.0), 0.02), delay)
    body = burst(length, generator.uniform(250.0, 450.0), generator.uniform(1400.0, 2200.0), generator.uniform(0.012, 0.022), generator, delay)
    grit = burst(length, 2500.0, 7000.0, generator.uniform(0.004, 0.008), generator, delay)

    return weight * (0.8 * knock + 0.9 * body + generator.uniform(0.1, 0.3) * grit)


def grass_contact(length: int, weight: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Sole pressing into lawn: a dull soft thump under a swish of leaves and fine crackle."""
    knock = delayed(length, thud(length / RATE, generator.uniform(60.0, 85.0), 0.03), delay)
    swish = burst(length, generator.uniform(900.0, 1500.0), generator.uniform(4500.0, 7000.0), generator.uniform(0.04, 0.07), generator, delay)
    ticks = crackle(length, generator.uniform(2500.0, 4500.0), generator.uniform(0.03, 0.06), generator, delay)

    return weight * (0.35 * knock + 0.55 * swish + 0.45 * normalized(ticks, 1.0))


def wood_contact(length: int, weight: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Boot on floorboards: the board's hollow knock plus a dry click of the heel."""
    click = burst(length, 1200.0, 5000.0, generator.uniform(0.003, 0.006), generator, delay)

    return weight * (0.9 * wood_knock(length, generator, delay) + 0.35 * click)


def dirt_contact(length: int, weight: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Sole on packed farm earth: a muffled low thump, the soft crush of loose soil and a few small pebbles."""
    knock = delayed(length, thud(length / RATE, generator.uniform(55.0, 80.0), 0.035), delay)
    crush = burst(length, generator.uniform(180.0, 320.0), generator.uniform(1100.0, 1800.0), generator.uniform(0.03, 0.05), generator, delay)
    pebbles = crackle(length, generator.uniform(600.0, 1100.0), generator.uniform(0.02, 0.04), generator, delay)

    return weight * (0.6 * knock + 0.7 * crush + 0.3 * normalized(pebbles, 1.0))


CONTACT_BY_SURFACE = {"stone": stone_contact, "grass": grass_contact, "wood": wood_contact, "dirt": dirt_contact}
SEED_BY_SURFACE = {"stone": 100, "grass": 200, "wood": 300, "dirt": 400}


def footstep(surface: str, variant: int) -> np.ndarray:
    """One step: heel strike then the roll onto the toe; gap, weights and tone change from variant to variant."""
    generator = np.random.default_rng(SEED_BY_SURFACE[surface] + variant)
    contact = CONTACT_BY_SURFACE[surface]
    length = int(0.32 * RATE)
    toe_delay = int(generator.uniform(0.045, 0.09) * RATE)
    heel = contact(length, 1.0, generator)
    toe = contact(length, generator.uniform(0.3, 0.6), generator, toe_delay)
    board_creak = creak(length, generator) * 0.25 if surface == "wood" and variant % 3 == 0 else np.zeros(length)

    return normalized(fade_edges(heel + toe + board_creak, 0.001, 0.04), generator.uniform(0.5, 0.75))


def jump_takeoff(surface: str, variant: int) -> np.ndarray:
    """Push-off of a jump: both soles scuff as the weight leaves the ground, lighter than a step."""
    generator = np.random.default_rng(SEED_BY_SURFACE[surface] + 50 + variant)
    contact = CONTACT_BY_SURFACE[surface]
    length = int(0.3 * RATE)
    scuff = burst(length, 900.0, 5000.0, 0.05, generator, int(0.01 * RATE))
    push = contact(length, 0.6, generator) + contact(length, 0.5, generator, int(generator.uniform(0.015, 0.03) * RATE))

    return normalized(fade_edges(push + 0.25 * scuff, 0.002, 0.05), 0.45)


def jump_landing(surface: str, variant: int) -> np.ndarray:
    """Both feet land a few hundredths apart: heavier, with a deep body thump and a longer settle."""
    generator = np.random.default_rng(SEED_BY_SURFACE[surface] + 80 + variant)
    contact = CONTACT_BY_SURFACE[surface]
    length = int(0.5 * RATE)
    second_foot = int(generator.uniform(0.02, 0.045) * RATE)
    body = thud(length / RATE, generator.uniform(50.0, 65.0), 0.06)
    feet = contact(length, 1.0, generator) + contact(length, generator.uniform(0.7, 0.9), generator, second_foot)
    settle = contact(length, 0.25, generator, int(generator.uniform(0.12, 0.18) * RATE))

    return normalized(fade_edges(feet + 0.7 * body + settle, 0.001, 0.08), 0.85)


# Air cut by a limb, per attack: (seconds, when the swing is fastest, how long the rush lasts, low band, high band, peak).
# The game starts the sound SWING_LEAD_SECONDS before the blow lands (features/combat/unarmed_fighter.gd), so the
# fastest instant has to sit that far into the sound.
SWING_BY_ATTACK = {
    "punch": (0.22, 0.09, 0.032, (500.0, 1800.0), (1800.0, 7000.0), 0.5),
    "kick": (0.34, 0.1, 0.05, (220.0, 900.0), (900.0, 4200.0), 0.7),
}
SEED_BY_ATTACK = {"punch": 500, "kick": 600}
SWING_VARIANTS = 4


def swing(attack: str, variant: int) -> np.ndarray:
    """Whoosh of a punch or a kick: a rush of air that swells and brightens up to the fastest instant and dies after it,
    with the dull flap of the sleeve or the trouser leg right behind."""
    generator = np.random.default_rng(SEED_BY_ATTACK[attack] + variant)
    seconds, fastest, rush_seconds, low_band, high_band, peak = SWING_BY_ATTACK[attack]
    length = int(seconds * RATE)
    time = timeline(seconds)[:length]
    rush = np.exp(-0.5 * ((time - fastest) / (rush_seconds * generator.uniform(0.85, 1.15))) ** 2)
    air = shaped_noise(length, band(*low_band), generator) * rush ** 0.6
    hiss = shaped_noise(length, band(*high_band), generator) * rush ** 1.6
    flap = burst(length, 120.0, 500.0, 0.03, generator, int((fastest + 0.01) * RATE))

    return normalized(fade_edges(air + generator.uniform(0.7, 1.0) * hiss + 0.35 * flap, 0.004, 0.05), peak)


DESTRUCTION_VARIANTS = 4
SEED_BY_DESTRUCTION = {"hit_wood": 700, "hit_stone": 710, "break_wood": 720, "break_stone": 730, "debris_wood": 740, "debris_stone": 750}


def scattered(length: int, count: int, start: float, end: float, make, generator: np.random.Generator) -> np.ndarray:
    """count copies of make(length, generator, delay) at random instants between start and end seconds, quieter later."""
    total = np.zeros(length)

    for index in range(count):
        at = generator.uniform(start, end)
        total += make(length, generator, int(at * RATE)) * generator.uniform(0.3, 1.0) * (1.0 - 0.6 * (at - start) / (end - start + 1e-9))

    return total


def stone_clack(length: int, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """A chunk of stone hitting the ground: a short low knock and a dry gritty click."""
    knock = delayed(length, thud(length / RATE, generator.uniform(110.0, 190.0), generator.uniform(0.015, 0.03)), delay)
    click = burst(length, generator.uniform(500.0, 900.0), generator.uniform(2500.0, 4500.0), generator.uniform(0.008, 0.02), generator, delay)

    return 0.8 * knock + 0.9 * click


def destruction(kind: str, variant: int) -> np.ndarray:
    """Sounds of things being hit and broken; the game plays them lower and louder the stronger the blow
    (Destruction.play_sound_at), so each is written at the size of a medium blow."""
    generator = np.random.default_rng(SEED_BY_DESTRUCTION[kind] + variant)
    return normalized(fade_edges(DESTRUCTION_MAKERS[kind](generator), 0.002, 0.08))


def hit_wood(generator: np.random.Generator) -> np.ndarray:
    """Fist or boot on a board that holds: hollow knock of the planks, the dull thump of the blow and a rattle."""
    length = int(0.45 * RATE)
    blow = delayed(length, thud(length / RATE, generator.uniform(70.0, 95.0), 0.04), 0)
    rattle = scattered(length, 3, 0.03, 0.12, wood_knock, generator)

    return 0.9 * wood_knock(length, generator) + 0.7 * blow + 0.3 * rattle + 0.25 * burst(length, 1500.0, 5000.0, 0.005, generator)


def hit_stone(generator: np.random.Generator) -> np.ndarray:
    """Blow on solid stone: a dead heavy thump with almost no ring and a puff of grit."""
    length = int(0.4 * RATE)
    blow = thud(length / RATE, generator.uniform(55.0, 75.0), 0.05)
    grit = burst(length, 1800.0, 6000.0, generator.uniform(0.01, 0.02), generator)

    return blow + 0.35 * burst(length, 200.0, 900.0, 0.03, generator) + 0.2 * grit


def break_wood(generator: np.random.Generator) -> np.ndarray:
    """Planks giving way: a sharp crack, the dry tearing of splinters and the boards clattering down after it."""
    length = int(1.3 * RATE)
    crack = burst(length, 300.0, 6000.0, generator.uniform(0.006, 0.012), generator) + delayed(length, thud(length / RATE, 85.0, 0.06), 0)
    splinters = normalized(crackle(length, generator.uniform(6000.0, 9000.0), 0.09, generator, int(0.01 * RATE)), 1.0)
    clatter = scattered(length, 7, 0.15, 0.9, wood_knock, generator)

    return 1.0 * crack + 0.5 * splinters + 0.6 * clatter


def break_stone(generator: np.random.Generator) -> np.ndarray:
    """Masonry coming apart: a deep boom, the rumble of the blocks sliding and a long patter of chunks landing."""
    length = int(2.2 * RATE)
    boom = thud(length / RATE, generator.uniform(42.0, 55.0), 0.25)
    rumble = burst(length, 40.0, 400.0, 0.5, generator)
    crumble = normalized(crackle(length, generator.uniform(1500.0, 2500.0), 0.35, generator, int(0.05 * RATE)), 1.0)
    chunks = scattered(length, 14, 0.1, 1.6, stone_clack, generator)

    return 1.0 * boom + 0.7 * rumble + 0.25 * crumble + 0.5 * chunks


def debris_wood(generator: np.random.Generator) -> np.ndarray:
    """A loose plank landing: one hollow knock and a smaller bounce."""
    length = int(0.35 * RATE)

    return wood_knock(length, generator) + 0.4 * wood_knock(length, generator, int(generator.uniform(0.08, 0.14) * RATE))


def debris_stone(generator: np.random.Generator) -> np.ndarray:
    """A stone block landing: a clack and a small second hit as it settles."""
    length = int(0.35 * RATE)

    return stone_clack(length, generator) + 0.35 * stone_clack(length, generator, int(generator.uniform(0.07, 0.12) * RATE))


DESTRUCTION_MAKERS = {"hit_wood": hit_wood, "hit_stone": hit_stone, "break_wood": break_wood, "break_stone": break_stone, "debris_wood": debris_wood, "debris_stone": debris_stone}


# ---------- spells: weight comes from layers ----------
# Every spell hit stacks a sub-bass drop (30-60 Hz, felt more than heard), a short mid crack that gives the attack,
# a push of air, a tail of crackles or debris and an outdoor reverb, then a soft saturation that packs the layers
# together so a hit sounds dense instead of thin. Casts and charges peak lower and end sooner than the hits.
HIT_PEAK = PEAK
CAST_PEAK = 0.71  # -3 dBFS
CHARGE_PEAK = 0.6  # -4.4 dBFS
# The fireball throw is the ignition hit now (its roar flies with the ball), so it peaks like a hit.
THROW_PEAK = HIT_PEAK


def sub_drop(seconds: float, start_hz: float, end_hz: float, time_constant: float) -> np.ndarray:
    """Sub-bass thump: a sine falling in pitch with a 3 ms attack, so the speaker pushes instead of clicking."""
    return sweep(start_hz, end_hz, seconds) * decay(seconds, time_constant) * np.minimum(1.0, timeline(seconds) / 0.003)


def snap(length: int, low: float, high: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Mid crack of the attack: a very short band of noise over an even shorter brighter tick."""
    return burst(length, low, high, 0.012, generator, delay) + 0.7 * burst(length, high * 0.5, high * 2.0, 0.003, generator, delay)


def air_push(length: int, low: float, high: float, rise: float, time_constant: float, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """Whoosh of displaced air: filtered noise swelling for rise seconds and then dying out."""
    time = np.arange(length - delay) / RATE
    envelope = np.minimum(1.0, time / rise) * np.exp(-np.maximum(time - rise, 0.0) / time_constant)
    sound = np.zeros(length)
    sound[delay:] = shaped_noise(length - delay, band(low, high, 2.0), generator) * envelope

    return sound


def saturated(sound: np.ndarray, drive: float) -> np.ndarray:
    """Soft tanh saturation: tames the peaks and lifts the body of the layers (denser, louder at the same peak)."""
    level = np.abs(sound).max() + 1e-9

    return np.tanh(drive * sound / level) / np.tanh(drive)


def outdoor_reverb(sound: np.ndarray, seconds: float, brightness: float, mix: float, generator: np.random.Generator, loop: bool = False) -> np.ndarray:
    """Open-air tail: convolution with filtered noise decaying 60 dB over seconds, after a short pre-delay (the
    first reflection off the ground and the hills). The sound grows by the tail; a loop wraps it around instead."""
    tail = int(seconds * RATE)
    pre_delay = int(0.018 * RATE)
    response = np.zeros(tail)
    response[pre_delay:] = shaped_noise(tail - pre_delay, band(90.0, brightness, 1.5), generator) * decay((tail - pre_delay) / RATE, seconds / 6.9)
    size = len(sound) if loop else len(sound) + tail
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(response, size), size)
    dry = np.zeros(size)
    dry[:len(sound)] = sound

    return dry + mix * wet / (np.abs(wet).max() + 1e-9) * np.abs(sound).max()


def recording(name: str, start: float = 0.0, pace: float = 1.0) -> np.ndarray:
    """A CC0 recording from art/audio/src (mono 44.1 kHz), from start seconds, at peak 1. pace < 1 plays it slower
    and deeper (resampled, like a tape), pace > 1 faster and brighter."""
    with wave.open(str(RECORDINGS_DIR / f"{name}.wav")) as wav_file:
        samples = np.frombuffer(wav_file.readframes(wav_file.getnframes()), "<i2").astype(float)

    samples = samples[int(start * RATE):]
    resampled = np.interp(np.arange(0.0, len(samples) - 1, pace), np.arange(len(samples)), samples)

    return resampled / (np.abs(resampled).max() + 1e-9)


def looped(sound: np.ndarray, length: int, fade: int) -> np.ndarray:
    """The first length samples of sound as a seamless loop: the fade samples right after the loop point are
    crossfaded (equal power) into its start, so the end flows into the beginning. sound needs length + fade samples."""
    body = sound[:length].copy()
    ramp = np.linspace(0.0, 1.0, fade)
    body[:fade] = body[:fade] * np.sqrt(ramp) + sound[length:length + fade] * np.sqrt(1.0 - ramp)

    return body


def filtered(sound: np.ndarray, low: float, high: float) -> np.ndarray:
    """Sound through the smooth band-pass of band(): far away the highs fade first."""
    frequencies = np.fft.rfftfreq(len(sound), 1.0 / RATE)

    return np.fft.irfft(np.fft.rfft(sound) * band(low, high, 2.0)(frequencies), len(sound))


def placed(sound: np.ndarray, length: int, delay: int) -> np.ndarray:
    """sound starting at delay inside a buffer of length samples (cut at the end, silence where it is shorter)."""
    buffer = np.zeros(length)
    count = min(len(sound), length - delay)
    buffer[delay:delay + count] = sound[:count]

    return buffer


def falling_rock(length: int, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """One recorded chunk of rock landing (falling or breaking at random), a little off in pitch, muffled by distance."""
    name = ("rock_falling", "rock_breaking")[int(generator.integers(0, 2))]

    return placed(filtered(recording(name, 0.0, generator.uniform(0.8, 1.05)), 80.0, 4000.0), length, delay)


BOOM_VARIANTS = 3
# The body of each blast variant: a recorded explosion, played at a slightly different pace each time.
BOOM_BODY_BY_VARIANT = {1: "cannon_blast", 2: "distant_explosion", 3: "synthetic_explosion"}
SWISH_BY_VARIANT = {1: "swish_1", 2: "swish_5", 3: "swish_1"}
# Pace of the recorded thunder crack in each lava-strike variant.
STRIKE_THUNDER_PACE = {1: 1.0, 2: 0.9, 3: 1.1}
# Seconds the bolt takes to land: ExplosionSpell.HUSH_SECONDS * ExplosionEffect.STRIKE_LAND_SHARE.
STRIKE_FALL = 0.24
SEED_BY_SPELL = {"explosion_charge": 800, "circle_sealed": 805, "explosion_boom": 810, "fire_loop": 820, "cleave_slash": 830, "cleave_charge": 840, "explosion_strike": 850, "explosion_boom_max": 890}
SLASH_VARIANTS = 3
STRIKE_VARIANTS = 3


# The explosion charge: CHARGE_RISE seconds of rise (ExplosionSpell.FULL_CHARGE_SECONDS), then CHARGE_HOLD seconds at
# full power that the game loops while the full charge is held (loop points in explosion_charge.wav.import). Every
# layer is periodic over the hold: whole-number frequencies, whole pulses per second and noise tiled from one
# CHARGE_HOLD-long periodic buffer, so the loop has no seam. CHARGE_RISE is ChargeCircles.FULL_SECONDS.
CHARGE_RISE = 22.0
CHARGE_HOLD = 1.0
# Chorus of the tonal riser: Hz added to each voice (the last one an octave below), ending on whole numbers.
RISER_DETUNE_HZ = (0.0, 7.0, -6.0)
RISER_START_HZ = 400.0
RISER_END_HZ = 1800.0
CHARGE_PULSES_PER_SECOND = (2.0, 6.0)
# Extra saturation drive at the full charge.
CHARGE_FULL_DRIVE = 2.0


def charge_progress(seconds: float) -> np.ndarray:
    """0 to 1 over the rise of the charge, then 1 through the hold."""
    return np.minimum(timeline(seconds) / CHARGE_RISE, 1.0)


def glide_tone(start_hz: float, end_hz: float, progress: np.ndarray) -> np.ndarray:
    """Sine gliding exponentially from start_hz to end_hz as progress goes 0 to 1, steady at end_hz after it."""
    frequency = start_hz * (end_hz / start_hz) ** progress

    return np.sin(2.0 * np.pi * np.cumsum(frequency) / RATE)


def tiled_noise(length: int, envelope, generator: np.random.Generator) -> np.ndarray:
    """Shaped noise repeating every CHARGE_HOLD seconds (seamless inside the held loop)."""
    period = shaped_noise(int(CHARGE_HOLD * RATE), envelope, generator)

    return np.tile(period, length // len(period) + 1)[:length]


def explosion_charge() -> np.ndarray:
    """Power gathering for the explosion spell (CHARGE_RISE s of rise and a CHARGE_HOLD s held loop; the game cuts it
    at release): the low hum rising an octave over a sub drone, a chorus of three voices climbing from 400 Hz to
    1.8 kHz, pulses speeding up from 2 to 6 a second, crystal shimmer above 4 kHz swelling hard in the last third
    and a rumble under 120 Hz growing with it. The whole thing grows ~12 dB by itself, ending dense; the game adds a little more."""
    generator = np.random.default_rng(SEED_BY_SPELL["explosion_charge"])
    seconds = CHARGE_RISE + CHARGE_HOLD
    length = int(seconds * RATE)
    progress = charge_progress(seconds)
    hum = glide_tone(110.0, 220.0, progress) + 0.5 * glide_tone(165.0, 330.0, progress)
    drone = glide_tone(32.0, 46.0, progress) + 0.6 * glide_tone(64.0, 92.0, progress)
    voices = [glide_tone(RISER_START_HZ + detune * RISER_START_HZ / RISER_END_HZ, RISER_END_HZ + detune, progress) for detune in RISER_DETUNE_HZ]
    riser = voices[0] + 0.8 * voices[1] + 0.8 * voices[2] + 0.5 * glide_tone(RISER_START_HZ / 2.0, RISER_END_HZ / 2.0, progress)
    pulse_rate = CHARGE_PULSES_PER_SECOND[0] + (CHARGE_PULSES_PER_SECOND[1] - CHARGE_PULSES_PER_SECOND[0]) * progress
    pulse_phase = 2.0 * np.pi * np.cumsum(pulse_rate) / RATE
    pulse = 1.0 - (0.35 + 0.35 * progress) * (0.5 - 0.5 * np.cos(pulse_phase)) ** 2.0
    rumble = tiled_noise(length, band(28.0, 120.0, 3.0), generator)
    shimmer = tiled_noise(length, band(4500.0, 11000.0, 3.0), generator)
    sparkle = tiled_noise(length, band(7000.0, 14000.0, 4.0), generator) * (0.6 + 0.4 * np.sin(pulse_phase * 2.0))
    low = saturated(0.7 * hum + 1.2 * drone * (0.4 + 0.6 * progress) + 1.0 * rumble * progress ** 1.3, 1.6)
    tonal = riser * progress ** 1.5
    bright = (shimmer + 0.6 * sparkle) * (0.08 + 0.92 * np.clip((progress - 0.55) / 0.45, 0.0, 1.0) ** 1.5)
    gathered = (0.68 * low + 0.2 * tonal + 0.22 * bright) * (0.45 + 0.55 * progress ** 1.3)
    # Pushed harder into the saturation as it grows, before the pulses (they stay deep): the full charge comes out
    # dense and loud (little headroom between its average and its peak), while the start stays clean and quiet.
    drive = 1.0 + CHARGE_FULL_DRIVE * progress ** 2.0
    dense = np.tanh(drive * gathered / (np.abs(gathered).max() + 1e-9)) / np.tanh(drive)

    return normalized(fade_edges(dense * pulse, 0.15, 0.0), HIT_PEAK)


# One sound per circle of the explosion charge (ChargeCircles.COUNT): semitones over SEAL_ROOT_HZ. The steps climb a major
# pentatonic, the one before last stops on the leading note, and the last one lands on the octave, the "arrived" of it.
SEAL_SEMITONES = (0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 23, 24)
SEAL_ROOT_HZ = 110.0
BELL_PARTIALS = ((0.5, 0.7, 1.3), (1.0, 1.0, 1.1), (2.0, 0.6, 0.8), (2.4, 0.4, 0.6), (3.0, 0.35, 0.5), (4.5, 0.22, 0.3), (6.7, 0.14, 0.2))
# The closing chord, in ratios of the last note: the tonic in three octaves with its third and fifth.
SEALED_CHORD = ((0.25, 0.9), (0.5, 1.0), (0.75, 0.6), (1.0, 0.9), (1.25, 0.6), (1.5, 0.6), (2.0, 0.45), (3.0, 0.2))


def struck_bell(hz: float, time: np.ndarray, ring: float) -> np.ndarray:
    """A bronze bell, each partial paired with a slightly off one that beats against it."""
    return sum(level * (np.sin(2.0 * np.pi * hz * ratio * time) + 0.5 * np.sin(2.0 * np.pi * hz * ratio * 1.0017 * time)) * np.exp(-time / (fall * ring)) for ratio, level, fall in BELL_PARTIALS)


def circle_sealed(step: int) -> np.ndarray:
    """Circle step (1 to 12) of the explosion charge closing: a struck bell one note higher than the last, over a drum
    hit that grows from a tap to a blow, with a choir-like chord swelling behind it in the second half. The last one
    is the whole chord, a deep boom and a long shimmer: the charge is complete."""
    if step == len(SEAL_SEMITONES):
        return all_circles_sealed()

    generator = np.random.default_rng(SEED_BY_SPELL["circle_sealed"] + step)
    strength = (step - 1) / (len(SEAL_SEMITONES) - 1)
    hz = SEAL_ROOT_HZ * 2.0 ** (SEAL_SEMITONES[step - 1] / 12.0)
    seconds = 1.5 + 0.9 * strength
    time = timeline(seconds)
    # The octave below and the fifth thicken with each step, so a higher note does not read as a thinner one.
    bell = struck_bell(hz, time, 0.7 + 0.5 * strength) + strength * (0.9 * struck_bell(hz / 2.0, time, 1.2) + 0.5 * struck_bell(hz * 0.75, time, 0.9))
    drum = sub_drop(seconds, 210.0, 62.0, 0.09 + 0.2 * strength)
    skin = burst(len(time), 250.0, 2600.0, 0.02 + 0.05 * strength, generator)
    strike = burst(len(time), 2500.0, 9000.0, 0.012 + 0.015 * strength, generator)
    glass = sum(np.sin(2.0 * np.pi * hz * ratio * time) for ratio in (8.0, 12.0, 16.0)) / 3.0 * np.exp(-time / 0.35)
    swell = np.minimum(1.0, time / 0.06) * np.exp(-time / (0.4 + 0.5 * strength))
    choir = sum(np.sin(2.0 * np.pi * hz * ratio * (1.0 + off) * time) for ratio in (0.5, 1.0, 1.5, 2.0, 3.0) for off in (-0.004, 0.0, 0.004)) / 9.0 * swell
    dry = 0.5 * bell + (0.5 + 2.2 * strength) * drum + (0.1 + 1.3 * strength) * skin + (0.25 + 0.5 * strength) * strike + 0.1 * glass + 1.6 * strength * choir

    return normalized(fade_edges(outdoor_reverb(saturated(dry, 1.2 + 2.0 * strength), 1.0 + 1.0 * strength, 5000.0, 0.25 + 0.15 * strength, generator), 0.002, 0.4), HIT_PEAK)


def all_circles_sealed() -> np.ndarray:
    """The last circle: every note of the stair at once, resolved, on a double blow and a hard metallic lock (~6 s)."""
    generator = np.random.default_rng(SEED_BY_SPELL["circle_sealed"] + len(SEAL_SEMITONES))
    seconds = 4.0
    time = timeline(seconds)
    hz = SEAL_ROOT_HZ * 2.0 ** (SEAL_SEMITONES[-1] / 12.0)
    bells = struck_bell(hz, time, 2.2) + struck_bell(hz / 2.0, time, 2.6) + 0.8 * struck_bell(hz / 4.0, time, 2.6) + 0.6 * struck_bell(hz * 1.5, time, 1.6)
    swell = np.minimum(1.0, time / 0.03) * np.exp(-np.maximum(time - 0.6, 0.0) / 1.3)
    chord = sum(level * np.sin(2.0 * np.pi * hz * ratio * harmonic * (1.0 + off) * time) / harmonic for ratio, level in SEALED_CHORD for harmonic in (1, 2, 3, 4) for off in (-0.005, 0.0, 0.005)) / 6.0 * swell
    boom = sub_drop(seconds, 190.0, 45.0, 0.7) + delayed(len(time), sub_drop(seconds, 150.0, 45.0, 0.45), int(0.17 * RATE))
    lock = burst(len(time), 250.0, 3500.0, 0.11, generator) + burst(len(time), 3000.0, 9000.0, 0.035, generator)
    metal = placed(recording("rpg_metal_02", 0.0, 0.5), len(time), 0)
    shimmer = burst(len(time), 4500.0, 13000.0, 1.1, generator)
    dry = 0.5 * bells + 1.8 * chord + 1.7 * boom + 1.6 * lock + 0.8 * metal + 0.5 * shimmer

    return normalized(fade_edges(outdoor_reverb(saturated(dry, 2.8), 2.8, 7000.0, 0.4, generator), 0.002, 0.8), HIT_PEAK)


def explosion_boom(variant: int) -> np.ndarray:
    """The blast (~8 s): a sharp crack and a punch over a sub-bass drop, a recorded explosion as the body, the
    pressure wave of air, a long rumble and roar, then recorded rock and debris raining down and crackling, all in a
    wide outdoor reverb. The game plays it louder the stronger the spell; a full charge plays explosion_boom_max."""
    generator = np.random.default_rng(SEED_BY_SPELL["explosion_boom"] + variant)
    seconds = 5.0
    length = int(seconds * RATE)
    sub = sub_drop(seconds, generator.uniform(52.0, 60.0), 26.0, 0.9)
    punch = sub_drop(seconds, 150.0, 45.0, 0.07)
    crack = snap(length, 900.0, 7000.0, generator)
    pressure = air_push(length, 300.0, 4500.0, 0.06, 0.45, generator)
    rumble = burst(length, 25.0, 260.0, 1.4, generator, int(0.02 * RATE))
    roar = burst(length, 150.0, 1500.0, 0.6, generator, int(0.01 * RATE))
    body = placed(filtered(recording(BOOM_BODY_BY_VARIANT[variant], 0.0, generator.uniform(0.85, 1.0)), 30.0, 6000.0), length, 0)
    rain = scattered(length, 40, 0.4, 4.4, stone_clack, generator)
    rocks = scattered(length, 6, 0.5, 3.0, falling_rock, generator)
    sizzle = crackle(length, 120.0, 1.3, generator, int(0.15 * RATE))
    blast = saturated(1.0 * sub + 0.8 * punch + 0.7 * crack + 0.9 * body + 0.5 * pressure + 0.7 * rumble + 0.4 * roar, 2.4)
    layered = blast + 0.25 * rain + 0.3 * rocks + 0.15 * sizzle

    return normalized(fade_edges(outdoor_reverb(layered, 3.2, 3500.0, 0.5, generator), 0.001, 0.6), HIT_PEAK)


def explosion_strike(variant: int) -> np.ndarray:
    """Lava bolt falling from the sky on release (~4 s): a hiss and a whistle diving in pitch for STRIKE_FALL
    seconds, then a recorded thunder crack rolling away over a synthesised crack, electric buzz and sub thump, and
    molten sizzling fading out in the reverb."""
    generator = np.random.default_rng(SEED_BY_SPELL["explosion_strike"] + variant)
    seconds = 1.8
    length = int(seconds * RATE)
    fall = int(STRIKE_FALL * RATE)
    after = seconds - STRIKE_FALL
    progress = np.clip(timeline(seconds) / STRIKE_FALL, 0.0, 1.0)
    dive = np.where(progress < 1.0, progress ** 2.0, 0.0)
    hiss = shaped_noise(length, band(2500.0, 9000.0, 2.0), generator) * dive
    whistle = sweep(generator.uniform(2200.0, 2600.0), 260.0, seconds) * dive
    crack = snap(length, 1500.0, 10000.0, generator, fall)
    zap_hz = generator.uniform(90.0, 120.0)
    zap = delayed(length, np.sign(sweep(zap_hz, zap_hz * 0.6, after)) * decay(after, 0.09), fall)
    thump = delayed(length, sub_drop(after, generator.uniform(48.0, 56.0), 28.0, 0.5), fall)
    punch = delayed(length, sub_drop(after, 180.0, 55.0, 0.05), fall)
    sizzle = crackle(length, 80.0, 0.6, generator, fall)
    thunder = placed(filtered(recording("thunder_crack", 0.32, STRIKE_THUNDER_PACE[variant]), 40.0, 9000.0), length, fall)
    hit = saturated(0.8 * crack + 0.25 * zap + 1.0 * thump + 0.5 * punch + 1.1 * thunder, 2.2)
    layered = 0.45 * hiss + 0.3 * whistle + hit + 0.25 * sizzle

    return normalized(fade_edges(outdoor_reverb(layered, 2.2, 5000.0, 0.4, generator), 0.01, 0.4), HIT_PEAK)


# The full charge goes silent STRIKE_SILENCE seconds after release (ExplosionHearing.HUSH_START_SECONDS) until the
# blast: its bolt only hisses and dives until then, with no crack or thunder of its own (the blast brings them).
STRIKE_SILENCE = 0.2


def explosion_strike_full() -> np.ndarray:
    """Lava bolt of the full charge (STRIKE_SILENCE s): a hiss and a whistle diving in pitch and swelling, cut dry
    (5 ms) at the instant the world goes silent before the blast."""
    generator = np.random.default_rng(SEED_BY_SPELL["explosion_strike"])
    seconds = STRIKE_SILENCE
    length = int(seconds * RATE)
    dive = (timeline(seconds) / seconds) ** 1.5
    hiss = shaped_noise(length, band(2500.0, 9000.0, 2.0), generator) * dive
    whistle = sweep(2400.0, 700.0, seconds) * dive
    rush = shaped_noise(length, band(150.0, 1200.0, 2.0), generator) * dive ** 2.0

    return normalized(fade_edges(0.6 * hiss + 0.35 * whistle + 0.5 * rush, 0.01, 0.005), CAST_PEAK)


# Seconds of the full-charge blast; its roar stays loud for ~BOOM_MAX_ROAR seconds before it dies down.
BOOM_MAX_SECONDS = 13.5
BOOM_MAX_ROAR = 10.5
# The blast coming back from the mountains: seconds after it, loudness and the highest pitch left in each echo.
BOOM_MAX_ECHOES = ((1.9, 0.34, 420.0), (3.4, 0.22, 300.0), (5.6, 0.14, 220.0))
# Level of the settling grit that brings the highs back over the roar.
BOOM_MAX_GRIT = 0.06


def explosion_boom_max() -> np.ndarray:
    """The full-charge blast, a fireball as wide as a hill 200 m away (~13.5 s, the loudest sound in the game): a deep
    sub-bass drop and punch under three recorded explosions slowed down for size and echoed by the mountains, a sharp
    crack on top of them and a wall of fire tearing through the middle (they carry the blast: the sub alone sounds
    like a far-off thump), then the ears go dull, a recorded thunder roll and an earthquake rumble slowed down into a roar that stays loud
    for BOOM_MAX_ROAR seconds, recorded rock and stone raining down, a wide outdoor reverb, and the whole mix pushed
    into a soft limiter so it stays dense right up to -1 dBFS."""
    generator = np.random.default_rng(SEED_BY_SPELL["explosion_boom_max"])
    seconds = BOOM_MAX_SECONDS
    length = int(seconds * RATE)
    time = timeline(seconds)
    roar_envelope = np.minimum(1.0, time / 0.25) * (1.0 - 0.15 * np.clip(time / BOOM_MAX_ROAR, 0.0, 1.0)) * np.exp(-np.maximum(time - BOOM_MAX_ROAR, 0.0) / 0.6)
    sub = sub_drop(seconds, 42.0, 18.0, 2.8)
    punch = sub_drop(seconds, 95.0, 30.0, 0.24)
    crack = saturated(burst(length, 700.0, 4500.0, 0.06, generator) + 0.35 * burst(length, 2000.0, 9000.0, 0.12, generator), 1.6)
    bolt = placed(filtered(recording("thunder_crack", 0.0, 0.8), 250.0, 9000.0), length, 0) * decay(seconds, 0.9)
    cannon = placed(filtered(recording("cannon_blast", 0.0, 0.58), 60.0, 6000.0), length, 0)
    distant = placed(filtered(recording("distant_explosion", 0.0, 0.62), 40.0, 6000.0), length, int(0.012 * RATE))
    synthetic = placed(filtered(recording("synthetic_explosion", 0.0, 0.45), 60.0, 5000.0), length, int(0.02 * RATE))
    tearing = slow_swell(length, (47, 83, 131), 0.5, generator) * np.minimum(1.0, time / 0.02)
    fire = (shaped_noise(length, band(180.0, 900.0, 2.0), generator) * decay(seconds, 1.5) + 0.6 * shaped_noise(length, band(800.0, 2600.0, 2.5), generator) * decay(seconds, 0.45)) * tearing
    roll = placed(filtered(recording("thunder_roll", 0.0, 0.75), 25.0, 1200.0), length, int(0.12 * RATE)) * decay(seconds, 5.0)
    quake = placed(filtered(recording("earthquake_rumble", 0.0, 0.6), 18.0, 200.0), length, int(0.25 * RATE))
    roar = shaped_noise(length, band(22.0, 110.0, 3.0), generator) * slow_swell(length, (3, 5, 8), 0.35, generator)
    rocks = scattered(length, 22, 1.4, 7.0, falling_rock, generator)
    rain = scattered(length, 70, 1.2, 7.5, stone_clack, generator)
    blast = saturated(0.6 * sub + 1.2 * punch + 0.9 * cannon + 1.0 * distant + 0.6 * synthetic, 2.6) + 0.9 * crack + 0.8 * bolt + 1.5 * fire
    blast = blast + sum(gain * placed(filtered(blast, 25.0, high), length, int(delay * RATE)) for delay, gain, high in BOOM_MAX_ECHOES)
    rumbling = (1.2 * quake + 2.4 * roar) * roar_envelope
    # Dust and grit settling, hissing back in as the stunned ears reopen (the game muffles the rest of the world the
    # same way): almost nothing above 6 kHz at first, brighter second by second.
    reopening = np.clip((time - 0.8) / (BOOM_MAX_ROAR - 0.8), 0.0, 1.0) ** 1.2 * np.exp(-np.maximum(time - BOOM_MAX_ROAR, 0.0) / 0.8)
    grit = shaped_noise(length, band(3000.0, 12000.0, 2.0), generator) * reopening
    layered = fade_edges(blast + 0.7 * roll + rumbling + 0.25 * filtered(rocks, 40.0, 5000.0) + 0.1 * rain + BOOM_MAX_GRIT * grit, 0.001, 1.2)
    spacious = fade_edges(outdoor_reverb(layered, 1.4, 1800.0, 0.55, generator), 0.001, 0.8)

    return normalized(saturated(spacious, 1.8), HIT_PEAK)


# Ringing ears after the full-charge blast: a pure tone near 5.9 kHz with a slow vibrato and a faint beating partner,
# swelling in TINNITUS_RISE seconds and fading away by TINNITUS_FADE.
TINNITUS_HZ = 5900.0
TINNITUS_RISE = 0.35
TINNITUS_FADE = 3.0


def explosion_tinnitus() -> np.ndarray:
    """Ringing in the ears (~3.5 s), played flat (not positional) 0.3 s after the full-charge blast, outside the
    muffling: a near-pure sine at TINNITUS_HZ wavering a few hertz, peaking fast and dying out by TINNITUS_FADE."""
    seconds = 3.5
    time = timeline(seconds)
    vibrato = 6.0 * np.sin(2.0 * np.pi * 4.5 * time)
    tone = np.sin(2.0 * np.pi * np.cumsum(TINNITUS_HZ + vibrato) / RATE)
    partner = np.sin(2.0 * np.pi * (TINNITUS_HZ - 11.0) * time)
    fading = np.clip((TINNITUS_FADE - time) / (TINNITUS_FADE - TINNITUS_RISE), 0.0, 1.0) ** 2.0
    envelope = np.minimum(1.0, time / TINNITUS_RISE) ** 2.0 * fading

    return normalized(fade_edges((tone + 0.25 * partner) * envelope, 0.02, 0.05), 0.5)


def fire_loop() -> np.ndarray:
    """Grass and timber burning (seamless 6 s loop): a recorded fireplace as the body, under a soft roar with slow
    swells and dry pops and crackles."""
    generator = np.random.default_rng(SEED_BY_SPELL["fire_loop"])
    length = int(6.0 * RATE)
    fireplace = looped(filtered(recording("fireplace"), 300.0, 12000.0), length, int(1.0 * RATE))
    roar = shaped_noise(length, band(120.0, 900.0, 2.0), generator) * slow_swell(length, (2, 3, 5), 0.5, generator)
    crackles = np.zeros(length)

    for index in range(140):
        pop = burst(int(0.05 * RATE), 1500.0, 7000.0, generator.uniform(0.002, 0.008), generator)
        add_wrapped(crackles, pop * generator.uniform(0.2, 1.0), int(generator.uniform(0, length)))

    return normalized(0.9 * fireplace + 0.35 * roar + 0.5 * crackles, 0.7)


def heartbeat(length: int, first_gap: float, last_gap: float, settle: float) -> np.ndarray:
    """Low double thumps (lub-dub) whose gap shrinks from first_gap to last_gap seconds over settle seconds, then stays."""
    lub = sub_drop(0.3, 62.0, 38.0, 0.07)
    dub = 0.65 * sub_drop(0.3, 54.0, 36.0, 0.06)
    beats = np.zeros(length)
    moment = 0.25

    while moment < length / RATE - 0.6:
        beats += placed(lub, length, int(moment * RATE)) + placed(dub, length, int((moment + 0.17) * RATE))
        moment += np.interp(moment, [0.0, settle], [first_gap, last_gap])

    return beats


def cleave_charge() -> np.ndarray:
    """Blade of air gathering for the line cut (stopped by the game at release): in 2 s a thin metallic whine rises two
    octaves over a low hum and a wind that tightens and flutters faster, louder all the way; then it holds, thinner, for
    6 s more while the player finishes drawing. Under it a heartbeat that quickens: the music is gone by then."""
    generator = np.random.default_rng(SEED_BY_SPELL["cleave_charge"])
    rise = 2.0
    time = timeline(rise + 6.0)
    progress = np.minimum(time / rise, 1.0)
    whine = np.sin(2.0 * np.pi * np.cumsum(440.0 * 4.0 ** progress) / RATE)
    whine += 0.4 * np.sin(2.0 * np.pi * np.cumsum(660.0 * 4.0 ** progress) / RATE)
    hum = np.sin(2.0 * np.pi * np.cumsum(70.0 * 2.0 ** progress) / RATE)
    wind = shaped_noise(len(time), band(600.0, 4000.0, 2.0), generator)
    flutter = 0.7 + 0.3 * np.sin(2.0 * np.pi * np.cumsum(6.0 + 18.0 * progress) / RATE)
    swell = (0.1 + 0.9 * progress ** 1.5) * np.interp(time, [rise, rise + 1.5], [1.0, 0.6])
    gathered = saturated((0.4 * whine * progress + 0.5 * wind * flutter + 0.45 * hum) * swell, 1.5)
    beats = heartbeat(len(time), 0.85, 0.5, rise)

    return normalized(fade_edges(0.7 * gathered + 0.9 * beats, 0.1, 0.3), CHARGE_PEAK)


def cleave_slash(variant: int) -> np.ndarray:
    """The cut (~4.5 s): a hard crack and a sub thump as the blade leaves, a recorded swish, a ringing metallic shing
    over a tearing whoosh of air, earth splitting and a low thud as the cut side drops, rubble, all in an outdoor reverb. The game
    plays it louder the stronger the spell."""
    generator = np.random.default_rng(SEED_BY_SPELL["cleave_slash"] + variant)
    seconds = 2.6
    length = int(seconds * RATE)
    ring_hz = generator.uniform(2300.0, 2700.0)
    ring = (sweep(ring_hz, ring_hz * 0.92, seconds) + 0.5 * sweep(ring_hz * 1.51, ring_hz * 1.4, seconds)) * decay(seconds, 0.35)
    crack = snap(length, 1200.0, 6000.0, generator)
    sub = sub_drop(seconds, generator.uniform(55.0, 62.0), 32.0, 0.35)
    whoosh = air_push(length, 800.0, 7000.0, 0.02, 0.14, generator)
    swish = placed(recording(SWISH_BY_VARIANT[variant], 0.0, generator.uniform(0.8, 0.95)), length, 0)
    split = burst(length, 120.0, 1800.0, 0.3, generator, int(0.18 * RATE))
    drop = delayed(length, sub_drop(seconds, 70.0, 35.0, 0.4), int(0.25 * RATE))
    rubble = scattered(length, 16, 0.4, 2.2, stone_clack, generator)
    hit = saturated(0.8 * crack + 0.9 * sub + 0.9 * swish + 0.45 * whoosh + 0.6 * split + 0.8 * drop, 2.0)
    layered = hit + 0.45 * ring + 0.3 * rubble

    return normalized(fade_edges(outdoor_reverb(layered, 2.0, 5000.0, 0.35, generator), 0.001, 0.4), HIT_PEAK)


SEED_BY_SPELL["fireball_charge"] = 860
SEED_BY_SPELL["fireball_throw"] = 870
SEED_BY_SPELL["fireball_boom"] = 880
THROW_VARIANTS = 3
FIREBALL_BOOM_VARIANTS = 3
# The recorded whoosh comes in from its rise, just before the swell.
WHOOSH_ENTRY = 0.15


def fireball_charge() -> np.ndarray:
    """Fireball held in the hands (seamless 3 s loop, the game raises its volume with the charge): a low burning
    roar with a slow breath over a sub hum, a soft hum, a recorded crackling fire and dry pops, in whole cycles of the loop."""
    generator = np.random.default_rng(SEED_BY_SPELL["fireball_charge"])
    seconds = 3.0
    length = int(seconds * RATE)
    phase = np.arange(length) / length * 2.0 * np.pi
    roar = shaped_noise(length, band(70.0, 700.0, 2.0), generator) * slow_swell(length, (3, 5, 7), 0.45, generator)
    hum = np.sin(phase * 330.0) + 0.5 * np.sin(phase * 495.0) + 0.3 * np.sin(phase * 165.0)
    sub = np.sin(phase * 150.0) * slow_swell(length, (2, 3), 0.4, generator)
    flutter = slow_swell(length, (24, 31), 0.5, generator)
    crackles = np.zeros(length)
    # The 2.9 s recording played a little slower covers the 3 s loop plus its crossfade.
    fire = looped(filtered(recording("fire_crackle", 0.0, 0.86), 500.0, 12000.0), length, int(0.25 * RATE))

    for index in range(110):
        pop = burst(int(0.04 * RATE), 1200.0, 6000.0, generator.uniform(0.002, 0.006), generator)
        add_wrapped(crackles, pop * generator.uniform(0.2, 1.0), int(generator.uniform(0, length)))

    burning = saturated(0.7 * roar * flutter + 0.18 * hum + 0.4 * sub, 1.6) + 0.45 * crackles + 0.8 * fire

    return normalized(outdoor_reverb(burning, 0.8, 4000.0, 0.25, generator, loop=True), CHARGE_PEAK)


# Pace of the recorded rush of burning fuel in each throw variant (faster = shorter and brighter).
THROW_RUSH_PACE = {1: 1.15, 2: 1.0, 3: 1.3}
# The rush keeps its full body this long, then dies out: the roar from there on flies with the ball.
THROW_RUSH_HOLD = 0.2
THROW_RUSH_FADE = 0.3


def held_then_fading(length: int, hold: float, time_constant: float) -> np.ndarray:
    """Gain 1 for hold seconds, then an exponential fade."""
    time = np.arange(length) / RATE

    return np.exp(-np.maximum(time - hold, 0.0) / time_constant)


def fireball_throw(variant: int) -> np.ndarray:
    """The ball leaving the hands (~2.1 s), the ignition only (the ball takes its roar along, fireball_flight): a hard
    crack and a sub kick, a recorded burst of flame and a deep fwoomp, a recorded rush of burning fuel and the
    fireball whoosh, into the reverb. The crack, the kick and part of the fwoomp go on after the saturation, so the
    attack stays sharp and the low end stays heavy instead of being squashed with the body."""
    generator = np.random.default_rng(SEED_BY_SPELL["fireball_throw"] + variant)
    seconds = 1.2
    length = int(seconds * RATE)
    flash = placed(filtered(recording("fire_burst_flash", 0.0, generator.uniform(0.8, 0.95)), 60.0, 12000.0), length, 0)
    rush = placed(filtered(recording("fire_whoosh_deep", 0.1, THROW_RUSH_PACE[variant]), 80.0, 9000.0), length, 0)
    whoosh = placed(filtered(recording("fireball_whoosh", WHOOSH_ENTRY, generator.uniform(0.92, 1.08)), 70.0, 10000.0), length, 0)
    fwoomp = sub_drop(seconds, generator.uniform(90.0, 105.0), 40.0, 0.18)
    kick = sub_drop(seconds, generator.uniform(170.0, 190.0), 60.0, 0.045)
    crack = snap(length, 900.0, 6000.0, generator)
    body = saturated(1.0 * flash + 1.0 * rush * held_then_fading(length, THROW_RUSH_HOLD, THROW_RUSH_FADE) + 0.9 * whoosh + 0.6 * fwoomp, 2.4)
    thrown = body + 0.3 * crack + 0.35 * kick + 0.35 * fwoomp

    return normalized(fade_edges(outdoor_reverb(thrown, 0.9, 4500.0, 0.25, generator), 0.001, 0.3), THROW_PEAK)


SEED_BY_SPELL["fireball_flight"] = 875
# Whole loop: the recorded rush holds its full body for ~2.8 s from FLIGHT_RUSH_ENTRY, enough for the loop and its crossfade.
FLIGHT_SECONDS = 2.4
FLIGHT_CROSSFADE = 0.4
FLIGHT_RUSH_ENTRY = 0.3


def fireball_flight() -> np.ndarray:
    """The ball roaring in flight (seamless 2.4 s loop, the game plays it on the ball, in 3D): a recorded
    flamethrower jet and a recorded rush of burning fuel churning in fast gusts, over a low rumble of burning air
    (the jet's own lows are street noise, filtered out), with dry pops, in whole cycles of the loop."""
    generator = np.random.default_rng(SEED_BY_SPELL["fireball_flight"])
    length = int(FLIGHT_SECONDS * RATE)
    fade = int(FLIGHT_CROSSFADE * RATE)
    jet = looped(filtered(recording("flamethrower_roar"), 120.0, 11000.0), length, fade)
    rush = looped(filtered(recording("fire_whoosh_deep", FLIGHT_RUSH_ENTRY), 90.0, 8000.0), length, fade)
    rumble = shaped_noise(length, band(40.0, 220.0, 2.0), generator) * slow_swell(length, (3, 5), 0.4, generator)
    churn = slow_swell(length, (23, 29, 37), 0.35, generator)
    crackles = np.zeros(length)

    for index in range(70):
        pop = flame_pop(int(0.04 * RATE), generator)
        add_wrapped(crackles, pop * generator.uniform(0.2, 1.0), int(generator.uniform(0, length)))

    burning = saturated((0.8 * jet + 0.6 * rush) * churn + 0.7 * rumble, 1.5) + 0.25 * crackles

    return normalized(burning, CHARGE_PEAK)


def flame_pop(length: int, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """A dry pop of burning gas: a tiny bright tick."""
    return burst(length, 1500.0, 7000.0, 0.004, generator, delay)


# The fwoosh of the burst: the recorded rush of burning fuel, played fast, dies out after its first push.
BOOM_FWOOSH_HOLD = 0.1
BOOM_FWOOSH_FADE = 0.35
# The recorded explosion only lends its first thump: its long low tail would muddy the burst.
BOOM_THUMP_HOLD = 0.12
BOOM_THUMP_FADE = 0.3
# Recorded explosion under each burst variant: only real blasts, the synthesised one is too thin down low.
FIREBALL_THUMP_BY_VARIANT = {1: "cannon_blast", 2: "distant_explosion", 3: "cannon_blast"}
# Nor the hiss of the flamethrower cooling down after its blast: the burst is short and dry, the reverb carries it.
BOOM_BLAST_HOLD = 0.25
BOOM_BLAST_FADE = 0.3


def fireball_boom(variant: int) -> np.ndarray:
    """The fireball bursting (~4 s): a recorded flamethrower blast and burst of flame over the low thump of a recorded
    explosion (only its lows, so it does not sound like the explosion spell), a fast recorded fwoosh, a sharp crack, a
    punch and a sub drop, crackles and bits falling, in an outdoor reverb. As in the throw, the crack, the punch and
    part of the sub go on after the saturation, so the hit keeps its attack and weight."""
    generator = np.random.default_rng(SEED_BY_SPELL["fireball_boom"] + variant)
    seconds = 2.2
    length = int(seconds * RATE)
    blast = placed(filtered(recording("flamethrower_blast", 0.05, generator.uniform(0.8, 0.92)), 60.0, 10000.0), length, 0)
    flash = placed(filtered(recording("fire_burst_flash", 0.0, generator.uniform(0.95, 1.05)), 60.0, 12000.0), length, 0)
    thump = placed(filtered(recording(FIREBALL_THUMP_BY_VARIANT[variant], 0.0, generator.uniform(0.85, 1.0)), 30.0, 1200.0), length, 0)
    thump *= held_then_fading(length, BOOM_THUMP_HOLD, BOOM_THUMP_FADE)
    blast *= held_then_fading(length, BOOM_BLAST_HOLD, BOOM_BLAST_FADE)
    fwoosh = placed(filtered(recording("fire_whoosh_deep", 0.15, generator.uniform(1.3, 1.5)), 100.0, 8000.0), length, int(0.01 * RATE))
    crack = snap(length, 700.0, 8000.0, generator)
    sub = sub_drop(seconds, generator.uniform(62.0, 72.0), 32.0, 0.35)
    punch = sub_drop(seconds, generator.uniform(150.0, 170.0), 50.0, 0.06)
    roar = burst(length, 120.0, 2200.0, 0.4, generator, int(0.008 * RATE))
    crackles = scattered(length, 28, 0.05, 1.6, flame_pop, generator)
    rain = scattered(length, 8, 0.3, 1.6, stone_clack, generator)
    flame = 0.9 * blast + 0.5 * flash + 0.6 * fwoosh * held_then_fading(length, BOOM_FWOOSH_HOLD, BOOM_FWOOSH_FADE)
    hit = saturated(flame + 0.8 * thump + 0.7 * sub + 0.4 * roar, 2.6)
    layered = hit + 0.6 * crack + 0.35 * punch + 0.35 * sub + 0.45 * crackles + 0.2 * rain

    return normalized(fade_edges(outdoor_reverb(layered, 1.8, 4500.0, 0.4, generator), 0.001, 0.4), HIT_PEAK)


def church_bell() -> np.ndarray:
    """Bronze bell strike in G: hum, prime, minor tierce, quint and nominal partials with their own decays, slightly
    detuned pairs for the slow beating of a real bell, and a clang at the strike."""
    seconds = 9.0
    time = timeline(seconds)
    prime = 196.0
    partials = ((0.5, 1.0, 4.5), (1.0, 0.8, 3.2), (1.183, 0.6, 2.4), (1.506, 0.35, 1.8), (2.0, 0.5, 1.5), (2.51, 0.25, 0.9), (3.01, 0.2, 0.7), (4.16, 0.12, 0.4))
    tone = sum(amplitude * (np.sin(2.0 * np.pi * prime * ratio * time) + 0.6 * np.sin(2.0 * np.pi * prime * ratio * 1.0015 * time + 1.3)) * np.exp(-time / time_constant) for ratio, amplitude, time_constant in partials)
    clang = shaped_noise(len(time), band(1200.0, 5000.0, 2.0), np.random.default_rng(7)) * np.exp(-time / 0.03)

    return normalized(fade_edges(tone + 0.4 * clang, 0.002, 1.0))


def interface_tone(notes: tuple, note_seconds: float, brightness: float) -> np.ndarray:
    """Soft wooden-chime notes in sequence (menu open/close)."""
    pieces = []

    for note_hz in notes:
        time = timeline(note_seconds * 2.5)
        tone = np.sin(2.0 * np.pi * note_hz * time) + brightness * np.sin(2.0 * np.pi * note_hz * 3.0 * time)
        pieces.append((fade_edges(tone * np.exp(-time / (note_seconds * 0.6)), 0.003, 0.04), int(len(pieces) * note_seconds * RATE)))

    total = np.zeros(max(len(piece) + offset for piece, offset in pieces))

    for piece, offset in pieces:
        total[offset:offset + len(piece)] += piece

    return normalized(fade_edges(total, 0.003, 0.05), 0.5)


def interface_click() -> np.ndarray:
    seconds = 0.06
    time = timeline(seconds)
    tick = np.sin(2.0 * np.pi * 1900.0 * time) * np.exp(-time / 0.008)
    noise = shaped_noise(len(time), band(2500.0, 8000.0), np.random.default_rng(3)) * np.exp(-time / 0.003)

    return normalized(fade_edges(tick + 0.5 * noise, 0.0005, 0.01), 0.45)


# ---------- loops ----------

def fountain_loop() -> np.ndarray:
    """Water falling into a basin: a broad splash hiss that breathes, a low churn and many small droplets."""
    generator = np.random.default_rng(11)
    seconds = 12.0
    length = int(seconds * RATE)
    splash = shaped_noise(length, band(300.0, 1800.0, 3.0), generator) * slow_swell(length, (3, 7, 13), 0.35, generator)
    churn = shaped_noise(length, band(80.0, 400.0, 2.0), generator) * slow_swell(length, (2, 5), 0.4, generator)
    water = 0.45 * splash + 0.45 * churn

    for _ in range(420):
        droplet_seconds = generator.uniform(0.02, 0.06)
        start_hz = generator.uniform(500.0, 1400.0)
        droplet = sweep(start_hz, start_hz * generator.uniform(1.6, 2.6), droplet_seconds) * decay(droplet_seconds, droplet_seconds / 3.0)
        add_wrapped(water, droplet * generator.uniform(0.05, 0.22), int(generator.uniform(0.0, length)))

    return normalized(water, 0.8)


def chirp_call(generator: np.random.Generator) -> np.ndarray:
    """Quick rising chirps in a short phrase (small songbird)."""
    notes = []

    for _ in range(int(generator.integers(3, 7))):
        note_seconds = generator.uniform(0.05, 0.09)
        low = generator.uniform(2800.0, 3800.0)
        notes.append(sweep(low, low * generator.uniform(1.25, 1.6), note_seconds) * np.hanning(round(note_seconds * RATE)))
        notes.append(np.zeros(int(generator.uniform(0.04, 0.09) * RATE)))

    return np.concatenate(notes)


def whistle_call(generator: np.random.Generator) -> np.ndarray:
    """Two-tone falling whistle, 'fee-bee'."""
    high = generator.uniform(3000.0, 3600.0)
    first = sweep(high, high * 0.98, 0.28) * np.hanning(round(0.28 * RATE))
    second = sweep(high * 0.8, high * 0.76, 0.32) * np.hanning(round(0.32 * RATE))

    return np.concatenate([first, np.zeros(int(0.06 * RATE)), second])


def trill_call(generator: np.random.Generator) -> np.ndarray:
    """Fast trill: a steady tone chopped thirty times a second."""
    seconds = generator.uniform(0.5, 0.9)
    time = timeline(seconds)
    tone = sweep(generator.uniform(4200.0, 4800.0), generator.uniform(3800.0, 4300.0), seconds)
    chopping = 0.5 + 0.5 * np.sin(2.0 * np.pi * generator.uniform(26.0, 34.0) * time)

    return tone * chopping ** 2 * np.hanning(len(time))


def town_ambience_loop() -> np.ndarray:
    """Daytime town square: a faint breeze, leaves stirring now and then, and distant birds of three kinds."""
    generator = np.random.default_rng(23)
    seconds = 48.0
    length = int(seconds * RATE)
    gusts = slow_swell(length, (2, 5, 9), 0.5, generator)
    breeze = shaped_noise(length, band(250.0, 900.0, 2.0), generator) * gusts
    leaves = shaped_noise(length, band(2500.0, 6000.0, 2.0), generator) * gusts ** 3
    ambience = 0.1 * breeze + 0.05 * leaves
    calls = (chirp_call, whistle_call, trill_call)

    for index in range(26):
        call = calls[index % len(calls)](generator)
        add_wrapped(ambience, call * generator.uniform(0.06, 0.18), int(generator.uniform(0.0, length)))

    return normalized(ambience, 0.75)


def write_wav(path: Path, sound: np.ndarray) -> None:
    samples = (np.clip(sound, -1.0, 1.0) * 32767.0).astype("<i2")

    with wave.open(str(path), "wb") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(RATE)
        wav_file.writeframes(samples.tobytes())


SURFACES = tuple(CONTACT_BY_SURFACE)
STEP_VARIANTS = 10
JUMP_VARIANTS = 3

SOUNDS = {
    **{f"step_{surface}_{variant}": (lambda surface=surface, variant=variant: footstep(surface, variant)) for surface in SURFACES for variant in range(1, STEP_VARIANTS + 1)},
    **{f"jump_{surface}_{variant}": (lambda surface=surface, variant=variant: jump_takeoff(surface, variant)) for surface in SURFACES for variant in range(1, JUMP_VARIANTS + 1)},
    **{f"land_{surface}_{variant}": (lambda surface=surface, variant=variant: jump_landing(surface, variant)) for surface in SURFACES for variant in range(1, JUMP_VARIANTS + 1)},
    **{f"swing_{attack}_{variant}": (lambda attack=attack, variant=variant: swing(attack, variant)) for attack in SWING_BY_ATTACK for variant in range(1, SWING_VARIANTS + 1)},
    **{f"{kind}_{variant}": (lambda kind=kind, variant=variant: destruction(kind, variant)) for kind in SEED_BY_DESTRUCTION for variant in range(1, DESTRUCTION_VARIANTS + 1)},
    **{f"explosion_boom_{variant}": (lambda variant=variant: explosion_boom(variant)) for variant in range(1, BOOM_VARIANTS + 1)},
    "explosion_boom_max": explosion_boom_max,
    "explosion_charge": explosion_charge,
    **{f"circle_sealed_{step}": (lambda step=step: circle_sealed(step)) for step in range(1, len(SEAL_SEMITONES) + 1)},
    "explosion_strike_full": explosion_strike_full,
    "explosion_tinnitus": explosion_tinnitus,
    **{f"explosion_strike_{variant}": (lambda variant=variant: explosion_strike(variant)) for variant in range(1, STRIKE_VARIANTS + 1)},
    **{f"cleave_slash_{variant}": (lambda variant=variant: cleave_slash(variant)) for variant in range(1, SLASH_VARIANTS + 1)},
    "cleave_charge": cleave_charge,
    "fire_loop": fire_loop,
    "church_bell": church_bell,
    "ui_click": interface_click,
    "ui_open": lambda: interface_tone((660.0, 990.0), 0.07, 0.15),
    "ui_close": lambda: interface_tone((880.0, 587.0), 0.07, 0.15),
    "fountain_loop": fountain_loop,
    "town_ambience_loop": town_ambience_loop,
    **{f"fireball_throw_{variant}": (lambda variant=variant: fireball_throw(variant)) for variant in range(1, THROW_VARIANTS + 1)},
    **{f"fireball_boom_{variant}": (lambda variant=variant: fireball_boom(variant)) for variant in range(1, FIREBALL_BOOM_VARIANTS + 1)},
    "fireball_charge": fireball_charge,
    "fireball_flight": fireball_flight,
}


# Godot AudioStreamRandomizer per sound set: (variants, pitch spread, volume spread in dB)
RANDOMIZERS = {
    **{f"step_{surface}": (STEP_VARIANTS, 1.08, 3.0) for surface in SURFACES},
    **{f"jump_{surface}": (JUMP_VARIANTS, 1.06, 2.0) for surface in SURFACES},
    **{f"land_{surface}": (JUMP_VARIANTS, 1.05, 2.0) for surface in SURFACES},
    **{f"swing_{attack}": (SWING_VARIANTS, 1.1, 2.0) for attack in SWING_BY_ATTACK},
    **{kind: (DESTRUCTION_VARIANTS, 1.08, 2.0) for kind in SEED_BY_DESTRUCTION},
    "explosion_boom": (BOOM_VARIANTS, 1.04, 1.0),
    "cleave_slash": (SLASH_VARIANTS, 1.05, 1.0),
    "explosion_strike": (STRIKE_VARIANTS, 1.05, 1.0),
    "fireball_throw": (THROW_VARIANTS, 1.08, 1.5),
    "fireball_boom": (FIREBALL_BOOM_VARIANTS, 1.06, 1.0),
}


def write_randomizer(path: Path, name: str, variants: int, pitch_spread: float, volume_spread: float) -> None:
    """Godot resource that plays one of the set's wavs at random (never the same twice), with pitch and volume jitter."""
    resources = [f'[ext_resource type="AudioStream" path="res://art/audio/{name}_{variant}.wav" id="{variant}"]' for variant in range(1, variants + 1)]
    streams = [f'stream_{variant - 1}/stream = ExtResource("{variant}")' for variant in range(1, variants + 1)]
    header = [f"[gd_resource type=\"AudioStreamRandomizer\" load_steps={variants + 1} format=3]", ""]
    body = ["", "[resource]", f"random_pitch = {pitch_spread}", f"random_volume_offset_db = {volume_spread}", f"streams_count = {variants}"]

    path.write_text("\n".join(header + resources + body + streams) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(output_dir / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")

    for name, settings in RANDOMIZERS.items():
        write_randomizer(output_dir / f"{name}.tres", name, *settings)


if __name__ == "__main__":
    main()
