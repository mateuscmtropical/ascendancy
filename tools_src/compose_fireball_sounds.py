"""The fireball's sounds: the charge in the hands (loop), the throw (3 variants), the roar of the flight (loop) and the
burst (3 variants), written over art/audio/fireball_*.wav with the AudioStreamRandomizer .tres of the throw and the burst.

Modelled on an anime fireball that is SHRILL, strong and frightening: a searing hiss and a rising scream cutting through
2-8 kHz on top of a heavy furnace body, a huge round sub boom under a sharp cracking shriek at the burst, and a loud
airy wind rush in flight. The body is the CC0 flamethrower, fuel-rush and flame-burst recordings and the bright fire-spell
recordings from art/audio/src (credited in CREDITS.md), pitch-shifted and cut differently per variant, under synthesised
sub-bass and sparks, with the roars of the creature recordings torn and distorted into the shrieks. Nothing of the reference clip is used, only the character
heard in it and its timing.

Usage: python tools_src/compose_fireball_sounds.py [output_dir]   (default art/audio; needs numpy)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    RATE,
    OUTPUT_DIR,
    add_wrapped,
    band,
    burst,
    fade_edges,
    filtered,
    looped,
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

THROW_VARIANTS = 3
THROW_SECONDS = 2.6
BOOM_VARIANTS = 3
SEEDS = {"charge": 860, "throw": 870, "flight": 875, "boom": 880, "whoosh": 890}
# Peak of each sound (dBFS in the name): the throw and the boom are the loudest, the held charge the quietest.
BOOM_PEAK = 0.891  # -1 dBFS
THROW_PEAK = 0.891  # -1 dBFS
FLIGHT_PEAK = 0.5  # -6 dBFS
CHARGE_PEAK = 0.5  # -6 dBFS
CHARGE_SECONDS = 3.0
FLIGHT_SECONDS = 6.0
LOOP_CROSSFADE = 0.4
FLIGHT_CROSSFADE = 0.6


# ---------- tools ----------

def gain(decibels: float) -> float:
    return 10.0 ** (decibels / 20.0)


def bell(sound: np.ndarray, centre_hz: float, decibels: float, octaves: float) -> np.ndarray:
    """Parametric cut or boost: decibels at centre_hz, falling off as a bell over the given width in octaves."""
    frequencies = np.maximum(np.fft.rfftfreq(len(sound), 1.0 / RATE), 1.0)
    shape = np.exp(-(np.log2(frequencies / centre_hz) / (octaves / 2.0)) ** 2)

    return np.fft.irfft(np.fft.rfft(sound) * gain(decibels) ** shape, len(sound))


def soft_clip(sound: np.ndarray, limit: float) -> np.ndarray:
    """Rounds off the peaks above limit (in units of the layer's RMS): the crackle of a recording has a few cracks 12 times
    its body, which would set the peak of the loop and leave the roar 15 dB under it."""
    return limit * np.tanh(sound / limit)


def low_pass(sound: np.ndarray, cutoff_hz: float) -> np.ndarray:
    return filtered(sound, 1.0, cutoff_hz)


def high_pass(sound: np.ndarray, cutoff_hz: float) -> np.ndarray:
    return filtered(sound, cutoff_hz, 1.0e6)


def path_through(length: int, points: list) -> np.ndarray:
    """A value per sample moving through (seconds, value) points, geometrically (a smooth glide in Hz or gain)."""
    seconds, values = zip(*points)

    return np.exp(np.interp(np.arange(length) / RATE, seconds, np.log(values)))


def sliding_filter(sound: np.ndarray, centre_hz: np.ndarray, octaves: float, steps: int = 12) -> np.ndarray:
    """A band-pass whose centre moves over time (centre_hz per sample): fixed band-passes along the path, mixed by
    how close each one is to the centre at that moment. octaves = 0 makes it a low-pass sliding down or up instead."""
    low, high = centre_hz.min(), centre_hz.max() * 1.001
    centres = np.geomspace(low, high, steps)
    position = np.log(centre_hz / low) / np.log(high / low) * (steps - 1)
    result = np.zeros(len(sound))

    for index, centre in enumerate(centres):
        weight = np.maximum(0.0, 1.0 - np.abs(position - index))
        shaped = low_pass(sound, centre) if octaves == 0.0 else filtered(sound, centre / 2.0 ** (octaves / 2.0), centre * 2.0 ** (octaves / 2.0))
        result += weight * shaped

    return result


# Energy per octave (dB) of the body of each sound: bright, nearly flat from 100 Hz to 6 kHz so the hiss and the scream
# carry as much as the furnace. (hertz, decibels) points.
SPECTRUM = {
    "boom": [(40.0, -9.0), (80.0, -6.0), (150.0, -4.0), (500.0, -4.0), (1500.0, -4.5), (3000.0, -5.0), (6000.0, -7.0), (10000.0, -12.0), (14000.0, -20.0)],
    "throw": [(60.0, -7.0), (150.0, -4.5), (500.0, -4.0), (1500.0, -4.0), (3000.0, -4.5), (6000.0, -6.0), (10000.0, -10.0), (14000.0, -18.0)],
    "flight": [(60.0, -9.0), (150.0, -5.0), (400.0, -3.5), (1000.0, -3.0), (2500.0, -3.0), (5000.0, -4.0), (8000.0, -6.5), (12000.0, -12.0), (16000.0, -22.0)],
    "charge": [(50.0, -6.0), (120.0, -3.5), (400.0, -4.0), (1200.0, -4.0), (3000.0, -4.5), (6000.0, -7.0), (10000.0, -13.0), (14000.0, -22.0)],
}
# How hard the throw and the burst are compressed (0 none, 1 flat): the body comes up under the sharp crack.
THROW_LEVELING = 0.45
BOOM_LEVELING = 0.6
MAX_REMODEL_DB = 24.0
CRACKLE_LIMIT = 2.5
# Loops are rounded off above this many times their RMS, so their level is set by the body and not by a few peaks.
LOOP_PEAK_LIMIT = 3.0
# Level of each layer in the mix (decibels, each layer first brought to unit RMS), tuned against the bands.
CHARGE_MIX = {"rumble": 4.0, "body": 3.0, "spell": 2.0, "growl": 3.0, "howl": 0.0, "crackle": -5.0, "sparks": -6.0, "hiss": -16.0}
THROW_MIX = {"ignition": 6.0, "shriek": 8.0, "shriek2": 4.0, "thump": 4.5, "crack": 4.0, "sear": 5.0, "body": 4.0, "spell": 3.0, "whoosh": -9.0}
FLIGHT_MIX = {"body": 3.0, "spell": 1.0, "growl": 0.0, "howl": 1.0, "wind": -5.0, "sub": 1.0, "crackle": -6.0}
BOOM_MIX = {"hiss": 8.0, "sizzle": 3.0, "shriek": 8.0, "echo": 5.0, "howl": 2.0, "thump": 5.0, "sub": 2.0, "crack": 5.0, "blast": 3.0, "roar": 6.0, "fry": -2.0}


def with_spectrum(sound: np.ndarray, points: list) -> np.ndarray:
    """sound with its long-term spectrum (smoothed over a third of an octave) reshaped to the curve of energy per octave
    in points, at unit RMS: keeps the turbulence of the recording and fixes its balance of lows, mids and highs."""
    frequencies = np.fft.rfftfreq(len(sound), 1.0 / RATE)
    spectrum = np.fft.rfft(sound)
    cumulative = np.concatenate(([0.0], np.cumsum(np.abs(spectrum) ** 2)))
    lower = np.searchsorted(frequencies, frequencies / 2.0 ** (1.0 / 6.0))
    upper = np.searchsorted(frequencies, frequencies * 2.0 ** (1.0 / 6.0))
    smoothed = (cumulative[upper] - cumulative[lower]) / np.maximum(upper - lower, 1)
    present = 10.0 * np.log10(smoothed * np.maximum(frequencies, 1.0) + 1e-12)
    wanted = np.interp(np.log2(np.maximum(frequencies, 1.0)), np.log2([hz for hz, _ in points]), [level for _, level in points])
    correction = wanted - present
    correction = np.clip(correction - np.median(correction[(frequencies > 100.0) & (frequencies < 3000.0)]), -MAX_REMODEL_DB, MAX_REMODEL_DB)
    shaped = np.fft.irfft(spectrum * gain(1.0) ** correction, len(sound))

    return shaped / (np.sqrt(np.mean(shaped ** 2)) + 1e-12)


def breathing(length: int, slowest_hz: float, fastest_hz: float, depth_db: float, generator: np.random.Generator) -> np.ndarray:
    """Irregular gain between -depth_db and +depth_db / 2 from filtered noise: a flame breathing. Periodic over length."""
    wander = shaped_noise(length, band(slowest_hz, fastest_hz, 2.0), generator)

    return gain(depth_db * (wander - 0.5) / 2.0)


def dark_wet(send: np.ndarray, seconds: float, ceiling_hz: float, wet_db: float, pre_delay: float, generator: np.random.Generator, loop: bool = False, against: np.ndarray = None) -> np.ndarray:
    """The reverb of an open space, wet only: noise decaying 60 dB over seconds after pre_delay, the highs dying first
    and nothing above ceiling_hz, fed with the send without its sub (below 80 Hz stays dry). Its level is wet_db relative
    to the RMS of against (the send itself unless given, the mix it will be added to). The wet is as long as the send plus the tail, or wrapped around for a loop."""
    tail = int(seconds * RATE)
    delay = int(pre_delay * RATE)
    response = np.zeros(tail)
    # (low, high, share of the decay time): the low rumble lasts, the upper mids go sooner.
    for low, high, share in ((90.0, 260.0, 1.0), (260.0, 600.0, 0.7), (600.0, ceiling_hz, 0.45)):
        noise = shaped_noise(tail - delay, band(low, high, 2.0), generator)
        response[delay:] += noise * np.exp(-timeline((tail - delay) / RATE) / (seconds * share / 6.9))

    size = len(send) if loop else len(send) + tail
    # A one-shot is padded with silence before the filter, so the circular filter does not throw the pre-ringing of its first
    # moment onto its end (which would show up as a burst of reverb right after the sound).
    padded = send if loop else np.concatenate((send, np.zeros(tail)))
    wet = np.fft.irfft(np.fft.rfft(high_pass(padded, 80.0)) * np.fft.rfft(response, size), size)

    reference = send if against is None else against

    return wet / (wet[:len(send)].std() + 1e-9) * reference.std() * gain(wet_db)


def leveled(sound: np.ndarray, power: float, window_seconds: float = 0.03, floor: float = 0.03) -> np.ndarray:
    """A compressor: divides the sound by its own short-term level to the given power (0 = untouched, 1 = flat), with a floor
    so the silence at the end is not blown up. Brings the body of a sound up under a very sharp peak."""
    window = int(window_seconds * RATE)
    level = np.sqrt(np.convolve(sound ** 2, np.ones(window) / window, mode="same"))
    level = np.maximum(level, floor * level.max())

    return sound / level ** power


def grown(sound: np.ndarray, length: int) -> np.ndarray:
    """sound in a longer buffer (silence after it)."""
    return placed(sound, length, 0)


def pops(length: int, count: int, start: float, end: float, fade: float, low: float, high: float, generator: np.random.Generator, loop: bool = False) -> np.ndarray:
    """count dry sparks and crackles of burning gas between start and end seconds, thinning out with the time constant
    fade (and wrapping around the end in a loop): short ticks of band-passed noise, each at its own level."""
    ticks = np.zeros(length)
    at_seconds = np.clip(start + generator.exponential(fade, count), start, end - 0.03) if not loop else generator.uniform(0.0, length / RATE, count)

    for seconds in at_seconds:
        tick = burst(int(0.03 * RATE), low, high, generator.uniform(0.002, 0.006), generator)
        add_wrapped(ticks, tick * generator.uniform(0.2, 1.0), int(seconds * RATE))

    return ticks


def roar_source(entry: float, pace: float, length: int, curve: str) -> np.ndarray:
    """A stretch of the recorded flamethrower, the furnace body of the fire, with the balance of bands of the curve."""
    stretch = recording("flamethrower_roar", entry, pace)[:length]

    return with_spectrum(placed(stretch, length, 0), SPECTRUM[curve])


def pitch_drop(seconds: float, start_hz: float, end_hz: float, drop_seconds: float) -> np.ndarray:
    """Sine falling from start_hz to end_hz, most of the fall in drop_seconds."""
    time = timeline(seconds)
    frequency = end_hz + (start_hz - end_hz) * np.exp(-3.0 * time / drop_seconds)

    return np.sin(2.0 * np.pi * np.cumsum(frequency) / RATE)


def ignition_thump(seconds: float, start_hz: float, end_hz: float, drop_seconds: float, decay_seconds: float, attack: float, generator: np.random.Generator) -> np.ndarray:
    """The gas catching in a chamber: a sine dropping in pitch with a bed of sub noise, a touch of saturation so its
    harmonics reach small speakers, and a soft attack (no click)."""
    length = int(seconds * RATE)
    time = timeline(seconds)
    envelope = np.minimum(1.0, time / attack) * np.exp(-time / (decay_seconds / 4.0))
    noise = low_pass(shaped_noise(length, band(25.0, 150.0, 2.0), generator), 150.0)

    return saturated((pitch_drop(seconds, start_hz, end_hz, drop_seconds) + 0.5 * noise) * envelope, 1.8)


def unit(sound: np.ndarray) -> np.ndarray:
    """sound at unit RMS, so the mix tables are in plain decibels between layers."""
    return sound / (sound.std() + 1e-9)


def bright_recording(name: str, entry: float, pace: float, length: int, curve: list) -> np.ndarray:
    """A bright recorded fire spell from entry seconds, reshaped to the curve, at unit RMS."""
    return with_spectrum(placed(recording(name, entry, pace), length, 0), curve)


def tiled_loop(name: str, entry: float, pace: float, length: int, fade: int, curve: list) -> np.ndarray:
    """A short recording repeated into a seamless loop of length samples (crossfaded at the seam), reshaped to the curve,
    at unit RMS. Each repeat is followed by its own reverse, so the period is twice as long and the repeat is hard to hear."""
    forward = recording(name, entry, pace)
    one = np.concatenate((forward, forward[::-1]))
    repeats = (length + fade) // len(one) + 1

    return with_spectrum(looped(np.tile(one, repeats), length, fade), curve)


# ---------- the sounds ----------

def charge() -> np.ndarray:
    """The ball gathering in the hands (seamless 3 s loop; the game raises its volume and pitch as the charge grows): a
    tense furnace rumble with a sizzling hiss that flutters fast, a thin resonant whine around 3 kHz and dense sparks. Loud
    and harsh enough to be felt at full charge. In whole cycles of the loop, no click at the seam."""
    generator = np.random.default_rng(SEEDS["charge"])
    length = int(CHARGE_SECONDS * RATE)
    fade = int(LOOP_CROSSFADE * RATE)
    rumble = unit(with_spectrum(shaped_noise(length, band(45.0, 180.0, 2.0), generator), [(30.0, -12.0), (60.0, 0.0), (150.0, 0.0), (400.0, -20.0)]) * breathing(length, 0.4, 3.0, 4.0, generator))
    body = unit(with_spectrum(looped(recording("flamethrower_roar", 1.0, 0.9), length, fade), SPECTRUM["charge"]) * breathing(length, 2.0, 7.0, 4.0, generator))
    spell = unit(tiled_loop("rpg_spell_fire_04", 0.0, 0.9, length, fade, SPECTRUM["throw"])) * breathing(length, 1.0, 5.0, 5.0, generator)
    growl = unit(tiled_loop("rpg_creature_roar_03", 0.0, 0.8, length, fade, SHRIEK_CURVE)) * breathing(length, 0.3, 2.0, 5.0, generator)
    howl = unit(saturated(tiled_loop("rpg_creature_roar_02", 0.0, 1.5, length, fade, SHRIEK_CURVE), 2.5)) * breathing(length, 20.0, 110.0, 9.0, generator) * breathing(length, 0.3, 2.5, 8.0, generator)
    crackle = unit(soft_clip(tiled_loop("fire_crackle", 0.0, 0.8, length, fade, [(1500.0, 0.0), (8000.0, 0.0), (12000.0, -10.0)]), CRACKLE_LIMIT))
    hiss = unit(with_spectrum(shaped_noise(length, band(2500.0, 8500.0, 2.0), generator), [(2500.0, 0.0), (8500.0, 0.0), (12000.0, -10.0)])) * breathing(length, 4.0, 14.0, 9.0, generator)
    sparks = unit(pops(length, 36, 0.0, CHARGE_SECONDS, 1.0, 1800.0, 8000.0, generator, loop=True))
    layers = {"rumble": rumble, "body": body, "spell": spell, "growl": growl, "howl": howl, "crackle": crackle, "sparks": sparks, "hiss": hiss}
    burning = sum(gain(CHARGE_MIX[layer_name]) * layer for layer_name, layer in layers.items())
    burning = soft_clip(saturated(unit(burning), 2.2) * 2.0, LOOP_PEAK_LIMIT)
    wet = dark_wet(burning, 0.4, 5000.0, -16.0, 0.015, generator, loop=True)

    return normalized(burning + wet, CHARGE_PEAK)


# Decibels added around 300 Hz to the body of each throw (the third one is the thinnest).
THROW_BODY_BOOST = {1: 0.0, 2: 0.0, 3: 4.0}
THROW_SEAR_DECAY = {1: 0.3, 2: 0.45, 3: 0.65}
THROW_SPELLS = {1: ("rpg_spell_fire_03", 0.0, 0.95), 2: ("rpg_spell_fire_04", 0.0, 1.0), 3: ("rpg_spell_fire_04", 0.15, 0.85)}
# The organic scream: a recorded creature roar played fast (higher, thinner) and pushed into 1.5-6 kHz, then distorted.
SHRIEK_CURVE = [(300.0, -12.0), (1000.0, -3.0), (2500.0, 0.0), (5000.0, -1.0), (9000.0, -6.0), (14000.0, -16.0)]
THROW_SHRIEKS = {1: ("rpg_creature_roar_03", 1.4), 2: ("rpg_creature_roar_02", 1.6), 3: ("rpg_creature_roar_03", 1.2)}
BOOM_SHRIEKS = {1: ("rpg_creature_roar_02", 1.2), 2: ("rpg_creature_roar_03", 1.35), 3: ("rpg_creature_roar_03", 1.1)}


def shriek(name: str, pace: float, length: int) -> np.ndarray:
    """The recorded roar as a torn, distorted scream, at unit RMS."""
    time = timeline(length / RATE)
    generator = np.random.default_rng(int(pace * 1000.0))
    torn = saturated(bright_recording(name, 0.0, pace, length, SHRIEK_CURVE), 3.0) * breathing(length, 25.0, 140.0, 10.0, generator)

    return unit(saturated(torn, 2.0) * np.minimum(1.0, time / 0.004))




def throw(variant: int) -> np.ndarray:
    """The ball leaving the hands (~2.6 s): a violent, shrill surge. A hard crack and a searing hiss at the attack, a
    scream climbing through 2-5 kHz, a bright whoosh sweeping away, the bright fire-spell recording, a furnace body and a
    thump, in a short bright space."""
    generator = np.random.default_rng(SEEDS["throw"] + variant)
    seconds = THROW_SECONDS
    length = int(seconds * RATE)
    time = timeline(seconds)
    entry = {1: 0.5, 2: 1.9, 3: 3.3}[variant]
    thump = unit(placed(ignition_thump(0.5, (110.0, 120.0, 132.0)[variant - 1], 50.0, 0.14, 0.3, 0.004, generator), length, 0))
    crack = unit(snap(length, 1200.0, 9000.0, generator) * np.exp(-time / 0.04) + 1.4 * burst(length, 1500.0, 10000.0, 0.09, generator))
    sear = unit(with_spectrum(shaped_noise(length, band(2500.0, 9000.0, 2.0), generator), [(2500.0, 0.0), (9000.0, 0.0), (13000.0, -10.0)])) * np.minimum(1.0, time / 0.003) * np.exp(-time / THROW_SEAR_DECAY[variant])
    body = unit(roar_source(entry, 1.0, length, "throw")) * np.minimum(1.0, time / 0.01) * np.exp(-np.maximum(time - 0.15, 0.0) / 0.9)
    name, spell_entry, spell_pace = THROW_SPELLS[variant]
    spell = unit(bright_recording(name, spell_entry, spell_pace, length, SPECTRUM["throw"])) * np.exp(-time / 0.8)
    whoosh_path = path_through(length, [(0.0, 8000.0), (0.5, 3500.0), (1.6, 700.0), (seconds, 500.0)])
    whoosh = unit(sliding_filter(generator.standard_normal(length), whoosh_path, 1.5, steps=14)) * np.minimum(1.0, time / 0.04) * np.exp(-time / 0.6)
    shriek_name, shriek_pace = THROW_SHRIEKS[variant]
    ignition = unit(low_pass(shaped_noise(length, band(35.0, 140.0, 2.0), generator), 140.0)) * np.minimum(1.0, time / 0.006) * np.exp(-time / 0.11)
    other_name = "rpg_creature_roar_03" if shriek_name == "rpg_creature_roar_02" else "rpg_creature_roar_02"
    shriek_two = np.roll(shriek(other_name, shriek_pace * 1.15, length), int(0.12 * RATE)) * np.exp(-time / 0.5)
    layers = {"ignition": ignition, "shriek": shriek(shriek_name, shriek_pace, length), "shriek2": shriek_two, "thump": thump * np.exp(-time / 0.12), "crack": crack, "sear": sear, "body": body, "spell": spell, "whoosh": whoosh}
    dry = sum(gain(THROW_MIX[name]) * layer for name, layer in layers.items())
    dry = saturated(bell(dry, 300.0, THROW_BODY_BOOST[variant], 1.6), 4.0)
    wet = dark_wet(dry, 0.7, 6500.0, -9.0, 0.012, generator)
    mixed = np.zeros(len(wet))
    mixed[:length] = fade_edges(dry, 0.0, 0.5)

    return normalized(fade_edges(leveled(mixed + wet, THROW_LEVELING), 0.0005, 0.6), THROW_PEAK)


def flight() -> np.ndarray:
    """The ball roaring in flight (seamless 6 s loop, played on the ball in 3D): a strong wind rush, loud and airy up to 9
    kHz, gusting, with a band of air sweeping up and down like a Doppler pass, a thin whistling around 3-5 kHz, a furnace
    body and a turbulent sub, and a little live crackle."""
    generator = np.random.default_rng(SEEDS["flight"])
    length = int(FLIGHT_SECONDS * RATE)
    fade = int(FLIGHT_CROSSFADE * RATE)
    body = unit(with_spectrum(looped(recording("flamethrower_roar", 0.0, 0.8), length, fade), SPECTRUM["flight"]))
    spell = unit(tiled_loop("rpg_spell_fire_03", 0.0, 0.75, length, fade, SPECTRUM["flight"]))
    growl = unit(tiled_loop("rpg_creature_roar_02", 0.0, 1.1, length, fade, SHRIEK_CURVE))
    howl = unit(saturated(tiled_loop("rpg_creature_roar_03", 0.0, 1.6, length, fade, SHRIEK_CURVE), 2.5)) * breathing(length, 20.0, 110.0, 9.0, generator) * breathing(length, 0.3, 2.5, 8.0, generator)
    wind = unit(with_spectrum(shaped_noise(length, band(200.0, 9000.0, 2.0), generator), SPECTRUM["flight"]))
    sub = unit(with_spectrum(shaped_noise(length, band(50.0, 140.0, 2.0), generator), [(30.0, -12.0), (60.0, 0.0), (140.0, 0.0), (400.0, -20.0)]))
    gusts = breathing(length, 0.3, 3.0, 8.0, generator) * breathing(length, 3.0, 12.0, 4.0, generator)
    crackle = unit(soft_clip(with_spectrum(looped(np.tile(recording("fire_crackle", 0.0, 0.8), 2), length, fade), [(2000.0, 0.0), (7000.0, 0.0), (10000.0, -12.0)]), CRACKLE_LIMIT))
    layers = {"body": body, "spell": spell, "growl": growl, "howl": howl, "wind": wind, "sub": sub, "crackle": crackle}
    rushing = sum(gain(FLIGHT_MIX[layer_name]) * layer for layer_name, layer in layers.items()) * gusts
    dry = soft_clip(saturated(unit(rushing), 3.0) * 2.0, LOOP_PEAK_LIMIT)
    wet = dark_wet(dry, 0.3, 6000.0, -16.0, 0.01, generator, loop=True)

    return normalized(dry + wet, FLIGHT_PEAK)


# Where each burst variant takes its flame from the recorded flamethrower (seconds in) and how it plays it (pace), the end
# of the sub, how long the filter takes to close, the reverb time of the tail (RT60) and its highest frequency.
BOOM_RECIPES = {1: (0.4, 1.0, 32.0, 2.2, 2.2, 3000.0), 2: (2.2, 0.92, 36.0, 2.4, 2.4, 3500.0), 3: (3.4, 1.04, 40.0, 2.6, 2.6, 4000.0)}
# The bright fire-spell recording under each burst: (name, seconds in, pace).
BOOM_SPELLS = {1: ("rpg_spell_fire_03", 0.1, 0.8), 2: ("rpg_spell_fire_04", 0.0, 0.75), 3: ("rpg_spell_fire_03", 0.0, 0.7)}
# The crack of each burst: lowest and highest frequency of its noise and how long it rings (seconds).
BOOM_SIZZLE = {1: "rpg_spell_fire_04", 2: "rpg_spell_fire_03", 3: "rpg_spell_fire_04"}
BOOM_CRACKS = {1: (1000.0, 9000.0, 0.07), 2: (1600.0, 12000.0, 0.045), 3: (700.0, 6500.0, 0.11)}
BOOM_THUMP = {1: "cannon_blast", 2: "distant_explosion", 3: "cannon_blast"}


def boom(variant: int) -> np.ndarray:
    """The fireball bursting (~4.4 s): big, round, frightening. A sharp crack and a shrieking scream tearing through 2-6 kHz
    over a massive round sub that blooms, a bright blast of fire and the flamethrower roar closing slowly, violent
    frying, and a long rumbling tail with the shriek wavering away."""
    entry, pace, sub_end, closing, tail_seconds, tail_ceiling = BOOM_RECIPES[variant]
    generator = np.random.default_rng(SEEDS["boom"] + variant)
    seconds = 3.2
    length = int(seconds * RATE)
    time = timeline(seconds)
    sub = pitch_drop(seconds, 85.0, sub_end, 0.32) + 0.5 * low_pass(shaped_noise(length, band(25.0, 100.0, 2.0), generator), 95.0)
    sub = unit(saturated(sub * np.minimum(1.0, time / 0.008) * np.exp(-np.maximum(time - 0.45, 0.0) / 0.9), 1.8))
    crack_low, crack_high, crack_decay = BOOM_CRACKS[variant]
    crack = unit(snap(length, crack_low, crack_high, generator) * np.exp(-time / crack_decay))
    name, spell_entry, spell_pace = BOOM_SPELLS[variant]
    blast = unit(bright_recording(name, spell_entry, spell_pace, length, SPECTRUM["boom"])) * np.minimum(1.0, time / 0.004) * np.exp(-time / 0.75)
    blast += 0.6 * unit(with_spectrum(placed(recording("flamethrower_blast", 0.05, 0.9), length, 0), SPECTRUM["boom"])) * np.exp(-time / 0.5)
    surge = np.minimum(1.0, time / 0.06) * np.exp(-np.maximum(time - 0.1, 0.0) / 2.2)
    roar = unit(roar_source(entry, pace, length, "boom")) * surge
    roar = unit(saturated(sliding_filter(roar, path_through(length, [(0.0, 12000.0), (0.8, 7000.0), (0.8 + closing, 1400.0), (seconds, 1400.0)]), 0.0), 3.0))
    fry = unit(pops(length, 220, 0.03, 1.4, 0.45, 2200.0, 9500.0, generator)) * np.exp(-time / 0.5) * np.minimum(1.0, time / 0.01)
    shriek_name, shriek_pace = BOOM_SHRIEKS[variant]
    thump = unit(placed(filtered(recording(BOOM_THUMP[variant], 0.0, generator.uniform(0.85, 1.0)), 30.0, 500.0), length, 0)) * np.exp(-time / 0.6)
    echo_name = "rpg_creature_roar_03" if shriek_name == "rpg_creature_roar_02" else "rpg_creature_roar_02"
    echo = np.roll(shriek(echo_name, shriek_pace * 0.8, length), int(0.25 * RATE)) * np.exp(-time / 1.6) * np.minimum(1.0, time / 0.3)
    howl = np.roll(shriek(shriek_name, 0.7, length), int(0.1 * RATE)) * np.exp(-time / 1.8) * np.minimum(1.0, time / 0.2)
    sizzle = unit(saturated(bright_recording(BOOM_SIZZLE[variant], 0.0, 0.8, length, SPECTRUM["throw"]), 2.5)) * np.exp(-time / 1.8) * np.minimum(1.0, time / 0.05)
    hiss = unit(shaped_noise(length, band(3500.0, 10000.0, 2.0), generator)) * np.exp(-time / 1.3) * np.minimum(1.0, time / 0.02)
    layers = {"hiss": hiss, "sizzle": sizzle, "shriek": shriek(shriek_name, shriek_pace, length), "echo": echo, "howl": howl, "thump": thump, "sub": sub, "crack": crack, "blast": blast, "roar": roar, "fry": fry}
    dry = saturated(sum(gain(BOOM_MIX[layer_name]) * layer for layer_name, layer in layers.items()), 3.5)
    send = gain(BOOM_MIX["sub"]) * sub + gain(BOOM_MIX["roar"]) * roar + gain(BOOM_MIX["echo"]) * 0.5 * echo
    wet = dark_wet(send, tail_seconds, tail_ceiling, -3.5, 0.02, generator, against=dry)
    mixed = np.zeros(len(wet))
    mixed[:length] = fade_edges(dry, 0.0, 0.5)

    return normalized(fade_edges(leveled(mixed + wet, BOOM_LEVELING), 0.0005, 0.7), BOOM_PEAK)[:int(4.4 * RATE)]


SOUNDS = {
    **{f"fireball_throw_{variant}": (lambda variant=variant: throw(variant)) for variant in range(1, THROW_VARIANTS + 1)},
    **{f"fireball_boom_{variant}": (lambda variant=variant: boom(variant)) for variant in range(1, BOOM_VARIANTS + 1)},
    "fireball_charge": charge,
    "fireball_flight": flight,
}

# Godot AudioStreamRandomizer per sound set: (variants, pitch spread, volume spread in dB)
RANDOMIZERS = {"fireball_throw": (THROW_VARIANTS, 1.08, 1.5), "fireball_boom": (BOOM_VARIANTS, 1.06, 1.0)}


def main() -> None:
    directory = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    directory.mkdir(parents=True, exist_ok=True)

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(directory / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")

    for name, settings in RANDOMIZERS.items():
        write_randomizer(directory / f"{name}.tres", name, *settings)


if __name__ == "__main__":
    main()
