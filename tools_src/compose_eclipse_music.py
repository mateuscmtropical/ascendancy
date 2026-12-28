#!/usr/bin/env python3
"""Composes the theme of Eclipse, the sword of black fire: a requiem, divine and the end of the world.

Original score in D minor, 6/4 at 72 beats a minute, played by recorded instruments: strings, brass,
timpani, bass drum, gong and cymbals of VSCO 2 Community Edition and the pipe organ and tubular
bells of VCSL (both CC0), and the choirs of the MuseScore General and Fluid R3 soundfonts (MIT).
The drawing of the sword is the pickup; the world breaks at HIT, and from there it goes round.

    python3 tools_src/compose_eclipse_music.py SAMPLES OUT.wav

SAMPLES holds the clones vsco/ and vcsl/; fluidsynth and the two soundfonts are installed. Prints
where the loop starts (s), for the import settings of the .ogg.
"""

import glob
import os
import re
import subprocess
import sys

import librosa
import mido
import numpy as np
import soundfile
from scipy import signal

RATE = 44100
BEAT = 60 / 72
BAR = 6 * BEAT
HIT = 1.6
FONTS = [
    "/usr/share/sounds/sf3/MuseScore_General_Full.sf3",
    "/usr/share/sounds/sf2/FluidR3_GM.sf2",
]
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
D, EB, E, F, G, AB, A, BB, B, C, CS, DB = 2, 3, 4, 5, 7, 8, 9, 10, 11, 0, 1, 1
# Each bar: chords (root, notes, beats), the melody (pitch, beats) and how loud it is (0..1).
SCORE = [
    # The theme: a fifth thrown up, and the sigh of a semitone down.
    ([(D, (D, F, A), 6)], [(74, 3), (81, 3)], 1.0),
    ([(BB, (BB, D, F), 6)], [(82, 4), (81, 2)], 0.95),
    ([(EB, (EB, G, BB), 6)], [(79, 3), (77, 1), (75, 2)], 0.9),
    ([(A, (A, D, E), 3), (A, (A, CS, E), 3)], [(74, 3), (73, 3)], 0.92),
    ([(D, (D, F, A), 6)], [(74, 2), (77, 2), (81, 2)], 0.95),
    ([(F, (F, A, C), 6)], [(84, 4), (81, 2)], 1.0),
    ([(BB, (BB, D, F), 6)], [(82, 2), (81, 2), (77, 2)], 0.95),
    ([(G, (G, BB, D), 3), (A, (A, CS, E, G), 3)], [(79, 3), (76, 3)], 0.95),
    # The sky opens: the high voices alone, over the organ and the bells.
    ([(BB, (BB, D, F), 6)], [(77, 3), (74, 3)], 0.42),
    ([(BB, (BB, DB, F), 6)], [(77, 3), (73, 3)], 0.4),
    ([(D, (D, F, A), 6)], [(77, 2), (76, 2), (74, 2)], 0.42),
    ([(EB, (EB, G, BB), 6)], [(75, 3), (79, 3)], 0.46),
    ([(BB, (BB, D, F), 6)], [(77, 3), (82, 3)], 0.54),
    ([(C, (C, E, G), 6)], [(79, 3), (76, 3)], 0.6),
    ([(G, (G, BB, D), 6)], [(74, 2), (79, 2), (82, 2)], 0.72),
    ([(A, (A, D, E), 3), (A, (A, CS, E, G), 3)], [(81, 3), (82, 1), (81, 1), (79, 1)], 0.85),
    # The end of the world.
    ([(D, (D, F, A), 6)], [(74, 3), (81, 3)], 1.0),
    ([(BB, (BB, D, F), 6)], [(82, 4), (81, 2)], 1.0),
    ([(EB, (EB, G, BB), 6)], [(82, 2), (79, 2), (75, 2)], 1.0),
    ([(F, (F, A, D), 3), (A, (A, CS, E), 3)], [(77, 3), (76, 3)], 1.0),
    ([(BB, (BB, D, F), 6)], [(86, 4), (84, 2)], 1.0),
    ([(F, (F, A, C), 6)], [(84, 3), (81, 3)], 1.0),
    ([(G, (G, BB, D), 3), (EB, (EB, G, BB), 3)], [(82, 3), (79, 3)], 1.0),
    ([(A, (A, D, E), 3), (A, (A, CS, E, G), 3)], [(81, 3), (79, 1), (76, 2)], 1.0),
]
QUIET = range(8, 14)
LOOP = len(SCORE) * BAR
# The low strings run in quavers over the root: steps up from it, one for each half beat.
RUN = (0, 0, 12, 0, 7, 0, 12, 0, 0, 7, 12, 7)


