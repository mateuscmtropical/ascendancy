"""The calling of the sword of black fire: a gong and a war drum when he raises his hands, a beast
that growls under the ground while the fire gathers between them, metal torn open when they part,
and the great blow when the blade is whole: brass and a choir on one black chord, over a note that
sinks out of hearing, with a tail of dark stone.

    python3 tools_src/compose_eclipse_call.py SAMPLES OUT.wav

SAMPLES holds the clones vsco/ (VSCO 2 CE, CC0) and vcsl/ (VCSL, CC0), and choir.sf3 (MuseScore
General, MIT), sung through fluidsynth. The times are those of EclipsePose and EclipseMotion.
"""

import glob
import os
import struct
import subprocess
import sys
import tempfile

import numpy as np

RATE = 48000
# The hands meet, part, and the blade is whole (s).
MET, PARTED, BORN = 0.46, 1.0, 1.78
WHOLE = 7.4
PEAK = 0.93
NOISE = np.random.default_rng(66)


def read(path, slower=1.0):
    """A recording, played that many times slower (and lower)."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"],
        capture_output=True,
        check=True,
    ).stdout
    sound = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)
    loud = np.abs(sound).max(1)
    sound = sound[np.argmax(loud > loud.max() * 0.02) :]

    if slower != 1.0:
        at = np.arange(0, len(sound) - 1, 1.0 / slower)
        sound = np.stack([np.interp(at, np.arange(len(sound)), side) for side in sound.T], 1)

    return sound / np.abs(sound).max()


def band(sound, low=None, high=None, order=2):
    count = len(sound) + RATE // 4
    pitch = np.fft.rfftfreq(count, 1.0 / RATE)[:, None]
    gain = np.ones_like(pitch)

    if low:
        gain /= np.sqrt(1.0 + (low / np.maximum(pitch, 1e-3)) ** (2 * order))

    if high:
        gain /= np.sqrt(1.0 + (pitch / high) ** (2 * order))

    return np.fft.irfft(np.fft.rfft(sound, count, axis=0) * gain, count, axis=0)[: len(sound)]


def torn(sound, drive):
    return np.tanh(sound * drive) / np.tanh(drive)


def shape(sound, points):
    """The loudness through these (s, 0 to 1)."""
    times, sizes = zip(*points)
    at = np.arange(len(sound)) / RATE

    return sound * np.interp(at, times, sizes)[:, None]


def fall(seconds, high, low, speed, life):
    """A deep note that sinks."""
    at = np.arange(int(seconds * RATE)) / RATE
    pitch = low + (high - low) * np.exp(-at * speed)
    wave = np.sin(2 * np.pi * np.cumsum(pitch) / RATE)

    return np.repeat((torn(wave, 1.6) * np.exp(-at / life))[:, None], 2, 1)


def flames(seconds, low, high):
    """Fire in a wind: rough noise that never holds still."""
    count = int(seconds * RATE)
    rough = band(NOISE.standard_normal((count, 2)), low, high)
    lick = np.abs(band(NOISE.standard_normal((count, 2)), None, 13.0, 1))

    return rough / np.abs(rough).max() * (0.35 + 0.65 * lick / lick.max())


def cave(sound, seconds=3.4, dark=2600.0):
    count = int(seconds * RATE)
    at = np.arange(count) / RATE
    room = band(NOISE.standard_normal((count, 2)), 45.0, dark, 1) * np.exp(-at / 0.72)[:, None]
    room *= np.minimum(at / 0.018, 1.0)[:, None]
    room /= np.sqrt((room**2).sum(0))

    size = len(sound) + count

    return np.fft.irfft(np.fft.rfft(sound, size, 0) * np.fft.rfft(room, size, 0), size, 0)[
        : len(sound)
    ]


def ring(pitch, life, seconds, bright=1.0):
    """The steel of the blade, struck: the notes of a bar that hangs free, the high ones gone first, each a hair apart
    in the two ears."""
    at = np.arange(int(seconds * RATE)) / RATE
    song = np.zeros((len(at), 2))

    for step, size in ((1.0, 0.7), (2.756, 1.0), (5.404, 0.8 * bright), (8.933, 0.55 * bright), (13.34, 0.3 * bright)):
        for side, off in enumerate((0.9985, 1.0015)):
            if pitch * step < 15000.0:
                song[:, side] += (
                    size * np.sin(2 * np.pi * pitch * step * off * at + step) * np.exp(-at / life * step**0.6)
                )

    tick = band(NOISE.standard_normal((len(at), 2)), 2600.0, 13000.0) * np.exp(-at / 0.004)[:, None]
    song += tick / np.abs(tick).max() * 1.6 * bright

    return song / np.abs(song).max()


def held(song, lift):
    """Made louder with nothing torn: where it would go over the ceiling it is turned down ahead of time."""
    block = 16
    loud = np.abs(song).max(1) * lift
    count = -(-len(loud) // block)
    tops = np.pad(loud, (0, count * block - len(loud))).reshape(count, block).max(1)
    wide = np.lib.stride_tricks.sliding_window_view(np.pad(tops, 12, mode="edge"), 25).max(1)
    want = 1.0 / np.maximum(wide, 1.0)
    gain, now, back = np.empty(count), 1.0, 1.0 - np.exp(-block / RATE / 0.09)

    for index, most in enumerate(want):
        now = min(most, now + (1.0 - now) * back)
        gain[index] = now

    soft = np.hanning(15)[1:-1]
    gain = np.convolve(np.pad(gain, 6, mode="edge"), soft / soft.sum(), "valid")

    return song * lift * np.interp(np.arange(len(song)) / block, np.arange(count), gain)[:, None]


class Samples:
    """The instruments, all slower than they were played."""

    def __init__(self, samples):
        metal = f"{samples}/vsco/VSCO 1 Percussion/varMetal"
        giant = f"{samples}/vsco/VSCO 1 Percussion/drums/other/ethnic/giant"
        drum = f"{samples}/vcsl/Membranophones/Struck Membranophones/Bass Drum 2"
        horn = f"{samples}/vcsl/Aerophones/Lip Aerophones/Didgeridoo"
        brass = f"{samples}/vsco/Brass"
        self.choir = f"{samples}/choir.sf3"
        self.war = [read(path, 1.5) for path in sorted(glob.glob(giant + "/mallet/*hit_ff_*.wav"))[:2]]
        self.boom = read(drum + "/bassdrum_hit_ff.wav", 1.25)
        self.gong = read(metal + "/Gong/gong_hit_fff.wav", 1.7)
        self.hard = read(metal + "/Gong/gong_hit_ff_hard.wav", 1.25)
        self.crash = read(metal + "/Cymbals/clash/crash_hit_fff_loose.wav", 1.6)
        self.scrape = read(metal + "/Gong/gong_scrape_1.wav", 2.0)
        self.tear = read(metal + "/Cymbals/susp/susp_FX_scrape_rapid.wav", 1.7)
        self.bark = read(horn + "/Didgeridoo1_BarkDown2_Main.wav", 1.9)
        self.beast = read(horn + "/Didgeridoo1_Sus3_Main.wav", 1.7)
        self.rub = read(drum + "/bassdrum_rub10.wav", 1.6)
        self.low = [
            read(f"{brass}/Tenor Trombone/sus/tenortbn_sus_{note}_v{n}_1.wav", 2.0)
            for note, n in (("A#0", 2), ("F1", 3), ("A#1", 3))
        ]

    def sing(self, notes, seconds, soft=False):
        """A choir on one chord. Loud, it is torn a little, as men who shout it."""
        beats = round(seconds * 960)
        on = b"".join(bytes([0, 0x90, note, 70 if soft else 127]) for note in notes)
        long = bytes([0x80 | beats >> 7 & 127, beats & 127])
        off = long + b"".join((b"" if i == 0 else b"\0") + bytes([0x80, n, 0]) for i, n in enumerate(notes))
        track = bytes([0, 0xC0, 52]) + on + off + bytes([0x8F, 0, 0xFF, 0x2F, 0])
        score = b"MThd" + struct.pack(">IHHH", 6, 0, 1, 480) + b"MTrk" + struct.pack(">I", len(track))

        with tempfile.TemporaryDirectory() as folder:
            tune, song = os.path.join(folder, "a.mid"), os.path.join(folder, "a.wav")

            with open(tune, "wb") as file:
                file.write(score + track)

            subprocess.run(
                ["fluidsynth", "-ni", "-g", "0.6", "-r", str(RATE), "-F", song, self.choir, tune],
                capture_output=True,
                check=True,
            )
            voices = read(song)

        if soft:
            return band(voices, 40.0, 900.0)

        return band(torn(voices, 2.2), 60.0, 5200.0)


def main(samples, out):
    kit = Samples(samples)
    war, boom, gong, hard, crash = kit.war, kit.boom, kit.gong, kit.hard, kit.crash
    scrape, tear, bark, beast, rub, low = kit.scrape, kit.tear, kit.bark, kit.beast, kit.rub, kit.low
    song = np.zeros((int(WHOLE * RATE), 2))
    wet = np.zeros_like(song)

    def put(sound, at, size, echo=0.3, ends_at=None):
        start = round(at * RATE) if ends_at is None else round(ends_at * RATE) - len(sound)
        sound = sound[max(-start, 0) :]
        start = max(start, 0)
        sound = sound[: len(song) - start] * size
        song[start : start + len(sound)] += sound
        wet[start : start + len(sound)] += sound * echo

    # He raises his hands: the first toll.
    put(shape(band(gong, 60.0, 3200.0), [(0, 1), (1.2, 0.6), (1.8, 0)]), 0.0, 0.75, 0.6)
    put(torn(band(war[0], 45.0), 2.0), 0.0, 0.5, 0.4)
    put(fall(1.0, 84.0, 40.0, 9.0, 0.25), 0.0, 0.26, 0.1)

    # It gathers: the beast under the ground, louder and louder, and the air drawn into his hands.
    growing = [(0, 0), (0.12, 0.3), (0.58, 0.75), (1.3, 1.0), (1.36, 0)]
    put(shape(torn(band(beast, 70.0, 1800.0), 6.0), growing), 0.42, 0.46, 0.35)
    put(shape(torn(band(rub, 70.0, 2400.0), 5.0), growing), 0.42, 0.34, 0.4)
    drawn = crash[: int(1.55 * RATE)][::-1]
    put(shape(band(drawn, 160.0, 5200.0), [(0, 0), (1.0, 0.35), (1.55, 1)]), 0, 0.7, 0.3, 1.76)
    put(shape(flames(1.36, 90.0, 3200.0), growing), 0.42, 0.95, 0.2)
    put(shape(kit.sing((26, 38, 39), 1.36), growing), 0.42, 0.5, 0.6)

    # The hands part and the fire is torn out of them.
    put(shape(torn(bark, 3.5), [(0, 0), (0.02, 1), (0.6, 0.7), (0.8, 0)]), PARTED, 0.34, 0.5)
    put(shape(band(torn(scrape, 3.0), 120.0, 4200.0), [(0, 0.3), (0.6, 1), (0.78, 0)]), PARTED, 0.42)
    put(shape(band(tear, 250.0, 6500.0), [(0, 0.2), (0.7, 1), (0.77, 0)]), PARTED, 0.36)
    put(war[1], PARTED, 0.4, 0.4)

    # The steel shows between his hands.
    put(ring(587.3, 0.5, 0.9), PARTED, 0.3, 0.5)

    # A breath of nothing, and the blow: all that came before is under it.
    hush = np.full(len(song), 0.62)
    first, last = round((BORN - 0.05) * RATE), round(BORN * RATE)
    hush[first:last] = np.linspace(0.62, 0.04, last - first)
    song *= hush[:, None]
    wet *= hush[:, None]
    put(ring(293.7, 2.0, 4.0), BORN, 0.95, 0.5)
    put(ring(440.0, 1.4, 3.0), BORN + 0.09, 0.5, 0.5)
    put(fall(4.4, 170.0, 32.0, 5.0, 0.8), BORN, 0.85, 0.12)
    put(torn(band(boom, 45.0), 1.4), BORN, 0.6, 0.5)
    put(torn(band(war[0], 60.0), 1.5), BORN, 0.7, 0.4)
    put(war[1], BORN + 0.012, 0.5, 0.5)
    put(band(gong, 90.0), BORN, 0.6, 0.5)
    put(band(hard, 110.0, 7000.0), BORN, 0.85, 0.5)
    put(shape(crash, [(0, 1), (2.0, 0.3), (3.0, 0)]), BORN, 0.85, 0.4)
    blaze = [(0, 0), (0.03, 1), (0.5, 0.5), (1.6, 0.16), (3.0, 0)]
    put(shape(flames(3.0, 160.0, 4200.0), blaze), BORN, 0.7, 0.3)

    # Its voice: the lowest brass, played until it tears, and a choir that will not resolve.
    for part, size in zip(low, (0.7, 0.7, 0.5)):
        voice = shape(torn(part, 2.2), [(0, 0), (0.05, 1), (1.2, 0.8), (3.6, 0)])
        put(band(voice, 60.0, 4200.0), BORN, size, 0.5)

    put(kit.sing((38, 45, 50, 51, 56, 62, 63), 4.2), BORN, 1.1, 0.8)

    song += cave(wet) * 0.8
    song = band(song, 32.0)
    song = held(song / np.percentile(np.abs(song), 99.9), 1.08)
    song = shape(song, [(0, 1), (WHOLE - 1.6, 1), (WHOLE - 0.02, 0)])
    song *= PEAK / np.abs(song).max()
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-"]
        + ["-ar", "44100", "-c:a", "pcm_s16le", out],
        input=song.astype(np.float32).tobytes(),
        check=True,
    )


if __name__ == "__main__":
    main(*sys.argv[1:3])
