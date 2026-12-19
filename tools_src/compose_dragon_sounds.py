"""The dragon spell's sounds: the portal tearing open, its roar of arrival up in the sky, the roar of the dive, the blast of
its face on the ground and the power gathering while the spell is cast. Writes the wavs into art/audio/dragon.

The throats are recordings already in art/audio/src (credited in CREDITS.md): two monster roars and a snarl from a CC0
RPG pack, an alligator bellow (public domain), wolf, dog and goblin snarls (CC0) and a stallion's scream (CC BY 4.0),
all slowed down into something huge. The blast layers CC0 explosions, thunder, fire and rock; the gathering is
synthesised over CC0 fire.

Shaped by numbers measured in Monster Hunter and Elden Ring videos: a roar peaks 10-13 dB over its average and has its
1-4 kHz only 6-8 dB under the whole; a blast peaks 14-17 dB over its average, most of it between 50 and 120 Hz, with its
1-4 kHz 13 dB under the whole.

Usage: python tools_src/compose_dragon_sounds.py [output_dir]   (default art/audio/dragon)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import (
    OUTPUT_DIR as AUDIO_DIR,
    PEAK,
    RATE,
    band,
    burst,
    crackle,
    decay,
    fade_edges,
    falling_rock,
    filtered,
    glide_tone,
    normalized,
    outdoor_reverb,
    placed,
    recording,
    saturated,
    scattered,
    shaped_noise,
    slow_swell,
    struck_bell,
    sub_drop,
    timeline,
    write_wav,
)

OUTPUT_DIR = AUDIO_DIR / "dragon"
# DragonClock.EXIT_FROM: the portal has torn open and the snout breaks through.
PORTAL_OPEN = 0.35
PORTAL_SECONDS = 2.5
PORTAL_PEAK = 0.6
PORTAL_BELLS = (146.8, 220.0, 349.2, 587.3)
EXIT_SECONDS = 3.0
EXIT_PEAK = 0.75  # -2.5 dBFS: the roar of the dive has to stand above it
# (delay in seconds, gain, highs kept in Hz) of the arrival roar coming back from the land.
EXIT_ECHOES = ((0.36, 0.3, 3000.0), (0.78, 0.22, 2200.0), (1.3, 0.16, 1500.0))
ATTACK_SECONDS = 1.6
# The dive's roar stops dead here, right before the face hits the ground.
ATTACK_CUT = 1.45
BOOM_SECONDS = 7.0
CAST_SECONDS = 8.0
# Beats a second of the gathering, from its first whisper to the full circle.
CAST_BEATS = (1.2, 9.0)
# (delay in seconds, gain, highs kept in Hz) of the blast coming back from the hills.
BOOM_ECHOES = ((0.42, 0.16, 1400.0), (0.95, 0.11, 900.0), (1.7, 0.07, 600.0))


def level(sound: np.ndarray) -> np.ndarray:
    """Sound at RMS 1, so layers mix by how loud they are and not by their tallest spike."""
    return sound / (np.sqrt(np.mean(sound**2)) + 1e-9)


def throat(length: int, name: str, start: float, pace: float, delay: float = 0.0, until: float = 60.0) -> np.ndarray:
    """One recorded voice slowed down to pace, from start seconds of the recording to until."""
    voice = recording(name, start, pace)[: int((until - start) / pace * RATE)]

    return placed(level(fade_edges(voice, 0.01, 0.08)), length, int(delay * RATE))


def evened(sound: np.ndarray, seconds: float) -> np.ndarray:
    """Sound held at one loudness (averaged over seconds), so only the swell laid over it grows or dies."""
    window = np.hanning(int(seconds * RATE))
    near = np.convolve(np.ones(len(sound)), window, mode="same")

    return sound / (np.sqrt(np.convolve(sound**2, window, mode="same") / near) + 0.05 * np.sqrt(np.mean(sound**2)))


def rasp(length: int, low: float, high: float, depth: float, generator: np.random.Generator) -> np.ndarray:
    """The flutter of a wet throat: an irregular tremble between low and high hertz, from 1 - depth to 1."""
    flutter = shaped_noise(length, band(low, high, 3.0), generator)

    return 1.0 - depth * (0.5 + 0.5 * np.clip(flutter * 2.0, -1.0, 1.0))


def bent(length: int, name: str, start: float, until: float, paces: tuple, delay: float = 0.0) -> np.ndarray:
    """One recorded voice whose pitch slides through paces, evenly spaced over it, as a throat opening and closing."""
    cut = recording(name, start)[: int((until - start) * RATE)]
    steps = np.interp(np.linspace(0.0, 1.0, int(len(cut) / np.mean(paces))), np.linspace(0.0, 1.0, len(paces)), paces)
    places = np.cumsum(steps)
    voice = np.interp(places, np.arange(len(cut)), cut)[: int(np.searchsorted(places, len(cut) - 1))]

    return placed(level(fade_edges(voice, 0.02, 0.15)), length, int(delay * RATE))


def portal_burst() -> np.ndarray:
    """The portal tears open and the dragon bursts out of it: a rip of energy racing up to PORTAL_OPEN, one deep full
    blow as the snout breaks through, the long body rushing past and the magic falling apart in glitter. A blow of
    power and not of powder: bells in place of the crack, and no thunder after it."""
    generator = np.random.default_rng(2640)
    length = int(PORTAL_SECONDS * RATE)
    time = timeline(PORTAL_SECONDS)
    out = int(PORTAL_OPEN * RATE)
    opening = np.clip(time / PORTAL_OPEN, 0.0, 1.0)
    ripping = np.where(time < PORTAL_OPEN, opening**1.3, np.exp(-(time - PORTAL_OPEN) / 0.05))
    shreds = rasp(length, 45.0, 110.0, 0.85, generator)
    low_rip = shaped_noise(length, band(300.0, 1200.0, 2.0), generator) * (1.0 - opening)
    high_rip = shaped_noise(length, band(1200.0, 6000.0, 2.0), generator) * opening
    climb = glide_tone(160.0, 1500.0, opening) + 0.7 * glide_tone(243.0, 2270.0, opening)
    tear = (level(low_rip + high_rip) * shreds + 0.35 * climb) * ripping
    punch = sub_drop(PORTAL_SECONDS, 120.0, 44.0, 0.26)
    knock = filtered(np.tanh(4.0 * punch), 110.0, 380.0)
    flare = placed(filtered(recording("rpg_spell_fire_07", 0.0, 0.6), 60.0, 5000.0), length, 0)
    blow = placed(saturated(1.2 * punch + 0.8 * knock + 0.7 * flare, 1.6), length, out)
    bells = placed(sum(struck_bell(hertz, time, 0.9) for hertz in PORTAL_BELLS), length, out)
    since = np.maximum(time - PORTAL_OPEN, 0.0)
    passing = np.minimum(1.0, since / 0.3) * np.exp(-np.maximum(since - 0.5, 0.0) / 0.55)
    coils = 0.55 + 0.45 * np.sin(2.0 * np.pi * np.cumsum(5.0 + 4.0 * since) / RATE)
    gust = placed(recording("fire_whoosh_deep", 0.15, 0.9), length, out)
    rush = (shaped_noise(length, band(250.0, 1800.0, 2.0), generator) * coils + 0.5 * gust) * passing
    falling = np.minimum(1.0, since / 0.05) * np.exp(-since / 0.75)
    dust = shaped_noise(length, band(5000.0, 11000.0, 3.0), generator) * rasp(length, 12.0, 30.0, 0.9, generator)
    pings = scattered(length, 45, PORTAL_OPEN, 2.1, glass_ping, generator)
    magic = 0.5 * level(dust) * falling + 1.6 * pings
    burst_out = 0.9 * tear + 1.15 * blow + 0.3 * bells + 2.2 * rush + 0.4 * magic
    wide = outdoor_reverb(saturated(burst_out, 1.7), 1.3, 5000.0, 0.22, generator)[:length]

    return normalized(fade_edges(wide, 0.005, 0.6), PORTAL_PEAK)


def glass_ping(length: int, generator: np.random.Generator, delay: int = 0) -> np.ndarray:
    """One splinter of the broken magic: a tiny high bell."""
    hertz = generator.uniform(2200.0, 5200.0)
    time = timeline(0.3)
    # Two clashing steady tones, as glass: gliding ones draw the falling chirps of a toy laser.
    ping = np.sin(2.0 * np.pi * hertz * time) + 0.5 * np.sin(2.0 * np.pi * 1.59 * hertz * time)

    return placed(fade_edges(ping * decay(0.3, generator.uniform(0.02, 0.07)), 0.001, 0.05), length, delay)


def roar_exit() -> np.ndarray:
    """The arrival, up in the open sky: lower and longer than the roar of the dive, climbing out of the throat for its
    first half second, held, then let go over the land, which gives it back three times."""
    generator = np.random.default_rng(2600)
    length = int(EXIT_SECONDS * RATE)
    time = timeline(EXIT_SECONDS)
    low = (
        1.0 * bent(length, "rpg_creature_roar_03", 0.0, 0.75, (0.3, 0.46, 0.4))
        + 0.9 * bent(length, "rpg_creature_roar_02", 0.1, 0.6, (0.42, 0.4, 0.3), 0.7)
        + 0.9 * bent(length, "alligator_bellow_1", 0.9, 2.5, (0.42, 0.66, 0.6, 0.45))
        + 0.5 * bent(length, "wolf_growl_joseagudelo", 0.0, 1.2, (0.36, 0.5, 0.42))
    )
    call = bent(length, "stallion_call_3", 1.0, 2.3, (0.26, 0.45, 0.44, 0.34))
    tremble = rasp(length, 16.0, 30.0, 0.5, generator)
    edge = filtered(np.tanh(3.0 * level(low) * tremble), 900.0, 4000.0)
    glide = np.interp(time, (0.0, 0.5, EXIT_SECONDS), (0.0, 1.0, 0.2))
    chest = glide_tone(52.0, 78.0, glide) + 0.6 * glide_tone(104.0, 156.0, glide)
    voice = level(np.tanh(1.8 * level(low * tremble))) + 1.1 * level(edge) + 0.6 * level(filtered(call, 500.0, 4500.0))
    swell = np.interp(time, (0.0, 0.12, 0.5, 1.5, 2.4, EXIT_SECONDS), (0.15, 0.45, 1.0, 0.9, 0.3, 0.0))
    roar = saturated(evened(voice + 0.7 * level(chest), 0.3) * swell, 1.5)
    echoes = sum(
        gain * placed(filtered(roar, 80.0, high), length, int(delay * RATE)) for delay, gain, high in EXIT_ECHOES
    )
    sky = outdoor_reverb(roar + echoes, 2.4, 3500.0, 0.35, generator)[:length]

    return normalized(fade_edges(filtered(sky, 35.0, 12000.0), 0.01, 0.4), EXIT_PEAK)


def roar_attack() -> np.ndarray:
    """The dive: every throat at once, torn by distortion, a scream on top; full from the first instant, swelling all
    the way and cut dead."""
    generator = np.random.default_rng(2610)
    length = int(ATTACK_SECONDS * RATE)
    time = timeline(ATTACK_SECONDS)
    low = (
        1.0 * throat(length, "rpg_creature_roar_03", 0.06, 0.6)
        + 0.9 * throat(length, "rpg_creature_roar_02", 0.1, 0.5, 0.35)
        + 0.8 * throat(length, "alligator_bellow_1", 0.9, 0.75, 0.0, 2.6)
        + 0.6 * throat(length, "wolf_growl_joseagudelo", 0.0, 0.6)
    )
    snarl = (
        throat(length, "wolf_snarl_qubodup", 0.0, 0.5)
        + throat(length, "wolf_snarl_qubodup", 0.05, 0.42, 0.7)
        + 0.8 * throat(length, "goblin_snarl_windup_qubodup", 0.2, 0.4, 0.2)
    )
    scream = throat(length, "stallion_call_3", 1.2, 0.62, 0.0, 2.3) + 0.7 * throat(
        length, "stallion_call_4", 0.95, 0.5, 0.25, 2.3
    )
    tremble = rasp(length, 24.0, 48.0, 0.6, generator)
    torn = np.tanh(2.5 * level(low * tremble)) + 0.5 * np.tanh(3.0 * level(snarl * tremble))
    edge = filtered(np.tanh(4.0 * level(low + snarl) * tremble), 1000.0, 4500.0)
    breath = shaped_noise(length, band(900.0, 5000.0, 1.5), generator) * tremble
    chest = glide_tone(95.0, 52.0, time / ATTACK_SECONDS) + 0.5 * glide_tone(190.0, 104.0, time / ATTACK_SECONDS)
    voice = level(torn) + 1.0 * level(edge) + 0.45 * level(filtered(scream, 500.0, 6000.0)) + 0.12 * level(breath)
    swell = np.minimum(1.0, time / 0.008) * (0.6 + 0.4 * np.minimum(time / ATTACK_CUT, 1.0) ** 1.3)
    roar = saturated(evened(voice + 0.7 * level(chest), 0.25) * swell, 1.2)
    near = outdoor_reverb(roar, 0.5, 5000.0, 0.2, generator)[:length]
    alive = np.clip((ATTACK_CUT - time) / 0.012, 0.0, 1.0)

    return normalized(filtered(near, 35.0, 14000.0) * alive, PEAK)


def boom() -> np.ndarray:
    """The face hits the ground. First a dry crack with nothing before it, at full height; right under it the punch,
    with the harmonics a small speaker needs; then the fire, and the thunder rolling away and coming back. The crack
    is laid over the rest after its saturation, so it stands above it."""
    generator = np.random.default_rng(2620)
    length = int(BOOM_SECONDS * RATE)
    time = timeline(BOOM_SECONDS)
    crack = (
        1.0 * burst(length, 900.0, 6000.0, 0.012, generator)
        + 1.3 * burst(length, 300.0, 2500.0, 0.06, generator)
        + 0.5 * burst(length, 2500.0, 11000.0, 0.05, generator)
        + 0.7 * placed(recording("fire_burst_flash"), length, 0) * decay(BOOM_SECONDS, 0.08)
    )
    punch = sub_drop(BOOM_SECONDS, 130.0, 48.0, 0.22) + 0.5 * sub_drop(BOOM_SECONDS, 62.0, 30.0, 0.6)
    knock = filtered(np.tanh(5.0 * punch), 120.0, 420.0)
    shells = (
        placed(filtered(recording("cannon_blast", 0.0, 0.75), 40.0, 7000.0), length, 0)
        + 0.8 * placed(filtered(recording("distant_explosion", 0.0, 0.7), 40.0, 4000.0), length, int(0.01 * RATE))
        + 0.6 * placed(filtered(recording("synthetic_explosion", 0.0, 0.6), 50.0, 5000.0), length, int(0.02 * RATE))
    )
    tearing = slow_swell(length, (31, 57, 93), 0.5, generator)
    fire = (
        shaped_noise(length, band(150.0, 1200.0, 2.0), generator) * decay(BOOM_SECONDS, 0.7)
        + 0.8 * shaped_noise(length, band(1000.0, 4000.0, 2.0), generator) * decay(BOOM_SECONDS, 0.6)
    ) * tearing
    jet = placed(recording("flamethrower_blast", 0.08, 0.7), length, int(0.03 * RATE)) * decay(BOOM_SECONDS, 0.9)
    roll = placed(recording("thunder_roll", 0.5, 0.8), length, int(0.25 * RATE)) * decay(BOOM_SECONDS, 4.5)
    far_crack = placed(filtered(recording("thunder_crack", 0.1, 0.7), 60.0, 2500.0), length, int(1.1 * RATE))
    quake = placed(recording("earthquake_rumble", 0.0, 0.6), length, int(0.1 * RATE)) * decay(BOOM_SECONDS, 2.4)
    rocks = scattered(length, 26, 0.7, 4.5, falling_rock, generator)
    grit = crackle(length, 500.0, 1.4, generator, int(0.3 * RATE))
    body = saturated(1.3 * punch + 1.1 * knock + 1.3 * shells, 2.4)
    tail = 1.0 * roll + 0.7 * far_crack + 0.45 * quake + 0.15 * rocks + 0.12 * grit
    blast = body + 1.1 * fire + 0.7 * jet + 0.6 * tail
    echoes = sum(
        gain * placed(filtered(blast, 40.0, high), length, int(delay * RATE)) for delay, gain, high in BOOM_ECHOES
    )
    wide = outdoor_reverb(blast + echoes, 3.2, 1600.0, 0.22, generator)[:length]

    # Only the tallest spikes give way, so the rest comes up without flattening the hit against the tail.
    return normalized(fade_edges(saturated(wide + 1.8 * crack, 2.0), 0.0, 1.2), PEAK)


def cast_loop() -> np.ndarray:
    """The power gathering: from a whisper of wind to the full circle, a heartbeat that runs faster and faster, a
    chord climbing an octave, fire and glitter joining in the second half. Its last second loops (see the .import) while the full spell is held:
    that second ends fading into what comes right before it."""
    generator = np.random.default_rng(2630)
    length = int(CAST_SECONDS * RATE)
    progress = timeline(CAST_SECONDS) / CAST_SECONDS
    late = np.clip((progress - 0.45) / 0.55, 0.0, 1.0)
    beats = np.cumsum(CAST_BEATS[0] * (CAST_BEATS[1] / CAST_BEATS[0]) ** progress) / RATE
    since_beat = beats % 1.0
    beat = np.exp(-5.0 * since_beat) * np.minimum(1.0, since_beat / 0.03)
    heart = beat * np.sin(2.0 * np.pi * np.cumsum(58.0 + 60.0 * beat) / RATE)
    chord = sum(
        gain * glide_tone(hertz, hertz * 2.0, progress**1.5)
        for hertz, gain in ((73.4, 0.8), (110.0, 1.0), (146.8, 0.7), (220.6, 0.6), (369.2, 0.35), (554.4, 0.25))
    )
    wind = shaped_noise(length, band(250.0, 1400.0, 2.0), generator) * slow_swell(length, (5, 9, 13), 0.5, generator)
    rush = shaped_noise(length, band(1200.0, 6000.0, 2.0), generator) * (0.4 + 0.6 * beat)
    glitter = shaped_noise(length, band(5000.0, 12000.0, 3.0), generator) * (0.3 + 0.7 * beat)
    flames = np.resize(recording("flamethrower_roar"), length)
    ground = shaped_noise(length, band(35.0, 110.0, 3.0), generator)
    gathered = (
        0.5 * level(wind)
        + 0.9 * level(heart) * (0.4 + 0.6 * progress)
        + 0.7 * level(chord) * progress * (0.6 + 0.4 * beat)
        + 0.5 * level(ground) * progress
        + (0.45 * level(rush) + 0.25 * level(glitter) + 0.5 * level(flames)) * late
    )
    drive = np.tanh(gathered * (0.35 + 0.5 * progress))

    rising = fade_edges(drive * 10.0 ** (-26.0 * (1.0 - progress) / 20.0), 0.2, 0.0)
    blend = np.linspace(0.0, 1.0, int(0.15 * RATE))
    lead_in = rising[length - RATE - len(blend) : length - RATE]
    rising[-len(blend) :] = rising[-len(blend) :] * np.sqrt(1.0 - blend) + lead_in * np.sqrt(blend)

    return normalized(rising, PEAK * 0.8)


SOUNDS = {
    "portal_burst": portal_burst,
    "roar_exit": roar_exit,
    "roar_attack": roar_attack,
    "boom": boom,
    "cast_loop": cast_loop,
}


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, make in SOUNDS.items():
        sound = make()
        write_wav(output_dir / f"{name}.wav", sound)
        print(f"SOUND {name}: {len(sound) / RATE:.2f} s")


if __name__ == "__main__":
    main()
