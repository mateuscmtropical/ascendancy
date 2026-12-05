"""The fireball's sounds: the charge in the hands (loop), the throw (3 variants), the roar of the flight (loop) and the
burst (3 variants), written over art/audio/fireball_*.wav with the AudioStreamRandomizer .tres of the throw and the burst.

Modelled on an anime fireball: almost all organic noise and air pressure, a furnace/flamethrower body in the low mids
(120-650 Hz), little 2-5 kHz hiss, one surge when the ball leaves the hands (the throw) and a bigger one when it bursts,
with a long dark tail of open space. The body is the CC0 flamethrower, fuel-rush and flame-burst recordings from
art/audio/src (credited in CREDITS.md), pitch-shifted and cut differently per variant, under synthesised sub-bass,
sparks and a dark reverb. Nothing of the reference clip is used, only its balance of bands and its timing.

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
    slow_swell,
    snap,
    timeline,
    write_randomizer,
    write_wav,
)

THROW_VARIANTS = 3
THROW_SECONDS = 1.9
BOOM_VARIANTS = 3
SEEDS = {"charge": 860, "throw": 870, "flight": 875, "boom": 880, "whoosh": 890}
# Peak of each sound (dBFS in the name): the boom is the loudest, the held charge the quietest.
BOOM_PEAK = 0.891  # -1 dBFS
THROW_PEAK = 0.794  # -2 dBFS
FLIGHT_PEAK = 0.501  # -6 dBFS
CHARGE_PEAK = 0.355  # -9 dBFS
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


# Energy per octave (dB) of the body of each sound, the balance of the reference's bands: roughly flat from 120 Hz to 2 kHz
# (pink noise), the sub a little under it and the hiss above 2 kHz falling away. (hertz, decibels) points.
SPECTRUM = {
    "boom": [(40.0, -9.0), (80.0, -6.5), (150.0, -4.5), (300.0, -4.0), (1000.0, -5.5), (2000.0, -7.0), (3500.0, -10.0), (7000.0, -14.5), (12000.0, -22.0)],
    "throw": [(40.0, -6.0), (90.0, -4.0), (200.0, -5.0), (500.0, -8.0), (1000.0, -10.0), (2500.0, -12.5), (6000.0, -16.0), (12000.0, -24.0)],
    "flight": [(50.0, -8.0), (100.0, -4.5), (250.0, -2.0), (500.0, -3.5), (1000.0, -7.0), (2000.0, -8.5), (3500.0, -11.5), (6000.0, -15.0), (12000.0, -24.0)],
    "charge": [(45.0, -4.0), (100.0, -2.0), (180.0, -3.5), (400.0, -6.0), (1000.0, -10.0), (2000.0, -16.0), (5000.0, -24.0), (12000.0, -35.0)],
}
MAX_REMODEL_DB = 24.0
CRACKLE_LIMIT = 2.5
# Loops are rounded off above this many times their RMS, so their level is set by the body and not by a few peaks.
LOOP_PEAK_LIMIT = 3.2
# Level of each layer in the mix (dB, or linear gain where it multiplies a layer straight), tuned against the bands.
CHARGE_MIX = {"rumble": 3.0, "fire": -17.0, "hiss": -18.0}
THROW_MIX = {"thump": 1.0, "ignition": 3.5, "push": 2.0, "roar": 1.0, "sparks": -9.0}
# Highest frequency the push of each throw variant opens to, and the pace of its roar.
THROW_BRIGHTEST = {1: 3800.0, 2: 4500.0, 3: 5200.0}
# Decibels taken off the congested upper mids (1.2-2.2 kHz) of each throw.
THROW_MIDS_CUT = {1: -1.5, 2: -3.5, 3: -1.5}
THROW_ROAR_PACE = {1: 0.96, 2: 1.0, 3: 1.04}
FLIGHT_MIX = {"sub": 5.0, "crackle": -12.0, "wind": -5.0}
BOOM_MIX = {"flash": 0.8, "sub": 1.3, "roar": 4.2, "fry": -3.0, "punch": -13.0}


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
    wet = np.fft.irfft(np.fft.rfft(high_pass(send, 80.0), size) * np.fft.rfft(response, size), size)

    reference = send if against is None else against

    return wet / (wet[:len(send)].std() + 1e-9) * reference.std() * gain(wet_db)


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


def torch_whoosh(variant: int) -> np.ndarray:
    """The burst of air of a torch opening its valve (~0.95 s), the source of the throw's push: roaring combustion
    noise whose band sweeps 160 -> 900 -> 280 Hz, a sub of moved air on the same envelope and a thin layer of the
    recorded fireball whoosh for the definition of air in motion."""
    generator = np.random.default_rng(SEEDS["whoosh"] + variant)
    length = int(0.95 * RATE)
    time = timeline(0.95)
    envelope = (1.0 - np.exp(-time / 0.0375)) * np.exp(-np.maximum(time - 0.18, 0.0) / 0.22)
    centre = path_through(length, [(0.0, 160.0), (0.2, 900.0), (0.95, 280.0)])
    combustion = sliding_filter(roar_source(0.5 + 1.1 * variant, 1.0, length, "throw"), centre, 1.6)
    weight = with_spectrum(low_pass(shaped_noise(length, band(30.0, 180.0, 2.0), generator), 180.0), [(30.0, 0.0), (180.0, 0.0), (400.0, -20.0)])
    texture = with_spectrum(placed(filtered(recording("fireball_whoosh", 0.15, generator.uniform(0.95, 1.05)), 500.0, 2500.0), length, 0), [(500.0, 0.0), (2500.0, 0.0)])
    body = (combustion + gain(-3.0) * weight + gain(-9.0) * texture) * envelope
    body = bell(low_pass(body, 6000.0), 1800.0, 2.0, 1.5)

    return normalized(body, 0.9)


# ---------- the sounds ----------

def charge() -> np.ndarray:
    """The ball gathering in the hands (seamless 3 s loop; the game raises its volume as the charge grows): the
    contained heat of a furnace, a deep rumble that breathes under a body of flame, with a few fine sparks far back.
    In whole cycles of the loop, no click at the seam."""
    generator = np.random.default_rng(SEEDS["charge"])
    length = int(CHARGE_SECONDS * RATE)
    fade = int(LOOP_CROSSFADE * RATE)
    rumble = with_spectrum(shaped_noise(length, band(45.0, 180.0, 2.0), generator), [(30.0, -12.0), (60.0, 0.0), (150.0, 0.0), (400.0, -20.0)])
    rumble = bell(rumble * breathing(length, 0.3, 2.5, 3.0, generator), 100.0, 2.5, 1.5)
    body = with_spectrum(looped(recording("flamethrower_roar", 1.0, 0.8), length, fade), SPECTRUM["charge"]) * breathing(length, 1.5, 4.0, 3.0, generator)
    body = bell(body, 330.0, 1.75, 1.5)
    fire = soft_clip(with_spectrum(looped(recording("fire_crackle", 0.0, 0.8), length, fade), [(2000.0, 0.0), (8000.0, 0.0), (12000.0, -10.0)]), CRACKLE_LIMIT)
    sparks = pops(length, 55, 0.0, CHARGE_SECONDS, 1.0, 2200.0, 8000.0, generator, loop=True)
    hiss = with_spectrum(shaped_noise(length, band(1500.0, 4500.0, 2.0), generator), [(1500.0, 0.0), (4500.0, 0.0), (8000.0, -15.0)])
    hiss *= breathing(length, 0.5, 3.0, 6.0, generator)
    burning = saturated(gain(CHARGE_MIX["rumble"]) * rumble + body, 1.3)
    burning += gain(CHARGE_MIX["fire"]) * bell(fire + 0.6 * sparks, 4000.0, -2.5, 1.5) + gain(CHARGE_MIX["hiss"]) * hiss
    burning = bell(low_pass(burning, 3500.0), 3000.0, -4.0, 2.0)
    burning = soft_clip(burning / burning.std(), LOOP_PEAK_LIMIT)
    wet = dark_wet(burning, 0.45, 900.0, -14.0, 0.02, generator, loop=True)

    return normalized(burning + wet, CHARGE_PEAK)


def throw(variant: int) -> np.ndarray:
    """The ball leaving the hands (~2.4 s): the first surge. A thump of ignition, the push of a torch opening, a short roar
    of flame behind it and the sparks along the crest of the push, in a medium dark space. Weaker than the burst in sub."""
    generator = np.random.default_rng(SEEDS["throw"] + variant)
    seconds = THROW_SECONDS
    length = int(seconds * RATE)
    time = timeline(seconds)
    thump = grown(ignition_thump(0.5, (105.0, 115.0, 128.0)[variant - 1], 48.0, 0.14, 0.25, 0.02, generator), length)
    push_source = torch_whoosh(variant)
    opening = path_through(len(push_source), [(0.0, 900.0), (0.04, THROW_BRIGHTEST[variant]), (0.3, THROW_BRIGHTEST[variant] * 0.8), (1.2, 500.0)])
    push = placed(sliding_filter(push_source, opening, 0.0), length, int(0.04 * RATE))
    roar = bell(roar_source(0.5 + 1.4 * (variant - 1), THROW_ROAR_PACE[variant], length, "throw"), 1500.0, 4.5, 2.0)
    roar = np.roll(roar, int(0.08 * RATE))
    roar *= np.minimum(1.0, time / 0.06) * np.exp(-np.maximum(time - 0.6, 0.0) / 0.45)
    sparks = pops(length, 40, 0.05, 0.7, 0.3, 2500.0, 8000.0, generator)
    ignition = low_pass(shaped_noise(length, band(40.0, 140.0, 2.0), generator), 140.0) * np.minimum(1.0, time / 0.01) * np.exp(-time / 0.045)
    dry = saturated(THROW_MIX["thump"] * thump + THROW_MIX["ignition"] * normalized(ignition, 1.0) + THROW_MIX["push"] * normalized(push, 1.0) + THROW_MIX["roar"] * roar, 1.6) + gain(THROW_MIX["sparks"]) * sparks
    dry = bell(dry, 1700.0, THROW_MIDS_CUT[variant], 1.5)
    dry = sliding_filter(dry, path_through(length, [(0.0, 12000.0), (0.5, 6000.0), (1.7, 350.0), (seconds, 350.0)]), 0.0)
    wet = dark_wet(dry, 0.9, 1000.0, -10.0, 0.015, generator)
    mixed = np.zeros(len(wet))
    mixed[:length] = fade_edges(dry, 0.0, 0.5)

    return normalized(fade_edges(mixed + wet, 0.002, 0.6), THROW_PEAK)[:int(THROW_SECONDS * RATE + 0.5 * RATE)]


def flight() -> np.ndarray:
    """The ball roaring in flight (seamless 6 s loop, played on the ball in 3D): a furnace body in the low mids and a
    turbulent sub, both flickering as the wind hits the flame, a little live crackle and almost no hiss."""
    generator = np.random.default_rng(SEEDS["flight"])
    length = int(FLIGHT_SECONDS * RATE)
    fade = int(FLIGHT_CROSSFADE * RATE)
    body = with_spectrum(looped(recording("flamethrower_roar", 0.0, 0.85), length, fade), SPECTRUM["flight"])
    licking = np.clip(0.6 + 0.5 * (shaped_noise(length, band(0.5, 4.0, 2.0), generator)), 0.0, 1.0)
    body = licking * body + (1.0 - licking) * low_pass(body, 1800.0)
    sub = with_spectrum(shaped_noise(length, band(50.0, 140.0, 2.0), generator), [(30.0, -12.0), (60.0, 0.0), (140.0, 0.0), (400.0, -20.0)])
    flicker = slow_swell(length, (9, 14, 19, 26), 0.1, generator)
    crackle = soft_clip(with_spectrum(looped(np.tile(recording("fire_crackle", 0.0, 0.8), 2), length, fade), [(2000.0, 0.0), (6500.0, 0.0), (9000.0, -12.0)]), CRACKLE_LIMIT)
    fizz = pops(length, 70, 0.0, FLIGHT_SECONDS, 1.0, 2000.0, 6500.0, generator, loop=True)
    wind = with_spectrum(shaped_noise(length, band(300.0, 2200.0, 2.0), generator), [(250.0, -6.0), (300.0, 0.0), (2200.0, 0.0), (4500.0, -12.0)])
    burning = (body + gain(FLIGHT_MIX["sub"]) * sub + gain(FLIGHT_MIX["wind"]) * wind) * flicker
    burning = saturated(bell(burning, 500.0, 2.5, 1.8), 2.0) + gain(FLIGHT_MIX["crackle"]) * (crackle + 0.6 * fizz)
    dry = soft_clip(low_pass(bell(burning, 300.0, -2.5, 1.2), 7000.0) / burning.std(), LOOP_PEAK_LIMIT)
    wet = dark_wet(dry, 0.35, 800.0, -16.0, 0.01, generator, loop=True)

    return normalized(dry + wet, FLIGHT_PEAK)


# Where each burst variant takes its flame from the recorded flamethrower (seconds in) and how it plays it (pace),
# the end of the sub, how long the dark filter takes to close, the reverb time of the tail (RT60) and its highest frequency.
BOOM_RECIPES = {1: (0.4, 1.0, 32.0, 1.1, 1.6, 900.0), 2: (2.2, 0.92, 36.0, 1.3, 1.8, 1000.0), 3: (3.4, 1.04, 40.0, 1.5, 1.9, 1100.0)}
# The recorded thump under each burst (only its first moment) and the blast that starts the flame.
# Decibels taken off the dry crack (1.5-4 kHz) in the first 120 ms of each burst.
BOOM_CRACK_CUT = {1: -2.0, 2: -5.5, 3: -2.0}
# Decibels added to the flame bloom of each burst (the crackier one gets more flame).
BOOM_BLOOM = {1: 0.0, 2: 1.5, 3: 0.0}
BOOM_THUMP = {1: "cannon_blast", 2: "distant_explosion", 3: "cannon_blast"}


def boom(variant: int) -> np.ndarray:
    """The fireball bursting (~4 s): the second, bigger surge. A quick expansion of flame, a massive sub that blooms,
    the flamethrower roar, open at first and closing to 300 Hz, violent frying that dies sooner, and a short dull
    punch for definition; a long dark tail of open space (RT60 1.6-1.9 s, nothing above 0.9-1.1 kHz)."""
    entry, pace, sub_end, closing, tail_seconds, tail_ceiling = BOOM_RECIPES[variant]
    generator = np.random.default_rng(SEEDS["boom"] + variant)
    seconds = 2.4
    length = int(seconds * RATE)
    time = timeline(seconds)
    flash = with_spectrum(placed(recording("fire_burst_flash", 0.0, generator.uniform(0.95, 1.05)), length, 0), [(250.0, 0.0), (1200.0, 0.0), (3500.0, -9.0), (8000.0, -18.0)])
    flash *= np.minimum(1.0, time / 0.04) * np.exp(-np.maximum(time - 0.05, 0.0) / 0.1)
    sub = pitch_drop(seconds, 85.0, sub_end, 0.32) + 0.5 * low_pass(shaped_noise(length, band(25.0, 100.0, 2.0), generator), 95.0)
    sub = saturated(sub * np.minimum(1.0, time / 0.008) * np.exp(-np.maximum(time - 0.35, 0.0) / 0.3), 1.8)
    surge = np.minimum(1.0, time / 0.09) * np.exp(-np.maximum(time - 0.1, 0.0) / 1.4)
    blast = with_spectrum(placed(recording("flamethrower_blast", 0.05, 0.9), length, 0), SPECTRUM["boom"])
    roar = (roar_source(entry, pace, length, "boom") + 0.4 * blast) * surge
    roar = bell(roar, 600.0, 3.5, 2.5) * np.interp(time, [0.0, 0.7, 1.2], [1.0, 1.0, 0.0]) + roar * np.interp(time, [0.0, 0.7, 1.2], [0.0, 0.0, 1.0])
    roar = sliding_filter(roar, path_through(length, [(0.0, 12000.0), (0.35, 5500.0), (0.35 + closing, 300.0), (seconds, 300.0)]), 0.0)
    fry = pops(length, 150, 0.05, 1.0, 0.3, 2200.0, 9000.0, generator) * np.exp(-time / 0.35) * np.minimum(1.0, time / 0.02)
    thump = placed(filtered(recording(BOOM_THUMP[variant], 0.0, generator.uniform(0.85, 1.0)), 30.0, 1200.0), length, 0)
    punch = bell(thump * np.exp(-time / 0.1) + 0.5 * snap(length, 700.0, 8000.0, generator), 2500.0, -4.0, 2.0) * np.minimum(1.0, (0.3 - time).clip(0.0) / 0.1)
    roar *= gain(BOOM_BLOOM[variant])
    body = BOOM_MIX["flash"] * flash + BOOM_MIX["sub"] * sub + BOOM_MIX["roar"] * roar
    dry = saturated(body, 1.5)
    early = np.interp(time, [0.0, 0.12, 0.2], [1.0, 1.0, 0.0])
    dry += (bell(dry, 2500.0, BOOM_CRACK_CUT[variant], 1.5) - dry) * early
    wet = dark_wet(BOOM_MIX["sub"] * sub + BOOM_MIX["roar"] * roar, tail_seconds, tail_ceiling, -7.5, 0.025, generator, against=dry)
    wet = bell(wet, 400.0, -3.0, 1.5)
    dry += gain(BOOM_MIX["fry"]) * fry + gain(BOOM_MIX["punch"]) * normalized(punch, 1.0)
    mixed = np.zeros(len(wet))
    mixed[:length] = fade_edges(dry, 0.0, 0.4)

    return normalized(fade_edges(mixed + wet, 0.001, 0.6), BOOM_PEAK)[:int(4.2 * RATE)]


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