class Instrument:
    """A folder of notes: each one is played from the nearest recorded, tuned by ear."""

    def __init__(self, folder, loud, named=False):
        self.notes = {}

        for path in sorted(glob.glob(os.path.join(folder, "*.wav"))):
            name = os.path.basename(path)
            found = re.search(r"_([A-G])(#?)(-?\d)(_|\.)", name)

            if found is None:
                continue

            layer = int((re.search(r"_v(\d)", name) or [0, 1])[1])
            sound, rate = soundfile.read(path, always_2d=True)
            sound = sound[:, :2] if sound.shape[1] > 1 else np.repeat(sound, 2, 1)

            if rate != RATE:
                sound = signal.resample_poly(sound, RATE, rate)

            start = np.argmax(np.abs(sound).max(1) > 0.06 * np.abs(sound).max())
            sound = sound[max(start - 260, 0) :]
            chroma = NAMES[found[1]] + (found[2] == "#")
            # A bell has no one pitch to be heard, but its names are right.
            pitch = chroma + 12 * (int(found[3]) + 2) if named else self.heard(sound, chroma)
            self.notes.setdefault(pitch, []).append((layer, sound))

        self.loud = loud

    @staticmethod
    def heard(sound, chroma=None):
        """The octave written in the names is not to be trusted: the pitch is."""
        middle = sound[RATE // 4 : RATE // 4 + RATE].mean(1)
        track = librosa.yin(middle.astype("f4"), fmin=30, fmax=2100, sr=RATE, frame_length=4096)
        pitch = librosa.hz_to_midi(np.median(track))

        if chroma is None:
            return float(pitch)

        return int(chroma + 12 * round((pitch - chroma) / 12))

    def play(self, pitch, seconds, force, release=0.35, attack=0.0):
        nearest = min(self.notes, key=lambda note: abs(note - pitch) + 0.1 * (note > pitch))
        takes = sorted(self.notes[nearest], key=lambda take: take[0])
        wanted = min(int(force * len(takes)), len(takes) - 1)
        sound = takes[wanted][1]
        ratio = 2 ** ((pitch - nearest) / 12)
        length = int((seconds + release) * RATE)
        place = np.arange(length) * ratio
        end = len(sound) - 1

        # Longer than what was recorded: round and round its middle.
        if place[-1] > end * 0.92:
            low, high = end * 0.35, end * 0.85
            back = np.abs((place - low) % (2 * (high - low)) - (high - low))
            place = np.where(place < high, place, high - ((high - low) - back))

        grid = np.arange(len(sound))
        out = np.stack([np.interp(place, grid, sound[:, side]) for side in range(2)], 1)
        out /= np.abs(sound).max() + 1e-9
        shape = np.ones(length)
        shape[int(seconds * RATE) :] *= np.linspace(1, 0, length - int(seconds * RATE)) ** 1.6

        if attack > 0:
            rise = int(attack * RATE)
            shape[:rise] *= np.linspace(0, 1, rise)[: len(shape[:rise])] ** 1.2

        return out * shape[:, None] * self.loud * (0.35 + 0.65 * force)


def one_shot(pattern, take=0):
    paths = sorted(glob.glob(pattern))
    sound, rate = soundfile.read(paths[min(take, len(paths) - 1)], always_2d=True)
    sound = sound[:, :2] if sound.shape[1] > 1 else np.repeat(sound, 2, 1)

    if rate != RATE:
        sound = signal.resample_poly(sound, RATE, rate)

    return sound / np.abs(sound).max()


def lay(track, sound, at, gain=1.0, pan=0.0):
    start = int(at * RATE)
    sound = sound[-start:] if start < 0 else sound
    start = max(start, 0)
    end = min(start + len(sound), len(track))
    sides = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * 1.414
    track[start:end] += sound[: end - start] * gain * sides


def bars():
    """Every bar of the piece twice over, with its time."""
    for turn in range(2):
        for index, (chords, melody, force) in enumerate(SCORE):
            yield index, HIT + turn * LOOP + index * BAR, chords, melody, force


def inner_voices():
    """The alto and the tenor of each chord, moving as little as they can under the melody."""
    alto, tenor = 69, 62
    voiced = []

    for _, start, chords, melody, force in bars():
        at = start

        for root, notes, beats in chords:
            over = min(pitch for pitch, _ in melody)
            tones = [p for p in range(50, over) if p % 12 in notes]
            pairs = [(a, t) for a in tones for t in tones if 2 < a - t < 13 and a > 60]
            low = [p for p in range(38, 50) if p % 12 == root][0]
            alto, tenor = min(
                pairs,
                key=lambda pair: abs(pair[0] - alto)
                + abs(pair[1] - tenor)
                + 6 * ((pair[0] % 12) == (pair[1] % 12))
                + 3 * (len({pair[0] % 12, pair[1] % 12, root}) < 3),
            )
            voiced.append((at, beats * BEAT, low, tenor, alto, force))
            at += beats * BEAT

    return voiced


def choir(path, voices, seconds):
    """voices: for each voice, its program, its place and its notes (start, length, pitch, force)."""
    total = np.zeros((int(seconds * RATE), 2))

    for font in FONTS:
        for cents, late, gain in ((0, 0.0, 1.0), (-9, 0.021, 0.8), (8, 0.034, 0.8)):
            song = mido.MidiFile(ticks_per_beat=960)
            track = mido.MidiTrack()
            song.tracks.append(track)
            track.append(mido.MetaMessage("set_tempo", tempo=1000000))
            events = []

            for channel, (program, pan, notes) in enumerate(voices):
                track.append(mido.Message("program_change", channel=channel, program=program))
                track.append(mido.Message("control_change", channel=channel, control=10, value=pan))
                track.append(
                    mido.Message("pitchwheel", channel=channel, pitch=int(cents / 200 * 8192))
                )

                for start, length, pitch, force in notes:
                    # Each note swells a little and gives way to the next.
                    for part in range(7):
                        swell = 0.8 + 0.2 * np.sin(np.pi * min(part / 5, 1.0) * 0.8 + 0.2)
                        value = int(127 * min(force * swell, 1.0))
                        spot = start + late + length * part / 7
                        events.append(
                            (spot, 1, mido.Message("control_change", channel=channel, control=11, value=value))
                        )

                    events.append(
                        (start + late, 2, mido.Message("note_on", channel=channel, note=pitch, velocity=100))
                    )
                    events.append(
                        (start + late + length * 1.02, 0, mido.Message("note_off", channel=channel, note=pitch))
                    )

            clock = 0

            for spot, _, message in sorted(events, key=lambda event: event[:2]):
                tick = int(spot * 960)
                message.time = max(tick - clock, 0)
                clock = max(tick, clock)
                track.append(message)

            song.save(path + ".mid")
            subprocess.run(
                ["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", "0.6", "-r", str(RATE)]
                + ["-F", path + ".wav", font, path + ".mid"],
                check=True,
            )
            sound, _ = soundfile.read(path + ".wav", always_2d=True)
            lay(total, sound, 0.0, gain)

    return total / np.abs(total).max()


def cathedral(seconds=4.6, seed=7):
    """The room: a few early walls and a long tail whose highs die first."""
    rng = np.random.default_rng(seed)
    count = int(seconds * RATE)
    time = np.arange(count) / RATE
    room = np.zeros((count, 2))

    for low, high, dies in ((60, 300, 4.2), (300, 1500, 3.8), (1500, 4500, 2.6), (4500, 11000, 1.3)):
        band = signal.butter(2, (low, high), "band", fs=RATE, output="sos")
        noise = signal.sosfilt(band, rng.normal(size=(count, 2)), axis=0)
        room += noise * np.exp(-6.9 * time / dies)[:, None]

    room *= np.minimum(time / 0.05, 1)[:, None] ** 0.7

    for wall in range(14):
        spot = int(rng.uniform(0.012, 0.09) * RATE)
        room[spot, wall % 2] += rng.choice((-1, 1)) * 9 * (1 - spot / RATE * 6)

    return room / np.sqrt((room**2).sum(0))


def compose(samples):
    vsco, vcsl = os.path.join(samples, "vsco"), os.path.join(samples, "vcsl")
    idiophones = os.path.join(vcsl, "Idiophones/Struck Idiophones")
    organs = os.path.join(vcsl, "Aerophones/Edge-blown Aerophones/Pipe Organ")
    metal = os.path.join(vsco, "VSCO 1 Percussion/varMetal")
    seconds = HIT + 2 * LOOP + 6
    near, far = (np.zeros((int(seconds * RATE), 2)) for _ in range(2))
    voiced = inner_voices()
    melody = []

    for index, start, _, notes, force in bars():
        at = start

        for pitch, beats in notes:
            melody.append((at, beats * BEAT, pitch, force, index))
            at += beats * BEAT

    violins = Instrument(vsco + "/Strings/Violin Section/susVib", 0.34)
    violas = Instrument(vsco + "/Strings/Viola Section/susvib", 0.28)
    cellos = Instrument(vsco + "/Strings/Cello Section/susvib", 0.34)
    shiver = Instrument(vsco + "/Strings/Violin Section/Trem", 0.2)
    basses = Instrument(vsco + "/Strings/Solo Contrabass/SusVib", 0.4)
    short = Instrument(vsco + "/Strings/Cello Section/spic", 0.4)
    short_low = Instrument(vsco + "/Strings/Solo Contrabass/Spic", 0.34)
    horns = Instrument(vsco + "/Brass/F Horn/sus", 0.36)
    trombones = Instrument(vsco + "/Brass/Tenor Trombone/sus", 0.32)
    trumpets = Instrument(vsco + "/Brass/Trumpet/sus", 0.22)
    tuba = Instrument(vsco + "/Brass/Tuba/sus", 0.4)
    organ = Instrument(organs + "/Loud", 0.12)
    pedal = Instrument(organs + "/Loud Pedal", 0.34)
    bells = Instrument(idiophones + "/Tubular Bells 1", 0.42, True)
    print("notas", {k: sorted(v.notes) for k, v in locals().items() if isinstance(v, Instrument)})

    for at, length, pitch, force, index in melody:
        quiet = index in QUIET
        lay(far, violins.play(pitch, length, force, 0.5, 0.12), at - 0.05, 0.9, -0.45)

        if not quiet:
            lay(far, violins.play(pitch - 12, length, force, 0.5, 0.1), at - 0.04, 0.6, -0.3)
            lay(far, horns.play(pitch - 12, length, force, 0.4, 0.05), at - 0.02, 0.95, 0.25)
        else:
            lay(far, shiver.play(pitch + 12 if pitch < 78 else pitch, length, 0.3, 0.6, 0.3), at, 0.6, -0.5)

        if index >= 16 or index in (5,):
            lay(far, trumpets.play(pitch if pitch < 83 else pitch - 12, length, force, 0.35, 0.04), at, 0.9, 0.1)

    for at, length, low, tenor, alto, force in voiced:
        quiet = force < 0.65
        lay(far, violas.play(alto, length, force, 0.5, 0.12), at - 0.05, 0.9, 0.15)
        lay(far, cellos.play(tenor, length, force, 0.5, 0.12), at - 0.05, 0.9, 0.4)
        lay(far, basses.play(low - 12 if low > 40 else low, length, force, 0.5, 0.1), at - 0.04, 0.9, 0.5)
        lay(far, pedal.play(low - 12 if low > 38 else low, length, 0.8, 0.4, 0.05), at, 0.65 if quiet else 0.9)

        for tone in (low + 12, tenor, alto):
            lay(far, organ.play(tone, length, 0.8, 0.4, 0.06), at, 0.8 if quiet else 0.6)

        if not quiet:
            lay(far, trombones.play(tenor, length, force, 0.35, 0.03), at, 0.9, 0.35)
            lay(far, trombones.play(low + 12, length, force, 0.35, 0.03), at, 0.8, 0.45)
            lay(far, horns.play(alto, length, force, 0.4, 0.05), at, 0.7, -0.1)
            lay(far, tuba.play(low, length, force, 0.35, 0.03), at, 0.9, 0.3)

            for step in range(round(length / BEAT * 2)):
                hard = force * (1.0 if step % 3 == 0 else 0.6)
                tone = low + RUN[step % 12]
                lay(near, short.play(tone + 12 if tone < 36 else tone, 0.22, hard, 0.12), at + step * BEAT / 2, 0.75, 0.3)

                if step % 3 == 0:
                    lay(near, short_low.play(low - 12 if low > 40 else low, 0.25, hard, 0.15), at + step * BEAT / 2, 0.8, 0.45)

    drums = [one_shot(os.path.join(vsco, "Percussion/Timpani", f"Timpani{n}_Hit_v3_rr1*.wav")) for n in (1, 2, 3, 4, 5)]
    tuned = [Instrument.heard(drum) for drum in drums]
    boom = one_shot(vcsl + "/Membranophones/Struck Membranophones/Bass Drum 2/bassdrum_hit_ff.wav")
    gong = one_shot(metal + "/Gong/gong_hit_fff.wav")
    crash = one_shot(metal + "/Cymbals/clash/crash_hit_fff_loose.wav")
    roll = one_shot(vsco + "/Percussion/Timpani/Rolls/Timpani1_Roll_v5_rr1*.wav")
    swell = one_shot(metal + "/Cymbals/susp/susp_hit_softmall_roll2_cresc.wav")
    swell = swell[: np.argmax(np.abs(swell).max(1)) + 2000]
    print("timpanos", tuned)

    def beat(at, root, force):
        """The timpani on the root, bent from the drum that is nearest."""
        wanted = min((36 + (root - 36) % 12 + o for o in (0, 12)), key=lambda p: min(abs(p - t) for t in tuned))
        which = int(np.argmin([abs(wanted - pitch) for pitch in tuned]))
        ratio = 2 ** ((wanted - tuned[which]) / 12)
        drum = drums[which]
        place = np.arange(int(len(drum) / ratio) - 1) * ratio
        bent = np.stack([np.interp(place, np.arange(len(drum)), drum[:, s]) for s in range(2)], 1)
        lay(far, bent, at, 0.62 * force, -0.15)

    for index, start, chords, _, force in bars():
        root = chords[0][0]

        if index in (0, 16):
            lay(far, gong, start, 0.75)
            lay(near, crash, start, 0.4, 0.2)

        if index in (4, 20):
            lay(near, crash, start, 0.28, 0.2)

        if index not in QUIET:
            for spot, hard in ((0, 1.0), (2.5, 0.45), (3, 0.8), (5, 0.4), (5.5, 0.55)):
                beat(start + spot * BEAT, chords[-1][0] if spot >= 3 else root, hard * force)

            lay(near, boom, start, 0.85 * force)
            lay(near, boom, start + 3 * BEAT, 0.5 * force)

        if index % 2 == 0 or index in QUIET:
            bell = 62 if root in (D, BB, G) else 60 + (EB if root == EB else 0) + (9 if root in (A, F) else 0)
            lay(far, bells.play(bell, 4.4, 0.9, 1.2), start, 0.62 if index in QUIET else 0.9, -0.2)

        if index in (3, 7, 15, 19, 23):
            lay(far, swell, start + BAR - len(swell) / RATE, 0.4 if index != 15 else 0.6, -0.1)

        if index in (15, 23):
            rolled = roll[: int(3 * BEAT * RATE)] * np.linspace(0.1, 1, int(3 * BEAT * RATE))[: len(roll), None] ** 1.5
            lay(far, rolled, start + 3 * BEAT, 0.6)

    # The pickup: the hands come together, and the breath before it breaks.
    lay(far, bells.play(50 if 50 in bells.notes else 62, 2.4, 0.9, 1.0), 0.0, 0.8)
    lay(far, swell[-int(HIT * RATE) :], 0.0, 0.7)
    lay(far, roll[: int(HIT * RATE)] * np.linspace(0, 1, int(HIT * RATE))[: len(roll), None] ** 2, 0.0, 0.7)
    lay(far, pedal.play(38, HIT, 0.8, 0.2, 0.5), 0.0, 0.9)
    lay(far, shiver.play(81, HIT - 0.1, 0.6, 0.1, 1.0), 0.0, 0.7, -0.4)
    lay(near, boom, HIT, 0.5)

    hush = [(0.05, HIT - 0.12, pitch, 0.7) for pitch in (62, 69, 74)]
    sopranos = [(a, n, p if p < 85 else p - 12, 0.55 + 0.45 * f) for a, n, p, f, _ in melody]
    altos = [(a, n, alto, 0.5 + 0.45 * f) for a, n, _, _, alto, f in voiced]
    tenors = [(a, n, tenor, 0.25 + 0.7 * f) for a, n, _, tenor, _, f in voiced if f > 0.5]
    lows = [(a, n, low if low > 40 else low + 12, 0.25 + 0.7 * f) for a, n, low, _, _, f in voiced if f > 0.5]
    path = os.path.join(samples, "coro")
    voices = choir(
        path,
        [(52, 44, sopranos + hush), (52, 60, altos), (52, 80, tenors), (52, 90, lows), (53, 54, sopranos)],
        seconds,
    )
    # Voices have air over them and no mud under them.
    voices = signal.sosfilt(signal.butter(2, 130, "high", fs=RATE, output="sos"), voices, axis=0)
    far += voices / np.abs(voices).max() * 1.9

    return near, far


def finish(near, far):
    room = cathedral()
    wet = np.stack([signal.fftconvolve(far[:, s] + 0.35 * near[:, s], room[:, s])[: len(far)] for s in range(2)], 1)
    wet *= np.sqrt((far**2).mean() / (wet**2).mean())
    mix = near + 0.72 * far + 0.62 * wet
    mix = signal.sosfilt(signal.butter(2, 34, "high", fs=RATE, output="sos"), mix, axis=0)
    mix /= np.percentile(np.abs(mix), 99.7)
    mix = np.tanh(mix * 0.8) / np.tanh(1.25)

    # As loud as the other themes of the game.
    return mix * 0.62 / np.abs(mix).max()


if __name__ == "__main__":
    mix = finish(*compose(sys.argv[1]))
    # The loop is cut a bar in, when the room rings the same on every turn.
    enter, leave = (int((HIT + BAR + turn * LOOP) * RATE) for turn in range(2))
    blend = int(0.08 * RATE)
    song = mix[:leave].copy()
    share = np.linspace(0, 1, blend)[:, None]
    song[-blend:] = song[-blend:] * (1 - share) + mix[enter - blend : enter] * share
    song[:200] *= np.linspace(0, 1, 200)[:, None]
    soundfile.write(sys.argv[2], song, RATE, subtype="PCM_16")
    print("volta em", round(enter / RATE, 4), "dura", round(len(song) / RATE, 2))
