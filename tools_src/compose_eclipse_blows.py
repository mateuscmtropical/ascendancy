"""Sounds of the blows of the sword of black fire (features/magic/eclipse_spell.gd), each made the way a heavy hit is:
a crack and a deep note on the same instant, a torn body under 250 Hz, and a tail of stone and fire that outlives it.

The four taps move a wall of air with the note already in it; the charge is a beast under the ground with fire and low
voices over it (it goes round); each level is a toll, higher than the last: a drum, then brass, then the whole choir; and
each charged blow has a voice of its own: a furnace opened, a wall of flame dragged sideways, the ground split in two.

    python3 tools_src/compose_eclipse_blows.py SAMPLES [OUT_DIR]     (default art/audio/eclipse)

SAMPLES is that of compose_eclipse_call.py. The other layers are the CC0 recordings in art/audio/src.
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

from compose_eclipse_call import RATE, Samples, band, cave, fall, flames, read, shape, torn

AUDIO = Path(__file__).resolve().parent.parent / "art" / "audio"
# The blade is there this long after the sound of a tap begins (EclipseBlows.CUTS).
ARRIVES = 0.1
NOISE = np.random.default_rng(9100)
# The chord of the last level and of the blow that splits the world: D, its semitone and its tritone.
DOOM = (38, 45, 50, 51, 56, 62, 63)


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
        """Pressed against its ceiling: what is under the loudest instant is heard as loud as it.
        falls = (from, to, share): then the tail drops out of the way, so the next blow has something to rise from."""
        song = self.dry + cave(self.wet) * room
        song = band(song, 27.0)
        song = np.tanh(song / np.percentile(np.abs(song), 99.7) * drive)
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


def cut(kit, seconds, pitch, length, roar, bark, high):
    """A tap: the air, the fire dragged by it, and the note of a thing that weighs."""
    mix = Mix(seconds)
    mix.put(gust(length, 45.0, 620.0, 0.4), 0.0, 1.0, 0.3)
    mix.put(gust(length * 0.75, 380.0, high, 0.45), 0.05, 0.34, 0.3)
    mix.put(torn(band(source(roar, 1.45), 55.0, 2400.0), 3.0), 0.03, 0.55, 0.35)
    mix.put(fall(0.9, pitch, 36.0, 11.0, 0.24), ARRIVES, 0.95, 0.1)
    mix.put(torn(band(kit.war[1], 45.0, 900.0), 2.0), ARRIVES, 0.42, 0.5)
    mix.put(shape(torn(band(bark, 60.0, 1500.0), 4.0), [(0, 0), (0.03, 1), (0.5, 0)]), 0.05, 0.36, 0.4)
    mix.put(blaze(seconds - ARRIVES, 90.0, 4200.0, 0.3), ARRIVES, 0.5, 0.2)

    return mix.done(0.88, 1.5, falls=(ARRIVES + 0.12, 0.6, 0.3))


def tear():
    mix = Mix(0.9)
    mix.put(band(source("rock_falling", 0.8, 0.2, 0.5), 120.0, 4200.0), 0.0, 0.8)
    mix.put(band(source("rock_breaking", 1.4, 0.1, 0.5), 70.0, 2600.0), 0.06, 0.7)
    mix.put(band(source("welding_sparks", 1.7, 0.1, 0.6), 700.0, 6000.0), 0.02, 0.35)
    mix.put(blaze(0.8, 70.0, 2400.0), 0.05, 0.5)

    return mix.done(0.7, 1.4, 0.2)


def bite(kit):
    """The body, the bone in it, the bell of the blade, and the fire that takes it."""
    mix = Mix(1.9)
    mix.put(torn(source("punch_heavy_1", 1.45), 2.4), 0.0, 1.0)
    mix.put(torn(band(source("cannon_blast", 1.0), 32.0, 1400.0), 1.8), 0.0, 0.85, 0.4)
    mix.put(band(source("rock_breaking", 1.4, 0.0, 0.3), 160.0, 4200.0), 0.0, 0.5)
    mix.put(band(source("tree_creak", 0.75, 0.1, 0.3), 200.0, 2800.0), 0.012, 0.26)
    mix.put(fall(1.3, 125.0, 33.0, 10.0, 0.34), 0.0, 0.95, 0.1)
    mix.put(shape(band(kit.hard, 90.0, 3600.0), [(0, 1), (0.5, 0.3), (1.2, 0)]), 0.0, 0.3, 0.5)
    mix.put(blaze(1.7, 70.0, 5200.0, 0.4), 0.03, 0.7)

    return mix.done(0.92, 1.7)


def ground(kit):
    """The ground breaks, falls back and goes on burning."""
    mix = Mix(4.0)
    broken(mix, 0.0)
    mix.put(torn(band(kit.boom, 38.0), 2.6), 0.0, 0.85, 0.5)
    mix.put(kit.war[0], 0.0, 0.6, 0.5)
    mix.put(fall(2.6, 135.0, 29.0, 6.0, 0.7), 0.0, 1.0, 0.1)
    mix.put(shape(torn(kit.low[0], 4.0), [(0, 0), (0.03, 1), (0.7, 0.5), (1.6, 0)]), 0.0, 0.34, 0.6)
    mix.put(blaze(3.6, 60.0, 4200.0, 0.4), 0.08, 0.8, 0.3)

    return mix.done(0.95, 1.8, 1.0)


def broken(mix, at):
    mix.put(torn(source("punch_heavy_1", 1.7), 2.6), at, 0.9, 0.4)
    mix.put(torn(band(source("cannon_blast", 1.3), 30.0, 1600.0), 2.0), at, 0.9, 0.5)
    mix.put(band(source("distant_explosion", 1.1), 30.0, 1000.0), at, 0.7, 0.3)
    mix.put(band(source("wham_shatter", 1.6, 0.0, 0.9), 130.0, 5200.0), at, 0.4)
    mix.put(band(source("rock_breaking", 1.4), 70.0, 5000.0), at + 0.02, 0.6)
    mix.put(band(source("rock_falling", 1.25, 0.1), 80.0, 4600.0), at + 0.32, 0.5)


def hold(kit):
    """Something breathes under him while he holds the blade back. Goes round without a seam."""
    seconds, seam = 8.0, 1.5
    mix = Mix(seconds + seam)
    count = len(mix.dry)
    at = np.arange(count) / RATE
    beast = np.concatenate([kit.beast] * (count // len(kit.beast) + 2))
    breath = 0.62 + 0.38 * np.sin(2 * np.pi * at / 2.0) ** 2
    mix.put(torn(band(beast[:count], 60.0, 1500.0), 5.0) * breath[:, None], 0.0, 0.75, 0.4)
    mix.put(flames(count / RATE, 70.0, 3600.0), 0.0, 0.8, 0.2)
    mix.put(kit.sing((26, 38, 45), count / RATE, soft=True), 0.0, 0.5, 0.6)
    note = np.sin(2 * np.pi * 36.0 * at) + 0.5 * np.sin(2 * np.pi * 73.0 * at)
    mix.put(np.repeat((note * breath)[:, None], 2, 1), 0.0, 0.7, 0.0)

    for beat in np.arange(0.0, seconds + seam - 0.5, 1.0):
        mix.put(fall(0.45, 72.0, 38.0, 14.0, 0.13), beat, 0.7, 0.1)

    song = mix.dry + cave(mix.wet) * 0.8
    song = np.tanh(band(song, 27.0) / np.percentile(np.abs(song), 99.5) * 1.2)
    head, tail = round(seconds * RATE), round(seam * RATE)
    way = np.linspace(0.0, np.pi / 2, tail)[:, None]
    round_it = song[:head].copy()
    round_it[:tail] = song[:tail] * np.sin(way) + song[head : head + tail] * np.cos(way)

    return round_it / np.abs(round_it).max() * 0.85


def level(kit, reached):
    """Each one a toll over the last: a drum and fire, then brass, then all of them."""
    seconds = (2.2, 2.9, 4.6)[reached - 1]
    mix = Mix(seconds)
    mix.put(torn(band(kit.war[0], 45.0), 2.2), 0.0, 0.8, 0.6)
    mix.put(fall(1.8, 100.0 + 18.0 * reached, 34.0, 8.0, 0.3 + 0.14 * reached), 0.0, 1.0, 0.1)
    mix.put(blaze(seconds - 0.2, 70.0, 5600.0, 0.3), 0.0, 0.7 + 0.1 * reached, 0.3)
    mix.put(torn(band(source("fire_burst_flash", 1.5), 60.0, 3600.0), 2.0), 0.0, 0.6, 0.4)
    mix.put(shape(band(kit.gong, 60.0, 1600.0 * reached), [(0, 1), (seconds, 0)]), 0.0, 0.3 + 0.2 * reached, 0.6)

    if reached > 1:
        mix.put(torn(band(kit.boom, 38.0), 2.4), 0.0, 0.8, 0.5)

        for part, size in zip(kit.low, (0.55, 0.5, 0.4)):
            voice = shape(torn(part, 5.0), [(0, 0), (0.04, 1), (0.7, 0.7), (seconds - 0.8, 0)])
            mix.put(band(voice, 50.0, 1500.0 * reached), 0.0, size, 0.6)

    if reached > 2:
        mix.put(kit.sing(DOOM, 3.4), 0.0, 1.25, 0.8)
        mix.put(shape(kit.crash, [(0, 1), (1.6, 0.3), (3.0, 0)]), 0.0, 0.5, 0.5)
        mix.put(band(source("thunder_crash_close", 1.3), 40.0, 2400.0), 0.0, 0.5, 0.4)

    return mix.done(0.86 + 0.03 * reached, 1.5, 0.9, falls=(0.3, 1.6, (0.6, 0.5, 0.4)[reached - 1]))


def thrust(kit):
    """A furnace opened in his face: the crack, then the jet that does not stop."""
    mix = Mix(2.8)
    mix.put(torn(band(source("cannon_blast", 1.15), 30.0, 2600.0), 2.4), 0.0, 1.0, 0.5)
    mix.put(band(source("thunder_whip", 1.2), 200.0, 6000.0), 0.0, 0.45, 0.4)
    mix.put(fall(2.0, 150.0, 34.0, 7.0, 0.5), 0.0, 1.0, 0.1)
    mix.put(torn(band(source("flamethrower_roar", 1.5), 50.0, 3000.0), 3.0), 0.02, 0.9, 0.4)
    mix.put(torn(band(source("flamethrower_blast", 1.3), 60.0, 4200.0), 2.0), 0.0, 0.7, 0.4)
    mix.put(shape(torn(kit.bark, 4.0), [(0, 0), (0.02, 1), (0.7, 0.6), (1.1, 0)]), 0.0, 0.5, 0.5)
    mix.put(kit.war[1], 0.0, 0.5, 0.5)
    mix.put(blaze(2.6), 0.03, 0.8)

    return mix.done(0.94, 1.8, 0.8, falls=(0.3, 1.2, 0.32))


def crescent(kit):
    """A wall of flame dragged from one side of the world to the other."""
    mix = Mix(3.2)
    side = np.linspace(0.0, 1.0, round(1.1 * RATE))
    sweep = gust(1.1, 45.0, 900.0, 0.3) * np.stack([1.0 - 0.7 * side, 0.3 + 0.7 * side], 1)
    mix.put(sweep, 0.0, 1.1, 0.4)
    mix.put(gust(0.8, 500.0, 5200.0, 0.28), 0.0, 0.5, 0.4)
    mix.put(torn(band(source("fire_whoosh_deep", 1.6), 45.0, 2600.0), 3.0), 0.0, 0.95, 0.4)
    mix.put(torn(band(source("cannon_blast", 1.4), 30.0, 1400.0), 2.0), 0.0, 0.8, 0.5)
    mix.put(fall(2.2, 135.0, 31.0, 6.0, 0.55), 0.0, 1.0, 0.1)
    mix.put(shape(band(torn(kit.scrape, 3.0), 120.0, 3600.0), [(0, 1), (0.5, 0.6), (1.1, 0)]), 0.0, 0.4, 0.5)
    mix.put(shape(torn(kit.low[1], 5.0), [(0, 0), (0.03, 1), (0.8, 0.6), (1.8, 0)]), 0.0, 0.45, 0.6)
    mix.put(torn(band(kit.war[0], 45.0), 2.0), 0.0, 0.55, 0.5)
    mix.put(blaze(3.0, 70.0, 5600.0, 0.45), 0.05, 0.9)

    return mix.done(0.95, 1.8, 1.0, falls=(0.4, 1.4, 0.34))


def sunder(kit):
    """The world loses its colours: a dry crack and a hole of silence, and then the ground splits under every voice."""
    mix = Mix(6.4)
    late = 0.09
    mix.put(band(source("thunder_crack_close", 0.9, 0.0, 0.07), 300.0, 9000.0), 0.0, 0.9, 0.0)
    broken(mix, late)
    mix.put(torn(band(kit.boom, 34.0), 3.0), late, 1.0, 0.6)
    mix.put(torn(band(kit.war[0], 45.0), 2.4), late, 0.8, 0.6)
    mix.put(fall(4.4, 170.0, 27.0, 4.5, 1.1), late, 1.25, 0.1)
    mix.put(band(source("thunder_crash_close", 1.5), 32.0, 3200.0), late, 0.8, 0.5)
    mix.put(shape(band(kit.gong, 50.0), [(0, 1), (3.0, 0.5), (5.8, 0)]), late, 0.7, 0.6)
    mix.put(shape(kit.crash, [(0, 1), (2.0, 0.3), (3.4, 0)]), late, 0.45, 0.5)
    mix.put(kit.sing(DOOM, 4.4), late, 1.15, 0.9)

    for part, size in zip(kit.low, (0.6, 0.55, 0.45)):
        voice = shape(torn(part, 5.0), [(0, 0), (0.04, 1), (1.2, 0.8), (3.2, 0)])
        mix.put(band(voice, 45.0, 3200.0), late, size, 0.7)

    mix.put(band(source("earthquake_rumble", 1.2), 28.0, 500.0), late + 0.2, 0.7, 0.2)
    mix.put(blaze(5.8, 60.0, 4800.0, 0.5), late, 1.0, 0.3)

    return mix.done(0.97, 1.9, 1.8, falls=(0.6, 2.4, 0.36))


def main():
    kit = Samples(sys.argv[1])
    folder = Path(sys.argv[2]) if len(sys.argv) > 2 else AUDIO / "eclipse"
    folder.mkdir(parents=True, exist_ok=True)
    made = {
        "cut_cleave": lambda: cut(kit, 1.5, 120.0, 0.52, "flamethrower_blast", kit.bark, 3200.0),
        "cut_reap": lambda: cut(kit, 1.7, 105.0, 0.62, "fire_whoosh_deep", kit.beast, 2600.0),
        "cut_rise": lambda: cut(kit, 1.5, 140.0, 0.5, "fireball_whoosh", kit.bark, 4200.0),
        "cut_crush": lambda: cut(kit, 1.4, 95.0, 0.55, "flamethrower_roar", kit.beast, 2400.0),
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
