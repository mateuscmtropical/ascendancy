"""Sounds of the blows of the sword of black fire (features/magic/eclipse_spell.gd), each made the way a heavy hit is:
the snap of the steel and a deep note on the same instant, a body under them, and a tail of stone and fire.

The four taps move a wall of air and ring; the charge climbs with the charge itself (charge_hold: note, fire, heart and
the whine of the blade all rise to the last level and then hold there, strained, going round); each level is told by its
strokes, one, two and three, each higher; and each charged blow has a voice of its own: a furnace opened, a wall of flame
dragged sideways, the ground split in two. The end is the fire drawn back into the steel and put out.

    python3 tools_src/compose_eclipse_blows.py SAMPLES [OUT_DIR]     (default art/audio/eclipse)

SAMPLES is that of compose_eclipse_call.py. The other layers are the CC0 recordings in art/audio/src.
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

from compose_eclipse_call import RATE, Samples, band, cave, fall, flames, held, read, ring, shape, torn

AUDIO = Path(__file__).resolve().parent.parent / "art" / "audio"
# The blade is there this long after the sound of a tap begins (EclipseBlows.CUTS).
ARRIVES = 0.1
NOISE = np.random.default_rng(9100)
# The chord of the last level and of the blow that splits the world: D, its semitone and its tritone.
DOOM = (38, 45, 50, 51, 56, 62, 63)
# When each level of the charge is reached (QuickSpellNumbers.charge_seconds) and where what holds begins to go round (s).
LEVELS = (0.55, 1.3, 2.35)
ROUND_FROM, ROUND_FOR = 2.6, 6.0
# The note of the blade at each level: D, A and the D over it.
STEEL = (293.7, 440.0, 587.3)


class Mix:
    """Layers on one instant, and the stone room they are heard in."""

    def __init__(self, seconds):
        self.dry = np.zeros((round(seconds * RATE), 2))
        self.wet = np.zeros_like(self.dry)

    def put(self, sound, at=0.0, size=1.0, echo=0.25):
        start = round(at * RATE)
        sound = sound[: len(self.dry) - start]
        sound = sound / (np.abs(sound).max() + 1e-9) * size
        self.dry[start : start + len(sound)] += sound
        self.wet[start : start + len(sound)] += sound * echo

        return self

    def done(self, peak=0.94, drive=1.4, fade=0.5, room=0.8, falls=None):
        """Held under its ceiling, so that what is under the loudest instant is heard, with nothing torn.
        falls = (from, to, share): then the tail drops out of the way, so the next blow has something to rise from."""
        song = self.dry + cave(self.wet) * room
        song = band(song, 36.0)
        song = held(song / np.percentile(np.abs(song), 99.7), drive)
        end = len(song) / RATE
        song = shape(song, [(0, 1), (end - fade, 1), (end - 0.01, 0)])
        if falls:
            start, stop, share = falls
            way = np.clip((np.arange(len(song)) / RATE - start) / (stop - start), 0.0, 1.0)
            song = song * (share ** (np.sin(way * np.pi / 2) ** 1.5))[:, None]

        return song / np.abs(song).max() * peak


def source(name, slower=1.0, start=0.0, seconds=0.0):
    """A recording of the project, from its first loud instant."""
    sound = read(str(AUDIO / "src" / f"{name}.wav"), slower)[round(start * RATE) :]

    return sound[: round(seconds * RATE)] if seconds else sound


def gust(seconds, low, high, top=0.46):
    """Air pushed aside by something big and quick: it swells to its fastest and goes as it came."""
    count = round(seconds * RATE)
    way = np.linspace(0.0, 1.0, count)
    swell = np.exp(-0.5 * ((way - top) / np.where(way < top, 0.17, 0.22)) ** 2)
    uneven = np.interp(way, np.linspace(0, 1, 9), NOISE.uniform(0.7, 1.0, 9))
    swell *= np.minimum(1.0, (1.0 - way) / 0.12) * np.minimum(1.0, way / 0.02) * uneven

    return band(NOISE.standard_normal((count, 2)), low, high) * swell[:, None]


def blaze(seconds, low=80.0, high=5200.0, life=0.5):
    at = [(0, 0), (0.02, 1), (seconds * 0.35, life), (seconds * 0.98, 0)]

    return shape(flames(seconds, low, high), at)


def snap(pitch, life=0.35, seconds=1.2):
    """The steel meeting what it meets: a crack no longer than a blink and the note of the blade."""
    song = ring(pitch, life, seconds, 1.2)
    metal = band(source("rpg_metal_03", 1.15, 0.0, 0.35), 700.0, 11000.0)
    whip = band(source("thunder_crack_close", 0.8, 0.0, 0.05), 900.0, 12000.0)

    for part, size in ((metal, 0.7), (whip, 0.8)):
        part = part[: len(song)]
        song[: len(part)] += part / np.abs(part).max() * size

    return song


def cut(kit, seconds, pitch, length, roar, bark, steel):
    """A tap: the air, the steel in it, the fire dragged behind and the note of a thing that weighs."""
    mix = Mix(seconds)
    mix.put(gust(length, 70.0, 900.0, 0.4), 0.0, 0.62, 0.3)
    mix.put(gust(length * 0.6, 900.0, 5200.0, 0.42), 0.04, 0.26, 0.2)
    mix.put(snap(steel, 0.28), ARRIVES, 1.1, 0.35)
    mix.put(band(source(roar, 1.35), 90.0, 2600.0), 0.03, 0.34, 0.3)
    mix.put(fall(0.8, pitch, 42.0, 11.0, 0.18), ARRIVES, 0.72, 0.1)
    mix.put(torn(band(kit.war[1], 60.0, 1400.0), 1.4), ARRIVES, 0.5, 0.4)
    mix.put(shape(torn(band(bark, 80.0, 1500.0), 2.0), [(0, 0), (0.03, 1), (0.4, 0)]), 0.05, 0.2, 0.4)
    mix.put(blaze(seconds - ARRIVES, 120.0, 3000.0, 0.25), ARRIVES, 0.2, 0.2)

    return mix.done(0.84, 1.4, falls=(ARRIVES + 0.14, 0.6, 0.4))


def tear():
    mix = Mix(0.9)
    mix.put(band(source("rock_falling", 0.8, 0.2, 0.5), 120.0, 4200.0), 0.0, 0.8)
    mix.put(band(source("rock_breaking", 1.4, 0.1, 0.5), 70.0, 2600.0), 0.06, 0.7)
    mix.put(band(source("welding_sparks", 1.7, 0.1, 0.6), 700.0, 6000.0), 0.02, 0.35)
    mix.put(blaze(0.8, 70.0, 2400.0), 0.05, 0.5)

    return mix.done(0.7, 1.4, 0.2)


def bite(kit):
    """The steel in the body, the bone in it, and the fire that takes it."""
    mix = Mix(1.7)
    mix.put(torn(source("punch_heavy_1", 1.3), 1.5), 0.0, 1.0)
    mix.put(snap(370.0, 0.3), 0.004, 1.1, 0.3)
    mix.put(band(source("cannon_blast", 1.0), 45.0, 1800.0), 0.0, 0.6, 0.3)
    mix.put(band(source("rock_breaking", 1.3, 0.0, 0.3), 220.0, 6000.0), 0.0, 0.5)
    mix.put(band(source("tree_creak", 0.7, 0.1, 0.3), 260.0, 4200.0), 0.012, 0.3)
    mix.put(fall(1.0, 125.0, 38.0, 10.0, 0.24), 0.0, 0.7, 0.1)
    mix.put(blaze(1.5, 120.0, 3400.0, 0.3), 0.03, 0.25)

    return mix.done(0.88, 1.5, falls=(0.25, 1.0, 0.45))


def ground(kit):
    """The ground breaks, falls back and goes on burning."""
    mix = Mix(3.6)
    broken(mix, 0.0)
    mix.put(snap(261.6, 0.5), 0.0, 0.7, 0.5)
    mix.put(torn(band(kit.boom, 45.0), 1.4), 0.0, 0.7, 0.4)
    mix.put(kit.war[0], 0.0, 0.6, 0.4)
    mix.put(fall(2.0, 135.0, 34.0, 6.0, 0.5), 0.0, 0.75, 0.1)
    mix.put(blaze(3.2, 100.0, 3000.0, 0.35), 0.08, 0.3, 0.3)

    return mix.done(0.92, 1.5, 1.0, falls=(0.5, 1.8, 0.45))


def broken(mix, at):
    mix.put(torn(source("punch_heavy_1", 1.5), 1.6), at, 0.8, 0.3)
    mix.put(torn(band(source("cannon_blast", 1.2), 40.0, 2400.0), 1.3), at, 0.85, 0.4)
    mix.put(band(source("wham_shatter", 1.4, 0.0, 0.9), 180.0, 8000.0), at, 0.45)
    mix.put(band(source("rock_breaking", 1.3), 110.0, 7000.0), at + 0.02, 0.6)
    mix.put(band(source("rock_falling", 1.2, 0.1), 120.0, 6000.0), at + 0.32, 0.4)


def hold(kit):
    """It climbs as the charge does, from a breath to all of it, and then holds there without a seam (ROUND_FROM)."""
    seam = 1.0
    seconds = ROUND_FROM + ROUND_FOR + seam
    at = np.arange(round(seconds * RATE)) / RATE
    risen = np.clip(at / LEVELS[-1], 0.0, 1.0)
    strain = 1.0 - 0.3 * (at > LEVELS[-1]) * (0.5 + 0.5 * np.sin(2 * np.pi * 8.0 * at))
    mix = Mix(seconds)

    def layer(sound, power, size, echo=0.3, start=0.0):
        """In at its share of the climb, and louder with it."""
        grown = np.clip((risen - start) / (1.0 - start), 0.0, 1.0) ** power
        mix.put(sound[: len(at)] / np.abs(sound).max() * grown[:, None], 0.0, size, echo)

    def gliding(low, octaves):
        return 2 * np.pi * np.cumsum(low * 2.0 ** (octaves * risen)) / RATE

    # The note under him goes up an octave.
    turn = gliding(41.2, 1.0)
    layer(np.repeat((np.sin(turn) + 0.6 * np.sin(2 * turn) + 0.3 * np.sin(3 * turn))[:, None], 2, 1), 0.7, 0.55, 0.1)
    # The blade begins to sing, two octaves up to the note of the last level.
    whine = np.zeros((len(at), 2))

    for step, size in ((1.0, 1.0), (2.756, 0.6), (5.404, 0.3)):
        for side, off in enumerate((0.996, 1.004)):
            whine[:, side] += size * np.sin(gliding(STEEL[-1] / 4.0 * step * off, 2.0) + step)

    layer(whine * strain[:, None], 2.0, 0.4, 0.5, 0.1)
    # The fire opens from the bottom up.
    layer(flames(seconds, 80.0, 500.0), 0.8, 0.45, 0.2)
    layer(flames(seconds, 500.0, 2400.0), 1.6, 0.42, 0.2)
    layer(flames(seconds, 2400.0, 7000.0), 2.6, 0.22, 0.2, 0.3)
    beast = np.concatenate([kit.beast] * (len(at) // len(kit.beast) + 2))[: len(at)]
    layer(torn(band(beast, 80.0, 1600.0), 2.5) * strain[:, None], 1.0, 0.5, 0.4)
    layer(kit.sing((38, 45, 50, 51), seconds, soft=True), 1.4, 0.6, 0.6, 0.23)
    layer(kit.sing((57, 62, 63, 69), seconds, soft=True)[: len(at)] * strain[:, None], 1.5, 0.45, 0.7, 0.55)

    # His heart, faster and faster, until it is a roll.
    beat = 0.1

    while beat < seconds - 0.3:
        share = min(beat / LEVELS[-1], 1.0)
        mix.put(torn(band(kit.war[1][: RATE // 3], 50.0, 900.0), 1.4), beat, 0.16 + 0.5 * share, 0.3)
        beat += 0.42 - 0.295 * share if share < 1.0 else 0.125

    # The air is drawn in towards the last level.
    drawn = band(kit.crash[: round(1.5 * RATE)][::-1], 300.0, 9000.0)
    mix.put(shape(drawn, [(0, 0), (0.9, 0.3), (1.5, 1)]), LEVELS[-1] - 1.5, 0.5, 0.2)

    song = mix.dry + cave(mix.wet) * 0.7
    song = held(band(song, 36.0) / np.percentile(np.abs(song), 99.7), 1.15)
    first, count, tail = (round(share * RATE) for share in (ROUND_FROM, ROUND_FOR, seam))
    way = np.linspace(0.0, np.pi / 2, tail)[:, None]
    whole = song[: first + count].copy()
    whole[-tail:] = whole[-tail:] * np.cos(way) + song[first - tail : first] * np.sin(way)

    return whole / np.abs(whole).max() * 0.86


def level(kit, reached):
    """Told by its strokes: one, two and three of them, each higher. Brass from the second on, every voice at the last."""
    seconds = (1.5, 2.1, 3.6)[reached - 1]
    mix = Mix(seconds)

    for stroke in range(reached):
        last = stroke == reached - 1
        at, size = 0.105 * stroke, 1.0 if last else 0.62
        mix.put(ring(STEEL[stroke], 0.5 + 0.25 * reached, seconds - at), at, size, 0.5)
        mix.put(snap(STEEL[stroke], 0.2, 0.5), at, 0.4 * size, 0.2)
        mix.put(torn(band(kit.war[0], 60.0), 1.4), at, 0.62 * size, 0.4)
        mix.put(fall(1.0, 100.0 + 20.0 * stroke, 40.0, 9.0, 0.2), at, 0.6 * size, 0.1)

    at = 0.105 * (reached - 1)
    mix.put(band(source("fire_burst_flash", 1.3), 120.0, 5000.0), at, 0.3 + 0.1 * reached, 0.3)

    if reached > 1:
        for part, size in zip(kit.low, (0.4, 0.4, 0.34)):
            voice = shape(torn(part, 2.4), [(0, 0), (0.04, 1), (0.5, 0.6), (seconds - 0.8, 0)])
            mix.put(band(voice, 70.0, 1800.0 * reached), at, size, 0.5)

    if reached > 2:
        mix.put(kit.sing(DOOM, 2.6), at, 0.85, 0.7)
        mix.put(shape(kit.crash, [(0, 1), (1.2, 0.3), (2.6, 0)]), at, 0.6, 0.4)
        mix.put(torn(band(kit.boom, 45.0), 1.4), at, 0.6, 0.4)

    return mix.done(0.78 + 0.05 * reached, 1.3, 0.7, falls=(at + 0.25, 1.4, 0.5))


def thrust(kit):
    """A furnace opened in his face: the steel, the crack, then the jet."""
    mix = Mix(2.6)
    mix.put(snap(STEEL[1], 0.55, 1.6), 0.0, 1.4, 0.4)
    mix.put(band(source("thunder_whip", 1.1), 300.0, 9000.0), 0.0, 0.5, 0.3)
    mix.put(torn(band(source("cannon_blast", 1.1), 45.0, 3200.0), 1.4), 0.0, 0.85, 0.4)
    mix.put(fall(1.5, 150.0, 40.0, 8.0, 0.34), 0.0, 0.72, 0.1)
    mix.put(kit.war[1], 0.0, 0.6, 0.4)
    mix.put(band(source("flamethrower_blast", 1.2), 100.0, 5000.0), 0.01, 0.5, 0.3)
    mix.put(band(source("flamethrower_roar", 1.3), 90.0, 2600.0), 0.05, 0.36, 0.3)
    mix.put(shape(torn(kit.bark, 2.0), [(0, 0), (0.02, 1), (0.7, 0.5), (1.1, 0)]), 0.0, 0.3, 0.4)

    return mix.done(0.9, 1.45, 0.8, falls=(0.35, 1.3, 0.4))


def crescent(kit):
    """Drawn, and then the whole width of the world cut: the steel goes from one ear to the other, and the wall of flame
    it drags falls after it. Twice struck, it is the bigger of the two."""
    mix = Mix(3.2)
    side = np.linspace(0.0, 1.0, round(1.0 * RATE))
    across = np.stack([1.0 - 0.75 * side, 0.25 + 0.75 * side], 1)
    mix.put(gust(1.0, 70.0, 1300.0, 0.26) * across, 0.0, 0.8, 0.4)
    mix.put(gust(0.8, 900.0, 7000.0, 0.24), 0.0, 0.34, 0.3)
    mix.put(snap(STEEL[0], 0.8, 2.2), 0.0, 1.45, 0.5)
    mix.put(ring(STEEL[2], 0.7, 1.0)[: len(side)] * across, 0.03, 0.6, 0.5)
    mix.put(torn(band(source("cannon_blast", 1.25), 42.0, 2600.0), 1.4), 0.0, 0.95, 0.4)
    mix.put(shape(band(kit.tear, 700.0, 9000.0), [(0, 1), (0.4, 0.7), (0.9, 0)]), 0.0, 0.34, 0.4)
    mix.put(fall(1.8, 140.0, 38.0, 7.0, 0.42), 0.0, 0.8, 0.1)

    # The wall of flame comes down behind it.
    mix.put(torn(band(kit.war[0], 55.0), 1.5), 0.17, 0.8, 0.5)
    mix.put(torn(band(kit.boom, 45.0), 1.4), 0.17, 0.75, 0.4)
    mix.put(band(source("wham_shatter", 1.4, 0.0, 0.9), 200.0, 8000.0), 0.17, 0.45, 0.4)
    mix.put(band(source("fire_whoosh_deep", 1.4), 80.0, 3200.0), 0.1, 0.55, 0.4)
    mix.put(shape(torn(kit.low[1], 2.4), [(0, 0), (0.03, 1), (0.8, 0.6), (1.8, 0)]), 0.0, 0.42, 0.5)
    mix.put(blaze(3.0, 120.0, 3200.0, 0.35), 0.1, 0.26)

    return mix.done(0.96, 1.6, 1.0, falls=(0.6, 1.7, 0.42))


def sunder(kit):
    """Out of the silence (EclipseHush): the steel, the ground split under every voice, and the note of the blade over it."""
    mix = Mix(6.4)
    mix.put(snap(STEEL[0], 1.6, 4.0), 0.0, 1.35, 0.6)
    mix.put(ring(STEEL[1], 1.4, 3.0), 0.01, 0.55, 0.6)
    mix.put(band(source("thunder_crack_close", 0.9, 0.0, 0.3), 300.0, 11000.0), 0.0, 0.8, 0.3)
    broken(mix, 0.0)
    mix.put(torn(band(kit.boom, 40.0), 1.5), 0.0, 0.95, 0.5)
    mix.put(torn(band(kit.war[0], 55.0), 1.5), 0.0, 0.9, 0.5)
    mix.put(fall(3.4, 170.0, 32.0, 5.0, 0.8), 0.0, 1.0, 0.1)
    mix.put(band(source("thunder_crash_close", 1.4), 60.0, 4200.0), 0.05, 0.55, 0.4)
    mix.put(shape(band(kit.gong, 80.0), [(0, 1), (3.0, 0.5), (5.8, 0)]), 0.0, 0.55, 0.5)
    mix.put(shape(kit.crash, [(0, 1), (2.0, 0.3), (3.4, 0)]), 0.0, 0.7, 0.4)
    mix.put(kit.sing(DOOM, 4.4), 0.0, 1.0, 0.8)

    for part, size in zip(kit.low, (0.5, 0.5, 0.42)):
        voice = shape(torn(part, 2.4), [(0, 0), (0.04, 1), (1.2, 0.8), (3.2, 0)])
        mix.put(band(voice, 60.0, 4200.0), 0.0, size, 0.6)

    mix.put(band(source("earthquake_rumble", 1.2), 45.0, 500.0), 0.25, 0.4, 0.2)
    mix.put(blaze(5.8, 110.0, 3200.0, 0.45), 0.05, 0.35, 0.3)

    return mix.done(0.98, 1.65, 1.8, falls=(0.9, 2.8, 0.42))


def ending(kit):
    """The sword is undone: the fire and the voices are drawn back into the steel, it is put out with one stroke, its note
    sinks away and the ash is left crackling."""
    shut = 0.55
    mix = Mix(3.8)
    drawn = shape(kit.sing((50, 51, 57, 62), shut)[: round(shut * RATE)], [(0, 0), (shut - 0.03, 1), (shut, 0)])
    air = band(kit.crash[: round(shut * RATE)][::-1], 260.0, 8000.0)
    mix.put(ring(STEEL[1], 0.5, 1.0), 0.0, 0.55, 0.5)
    mix.put(drawn, 0.0, 0.5, 0.4)
    mix.put(shape(air, [(0, 0.05), (shut * 0.6, 0.4), (shut - 0.01, 1), (shut, 0)]), 0.0, 0.55, 0.2)
    mix.put(shape(flames(shut, 100.0, 3600.0), [(0, 1), (shut * 0.5, 0.6), (shut, 0.1)]), 0.0, 0.5, 0.2)

    mix.put(torn(band(kit.war[0], 50.0), 1.4), shut, 0.9, 0.6)
    mix.put(torn(band(kit.boom, 42.0), 1.3), shut, 0.6, 0.5)
    mix.put(fall(2.2, 120.0, 34.0, 4.0, 0.6), shut, 0.8, 0.1)
    # The note of the blade goes down as it cools.
    note = ring(STEEL[0], 1.3, 3.4)
    sunk = np.cumsum(1.0 - 0.28 * np.clip(np.arange(len(note)) / RATE / 2.2, 0.0, 1.0))
    note = np.stack([np.interp(sunk, np.arange(len(note)), ear) for ear in note.T], 1)
    mix.put(note, shut, 0.7, 0.8)
    mix.put(shape(band(kit.gong, 60.0, 1800.0), [(0, 1), (3.0, 0)]), shut, 0.4, 0.6)
    ash = band(source("fire_crackle", 1.0, 0.0, 2.6), 700.0, 7000.0)
    mix.put(shape(ash, [(0, 0), (0.2, 1), (2.5, 0)]), shut + 0.1, 0.3, 0.2)

    return mix.done(0.9, 1.25, 1.2)


def main():
    kit = Samples(sys.argv[1])
    folder = Path(sys.argv[2]) if len(sys.argv) > 2 else AUDIO / "eclipse"
    folder.mkdir(parents=True, exist_ok=True)
    made = {
        "cut_cleave": lambda: cut(kit, 1.5, 120.0, 0.52, "flamethrower_blast", kit.bark, 392.0),
        "cut_reap": lambda: cut(kit, 1.7, 105.0, 0.62, "fire_whoosh_deep", kit.beast, 349.2),
        "cut_rise": lambda: cut(kit, 1.5, 140.0, 0.5, "fireball_whoosh", kit.bark, 466.2),
        "cut_crush": lambda: cut(kit, 1.4, 95.0, 0.55, "flamethrower_roar", kit.beast, 311.1),
        "tear": tear,
        "bite": lambda: bite(kit),
        "ground": lambda: ground(kit),
        "charge_hold": lambda: hold(kit),
        "charge_1": lambda: level(kit, 1),
        "charge_2": lambda: level(kit, 2),
        "charge_3": lambda: level(kit, 3),
        "thrust": lambda: thrust(kit),
        "crescent": lambda: crescent(kit),
        "sunder": lambda: sunder(kit),
        "ending": lambda: ending(kit),
    }

    for name, make in made.items():
        song = make()
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-"]
            + ["-ar", "44100", "-c:a", "pcm_s16le", str(folder / f"{name}.wav")],
            input=song.astype(np.float32).tobytes(),
            check=True,
        )
        one = song.mean(1)
        power = np.abs(np.fft.rfft(one)) ** 2
        hertz = np.fft.rfftfreq(len(one), 1.0 / RATE)
        edges = ((0, 60), (60, 120), (120, 700), (700, 3000), (3000, 24000))
        shares = [power[(hertz >= a) & (hertz < b)].sum() / power.sum() for a, b in edges]
        loud = 20 * np.log10(np.sqrt((song[: RATE // 2] ** 2).mean()))
        print(f"{name}: {len(one) / RATE:.1f} s, {loud:.1f} dB, " + " ".join(f"{s:.0%}" for s in shares))


if __name__ == "__main__":
    main()
