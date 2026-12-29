#!/usr/bin/env python3
"""Composes the theme of Eclipse, the sword of black fire: a sentence being carried out.

Original score in D minor, 4/4 at 80 beats a minute: men of a choir chant a line that turns round
its own semitone and never comes home, over a pulse that does not stop; chords a third apart with no
key between them; a pit where one woman mourns over a bass that goes down by semitones; and the end.
Everything is played by recordings: the voices are the singers of VocalSet (CC BY 4.0), note by note,
several to a part; the strings, brass and drums are VSCO 2 Community Edition and the pipe organ and
the bells VCSL (both CC0).

    python3 tools_src/compose_eclipse_music.py notes SAMPLES    (once: finds each sung note)
    python3 tools_src/compose_eclipse_music.py play SAMPLES OUT.wav

SAMPLES holds the clones vsco/ and vcsl/ and VocalSet's FULL/ in voz/. The drawing of the sword is the
pickup; the world breaks at HIT, and from there it goes round. Prints where the loop starts (s).
"""

import collections
import concurrent.futures
import glob
import os
import re
import sys

import librosa
import numpy as np
import soundfile
from scipy import signal

RATE = 44100
BEAT = 60 / 80
BAR = 4 * BEAT
HIT = 1.6
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
RNG = np.random.default_rng(66)
# The chant of the men, a bar each: (pitch, beats). It is doubled an octave and a fifth over.
CHANT = [
    [(50, 1), (50, 1), (51, 2)],
    [(50, 2), (49, 2)],
    [(50, 1), (53, 1), (56, 2)],
    [(55, 1), (53, 1), (51, 2)],
    [(50, 1), (50, 1), (51, 2)],
    [(58, 2), (57, 2)],
    [(56, 1), (55, 1), (54, 2)],
    [(51, 2), (49, 2)],
]
# Chords as (bass, the voices from the tenors up) and what the women sing over them.
DOOM = [
    ((38, (57, 62, 65)), [(74, 4)]),
    ((37, (58, 61, 65)), [(73, 2), (77, 2)]),
    ((37, (57, 61, 66)), [(78, 4)]),
    ((38, (58, 61, 64)), [(76, 2), (79, 2)]),
    ((39, (58, 63, 66)), [(82, 4)]),
    ((35, (59, 62, 66)), [(78, 2), (74, 2)]),
    ((34, (58, 62, 67)), [(79, 2), (82, 2)]),
    ((33, (58, 61, 67)), [(81, 2), (82, 2)]),
]
# The pit: the bass goes down and one woman mourns.
LAMENT = [38, 37, 36, 35, 34, 33, 32, 33]
MOURNING = [
    [(0, 75, 3), (3, 74, 1)],
    [(0, 74, 2.5)],
    [(1, 72, 1), (2, 75, 2)],
    [(0, 74, 4)],
    [(0, 77, 2), (2, 76, 2)],
    [(0, 73, 3)],
    [(0, 72, 1), (1, 75, 1), (2, 80, 2)],
    [(0, 79, 2), (2, 82, 2)],
]
END = [
    ((38, (57, 62, 65)), [(81, 4)]),
    ((38, (58, 63, 67)), [(82, 4)]),
    ((38, (57, 62, 65)), [(81, 2), (77, 2)]),
    ((38, (59, 62, 68)), [(80, 4)]),
    ((37, (58, 61, 65)), [(82, 2), (77, 2)]),
    ((37, (57, 61, 66)), [(78, 4)]),
    ((36, (57, 60, 66)), [(81, 2), (78, 2)]),
    ((33, (58, 61, 67)), [(79, 2), (82, 2)]),
    ((38, (57, 62, 65)), [(86, 4)]),
    ((32, (59, 63, 68)), [(83, 2), (80, 2)]),
    ((39, (58, 63, 66)), [(82, 4)]),
    ((33, (58, 61, 63)), [(81, 2), (82, 2)]),
]
SECTIONS = [("chant", 8), ("doom", 8), ("pit", 8), ("end", 12)]
LOOP = sum(count for _, count in SECTIONS) * BAR
# The low strings gallop on the bass and rub against its semitones: (sixteenth, steps from it).
GALLOP = [(0, 0), (2, 0), (3, 0), (4, 0), (6, 0), (7, 0), (8, 0), (10, 0), (11, 0), (12, 1), (14, 0), (15, -1)]
VOWELS = "oaoaeoaou"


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


def sung_notes(path):
    """The steady notes of one recording: (singer, vowel, pitch, sound)."""
    name = os.path.basename(path)
    vowel = re.search(r"_([aeiou])\.wav$", name)

    if vowel is None:
        return []

    sound, rate = soundfile.read(path, always_2d=True)
    sound = sound.mean(1).astype("f4")
    sound = sound if rate == RATE else librosa.resample(sound, orig_sr=rate, target_sr=RATE)
    singer = name.split("_")[0]
    low, high = (60, 520) if singer[0] == "m" else (130, 1200)
    hop = 512
    heard = librosa.pyin(sound, fmin=low, fmax=high, sr=RATE, frame_length=2048, hop_length=hop)[0]
    level = librosa.feature.rms(y=sound, frame_length=2048, hop_length=hop)[0][: len(heard)]
    sings = ~np.isnan(heard) & (level > 0.15 * level.max())
    pitch = librosa.hz_to_midi(np.where(np.isnan(heard), 1, heard))
    calm = np.full(len(pitch), np.nan)

    for at in np.flatnonzero(sings):
        near = slice(max(at - 8, 0), at + 9)
        calm[at] = np.median(pitch[near][sings[near]])

    notes = []
    first = 0

    while first < len(calm):
        last = first

        if np.isnan(calm[first]):
            first += 1
            continue

        while last + 1 < len(calm) and abs(calm[last + 1] - np.median(calm[first : last + 1])) < 0.45:
            last += 1

        inner = pitch[first + 4 : last - 2]

        if (last - first) * hop > 0.55 * RATE and np.std(inner) < 0.8:
            piece = sound[max(first - 3, 0) * hop : last * hop]
            notes.append((singer, vowel[1], float(np.median(inner)), piece / np.sqrt((piece**2).mean())))

        first = last + 1

    return notes


def find_notes(samples):
    folders = ("long_tones/forte", "arpeggios/slow_forte", "scales/slow_forte", "arpeggios/belt")
    paths = [p for f in folders for p in glob.glob(f"{samples}/voz/FULL/*/{f}/*.wav")]
    found = []

    with concurrent.futures.ProcessPoolExecutor() as workers:
        for notes in workers.map(sung_notes, paths, chunksize=4):
            found += notes

    np.savez(
        samples + "/bank.npz",
        who=[note[0] for note in found],
        vow=[note[1] for note in found],
        mid=[note[2] for note in found],
        off=np.cumsum([0] + [len(note[3]) for note in found]),
        snd=np.concatenate([note[3] for note in found]).astype("f2"),
    )
    print(len(found), "notas cantadas")


class Choir:
    """People, not a chord on a key: every part is sung by several, each with his own recorded note,
    his own moment, his own pitch and his own place."""

    def __init__(self, samples):
        bank = np.load(samples + "/bank.npz")
        self.who, self.vowel, self.pitch = bank["who"], bank["vow"], bank["mid"]
        self.edges, self.sound = bank["off"], bank["snd"].astype("f4")
        self.place = {who: RNG.uniform(-0.75, 0.75) for who in sorted(set(self.who))}
        self.last = collections.defaultdict(int)

    def sing(self, track, sex, pitch, at, seconds, force, count=7, vowel="a", struck=0.0, pan=0.0):
        cost = np.abs(self.pitch - pitch) + 1.4 * (self.vowel != vowel)
        cost = cost + 0.6 * np.array([self.last[index] for index in range(len(cost))])
        cost[[who[0] != sex for who in self.who]] = 99
        chosen, used = [], collections.Counter()

        for index in np.argsort(cost):
            if used[self.who[index]] < (1 if len(used) < 7 else 2) and cost[index] < 12:
                chosen.append(index)
                used[self.who[index]] += 1

            if len(chosen) == count:
                break

        for index in chosen:
            self.last[index] += 1
            note = self.sound[self.edges[index] : self.edges[index + 1]]
            ratio = 2 ** ((pitch + RNG.normal(0, 0.1) - self.pitch[index]) / 12)
            late = max(RNG.normal(0.02, 0.018), 0) * (0.5 if struck else 1.6)
            voice = self.held(note, ratio, seconds + 0.16, struck)
            lay(track, np.repeat(voice[:, None], 2, 1), at + late, force / np.sqrt(count), pan + self.place[self.who[index]])

    @staticmethod
    def held(note, ratio, seconds, struck):
        length = int(seconds * RATE)
        place = np.arange(length) * ratio + (0.05 * RATE if not struck else 0)
        end = len(note) - 1
        low, high = end * 0.4, end * 0.9
        # Longer than the breath of the recording: back and forth over its steady part.
        back = np.abs((place - low) % (2 * (high - low)) - (high - low))
        place = np.where(place < high, place, high - ((high - low) - back))
        voice = np.interp(np.clip(place, 0, end), np.arange(len(note)), note)
        time = np.arange(length) / RATE
        shape = np.minimum(time / (0.018 if struck else 0.13), 1) * np.clip((seconds - time) / 0.16, 0, 1)

        if struck:
            shape *= 0.72 + struck * np.exp(-time / 0.14)
            # The consonant that opens the word.
            click = RNG.normal(size=int(0.05 * RATE)) * np.exp(-np.arange(int(0.05 * RATE)) / RATE / 0.009)
            click = signal.sosfilt(signal.butter(2, (1800, 6500), "band", fs=RATE, output="sos"), click)
            voice[: len(click)] += click * struck * 1.1

        return voice * shape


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


def growl(sound, drive=2.6):
    """Brass played until it tears."""
    peak = np.abs(sound).max() + 1e-9

    return np.tanh(sound / peak * drive) * peak / np.tanh(drive) * 0.8


def compose(samples):
    vsco, vcsl = os.path.join(samples, "vsco"), os.path.join(samples, "vcsl")
    idiophones = os.path.join(vcsl, "Idiophones/Struck Idiophones")
    organs = os.path.join(vcsl, "Aerophones/Edge-blown Aerophones/Pipe Organ")
    metal = os.path.join(vsco, "VSCO 1 Percussion/varMetal")
    giant = os.path.join(vsco, "VSCO 1 Percussion/drums/other/ethnic/giant")
    count = int((HIT + 2 * LOOP + 6) * RATE)
    drums, band, voices = (np.zeros((count, 2)) for _ in range(3))
    people = Choir(samples)

    violins = Instrument(vsco + "/Strings/Violin Section/susVib", 0.3)
    shiver = Instrument(vsco + "/Strings/Violin Section/Trem", 0.26)
    violas = Instrument(vsco + "/Strings/Viola Section/trem", 0.26)
    cellos = Instrument(vsco + "/Strings/Cello Section/susvib", 0.36)
    cello_shiver = Instrument(vsco + "/Strings/Cello Section/trem", 0.34)
    basses = Instrument(vsco + "/Strings/Solo Contrabass/SusVib", 0.5)
    short = Instrument(vsco + "/Strings/Cello Section/spic", 0.55)
    short_low = Instrument(vsco + "/Strings/Solo Contrabass/Spic", 0.6)
    horns = Instrument(vsco + "/Brass/F Horn/sus", 0.4)
    trombones = Instrument(vsco + "/Brass/Tenor Trombone/sus", 0.46)
    trombone_hits = Instrument(vsco + "/Brass/Tenor Trombone/stac", 0.5)
    trumpets = Instrument(vsco + "/Brass/Trumpet/sus", 0.24)
    tuba = Instrument(vsco + "/Brass/Tuba/sus", 0.6)
    organ = Instrument(organs + "/Loud", 0.13)
    pedal = Instrument(organs + "/Loud Pedal", 0.5)
    bells = Instrument(idiophones + "/Tubular Bells 1", 0.5, True)

    boom = one_shot(vcsl + "/Membranophones/Struck Membranophones/Bass Drum 2/bassdrum_hit_ff.wav")
    war = [one_shot(giant + "/mallet/EthnicLargeMallet_hit_ff_*.wav", n) for n in (0, 1)]
    gong = one_shot(metal + "/Gong/gong_hit_fff.wav")
    crash = one_shot(metal + "/Cymbals/clash/crash_hit_fff_loose.wav")
    swell = one_shot(metal + "/Cymbals/susp/susp_hit_softmall_roll2_cresc.wav")
    swell = swell[: np.argmax(np.abs(swell).max(1)) + 2000]
    roll = one_shot(vsco + "/Percussion/Timpani/Rolls/Timpani2_Roll_v5_rr1*.wav")
    kettles = [
        one_shot(os.path.join(vsco, "Percussion/Timpani", f"Timpani{n}_Hit_v3_rr1*.wav"))
        for n in range(1, 6)
    ]
    tuned = [Instrument.heard(kettle) for kettle in kettles]

    def kettle(at, bass, force):
        wanted = min((bass % 12 + 24, bass % 12 + 36), key=lambda p: min(abs(p - t) for t in tuned))
        which = int(np.argmin([abs(wanted - pitch) for pitch in tuned]))
        drum = kettles[which]
        place = np.arange(0, len(drum) - 1, 2 ** ((wanted - tuned[which]) / 12))
        bent = np.stack([np.interp(place, np.arange(len(drum)), drum[:, s]) for s in range(2)], 1)
        lay(drums, bent, at, 0.6 * force, -0.2)

    def march(start, bass, force, is_whole=True):
        """The pulse, the same from the first bar to the last."""
        for spot, hard in ((0, 1.0), (1.5, 0.45), (2, 0.8), (3, 0.5), (3.5, 0.6)):
            if not is_whole and spot not in (0, 1.5):
                continue

            lay(drums, war[int(spot * 2) % 2], start + spot * BEAT, 0.62 * hard * force, 0.15)
            kettle(start + spot * BEAT, bass, hard * force)

        lay(drums, boom, start, 1.0 * force)
        lay(drums, boom, start + 2 * BEAT, 0.6 * force * is_whole)

        for step, up in GALLOP:
            hard = force * (0.95 if step % 4 == 0 else 0.6)
            low = bass if bass > 35 else bass + 12
            lay(band, short.play(low + up, 0.13, hard, 0.09), start + step * BEAT / 4, 0.9, 0.3)
            lay(band, short_low.play(low - 12 + up if low > 40 else low + up, 0.14, hard, 0.1), start + step * BEAT / 4, 0.8, 0.45)

    def ground(start, bass, seconds, force):
        deep = bass - 12 if bass > 35 else bass
        lay(band, pedal.play(max(deep, 24), seconds, 0.9, 0.3, 0.03), start, 0.8 * force)
        lay(band, pedal.play(bass, seconds, 0.9, 0.3, 0.03), start, 0.5 * force)
        lay(band, basses.play(bass if bass < 40 else bass - 12, seconds, force, 0.4, 0.06), start, 0.8 * force, 0.4)
        lay(band, growl(tuba.play(bass, seconds, force, 0.3, 0.02)), start, 0.9 * force, 0.2)

    def wall(start, chord, seconds, force):
        """The brass and the organ on a chord, torn at the front."""
        bass, tones = chord

        for tone in (bass + 12, *tones[:2]):
            lay(band, growl(trombones.play(tone, seconds, 1.0, 0.3, 0.015)), start, 0.7 * force, 0.35)
            lay(band, growl(trombone_hits.play(tone, 0.3, 1.0, 0.2), 3.2), start, 0.6 * force, 0.3)

        for tone in tones:
            lay(band, growl(horns.play(tone, seconds, 1.0, 0.3, 0.02), 1.8), start, 0.55 * force, -0.3)
            lay(band, organ.play(tone + 12, seconds, 0.9, 0.3, 0.03), start, 0.8 * force)
            lay(band, violas.play(tone, seconds, force, 0.3, 0.05), start, 0.7 * force, 0.1)

    def chant(start, bar, force, women=False):
        at = start

        for turn, (pitch, beats) in enumerate(CHANT[bar % 8]):
            vowel = VOWELS[(bar * 2 + turn) % len(VOWELS)]
            seconds = beats * BEAT * 0.94
            people.sing(voices, "m", pitch, at, seconds, 1.0 * force, 10, vowel, 0.7, 0.2)
            people.sing(voices, "m", pitch - 12, at, seconds, 0.75 * force, 7, vowel, 0.6, 0.3)
            people.sing(voices, "m", pitch + 7, at, seconds, 0.6 * force, 6, vowel, 0.6, -0.2)

            if women:
                people.sing(voices, "f", pitch + 24, at, seconds, 0.5 * force, 6, vowel, 0.5, -0.3)

            lay(band, growl(trombones.play(pitch, seconds, 1.0, 0.2, 0.01)), at, 0.7 * force, 0.4)
            lay(band, cellos.play(pitch, seconds, 1.0, 0.25, 0.03), at, 0.8 * force, 0.3)
            at += beats * BEAT

    def lament(start, chord, line, force):
        """Men on the chord, women over it."""
        bass, tones = chord

        for turn, tone in enumerate((bass + 12, *tones)):
            sex = "m" if tone < 65 else "f"
            people.sing(voices, sex, tone, start, BAR * 0.97, 0.75 * force, 7, "a", 0.55, 0.3 - 0.2 * turn)

        at = start

        for pitch, beats in line:
            people.sing(voices, "f", pitch, at, beats * BEAT * 0.98, 0.95 * force, 9, "a", 0.35, -0.2)
            people.sing(voices, "m", pitch - 12, at, beats * BEAT * 0.98, 0.6 * force, 6, "a", 0.4, 0.1)
            lay(band, violins.play(pitch, beats * BEAT, 1.0, 0.3, 0.05), at, 0.7 * force, -0.5)
            lay(band, violins.play(pitch + 12 if pitch < 78 else pitch - 12, beats * BEAT, 1.0, 0.3, 0.05), at, 0.4 * force, -0.4)

            if force > 0.95:
                high = pitch if pitch < 83 else pitch - 12
                lay(band, growl(trumpets.play(high, beats * BEAT, 1.0, 0.25, 0.02), 1.6), at, 0.7, 0.1)

            at += beats * BEAT

    for turn in range(2):
        start = HIT + turn * LOOP

        for bar in range(8):
            at = start + bar * BAR
            force = 0.85 + 0.02 * bar
            march(at, 38, force)
            ground(at, 38, BAR, 0.8)
            chant(at, bar, force)
            # A cold semitone that hangs over it.
            lay(band, shiver.play(81, BAR, 0.7, 0.2, 0.2), at, 0.4, -0.5)
            lay(band, shiver.play(82, BAR, 0.7, 0.2, 0.2), at, 0.28 + 0.02 * bar, -0.6)

            if bar in (0, 4):
                wall(at, (38, (57, 62, 65)), BEAT * 2, 0.7)
                lay(drums, gong, at, 0.6 if bar else 0.95, -0.2)

        start += 8 * BAR

        for bar, (chord, line) in enumerate(DOOM):
            at = start + bar * BAR
            march(at, chord[0], 0.95)
            ground(at, chord[0], BAR, 0.95)
            wall(at, chord, BAR, 0.85)
            lament(at, chord, line, 0.92)

            if bar % 2 == 0:
                lay(drums, crash, at, 0.3, 0.2)
                lay(band, bells.play(62 if bar % 4 == 0 else 61, 2.6, 1.0, 1.0), at, 0.8, -0.3)

        start += 8 * BAR

        for bar, bass in enumerate(LAMENT):
            at = start + bar * BAR
            grows = max(bar - 4, 0) / 3
            march(at, bass, 0.5 + 0.35 * grows, bar > 4)
            ground(at, bass, BAR, 0.62 + 0.3 * grows)
            lay(band, cello_shiver.play(bass + 12, BAR, 0.6, 0.3, 0.1), at, 0.7, 0.3)
            lay(band, violas.play(bass + 19, BAR, 0.5, 0.3, 0.1), at, 0.6)
            lay(band, organ.play(bass + 24, BAR, 0.8, 0.3, 0.1), at, 0.7)
            people.sing(voices, "m", bass + 12, at, BAR * 0.98, 0.75 + 0.2 * grows, 10, "o", 0.25, 0.2)
            people.sing(voices, "m", bass + 19, at, BAR * 0.98, 0.5 + 0.3 * grows, 7, "o", 0.2, -0.1)

            for spot, pitch, beats in MOURNING[bar]:
                people.sing(voices, "f", pitch, at + spot * BEAT, beats * BEAT * 0.98, 0.7 + 0.2 * grows, 2 + round(5 * grows), "a", 0.0, -0.1)

            if bar % 2 == 0:
                lay(band, bells.play(62, 4.0, 1.0, 1.4), at, 0.95, -0.2)
                lay(drums, gong, at, 0.4)

        # What rises out of the pit.
        for step in range(12):
            lay(band, shiver.play(70 + step, BEAT, 0.5 + step * 0.04, 0.2, 0.05), start + (5 + step / 4) * BAR, 0.25 + step * 0.04, -0.4)

        rolled = roll[: int(BAR * 1.5 * RATE)]
        rolled = rolled * np.linspace(0.05, 1, len(rolled))[:, None] ** 1.6
        lay(drums, rolled, start + 8 * BAR - len(rolled) / RATE, 0.9)
        lay(drums, swell, start + 8 * BAR - len(swell) / RATE, 0.6)
        start += 8 * BAR

        for bar, (chord, line) in enumerate(END):
            at = start + bar * BAR
            march(at, chord[0], 1.0)
            ground(at, chord[0], BAR, 1.0)
            wall(at, chord, BAR, 1.0)
            lament(at, chord, line, 1.0)

            if bar in (0, 1, 2, 4, 8):
                chant(at, bar % 8, 0.8)

            if bar % 4 == 0:
                lay(drums, gong, at, 0.95, -0.2)
                lay(drums, crash, at, 0.45, 0.2)

            if bar % 2 == 0:
                lay(band, bells.play(62 if bar % 4 == 0 else 66, 2.6, 1.0, 1.0), at, 0.9, -0.3)

        lay(drums, swell, start + 12 * BAR - len(swell) / RATE, 0.5)

    # The pickup: a bell, the drums rolling up and the men breathing in on the semitone.
    lay(band, bells.play(62, 2.0, 1.0, 1.0), 0.0, 0.9)
    lay(drums, boom, 0.0, 0.8)
    lay(drums, swell[-int(HIT * RATE) :], 0.0, 0.7)
    rolled = roll[: int(HIT * RATE)]
    lay(drums, rolled * np.linspace(0.1, 1, len(rolled))[:, None] ** 1.5, 0.0, 0.8)
    ground(0.0, 38, HIT, 0.8)
    people.sing(voices, "m", 50, 0.1, HIT - 0.14, 0.7, 8, "o", 0.0, 0.2)
    people.sing(voices, "m", 51, 0.5, HIT - 0.54, 0.7, 8, "o", 0.0, -0.2)

    return drums, band, voices


def tilt(sound, bands):
    """Lifts or lowers bands: (from, to, how many dB)."""
    out = sound.copy()

    for low, high, much in bands:
        band = signal.butter(1, (low, high), "band", fs=RATE, output="sos")
        out += signal.sosfiltfilt(band, sound, axis=0) * (10 ** (much / 20) - 1)

    return out


def finish(drums, band, voices):
    loud = slice(int((HIT + 8 * BAR) * RATE), int((HIT + 16 * BAR) * RATE))
    level = lambda sound: np.sqrt((sound[loud] ** 2).mean())
    band = tilt(band, [(700, 3200, -3.5), (45, 130, 2.5)])
    voices = signal.sosfilt(signal.butter(2, 75, "high", fs=RATE, output="sos"), voices, axis=0)
    voices = tilt(voices, [(1800, 4200, 4.0), (250, 500, -1.5)])
    drums = tilt(drums, [(35, 90, 4.0)])
    # The people lead; the band is under them and the drums under everyone's feet.
    voices *= 1.35 * level(band) / level(voices)
    drums *= 0.8 * level(band) / level(drums)
    room = cathedral()
    send = voices * 1.0 + band * 0.55 + drums * 0.35
    wet = np.stack([signal.fftconvolve(send[:, s], room[:, s])[: len(send)] for s in range(2)], 1)
    wet *= 0.42 * level(voices) / level(wet)
    mix = voices + band + drums + wet
    mix = signal.sosfilt(signal.butter(2, 28, "high", fs=RATE, output="sos"), mix, axis=0)
    mix /= np.percentile(np.abs(mix), 99.5)
    mix = np.tanh(mix * 0.95)

    # As loud as the other themes of the game.
    return mix * 0.68 / np.abs(mix).max()


def play(samples, target):
    mix = finish(*compose(samples))
    # The loop is cut a bar in, when the room rings the same on every turn.
    enter, leave = (int((HIT + BAR + turn * LOOP) * RATE) for turn in range(2))
    blend = int(0.03 * RATE)
    song = mix[:leave].copy()
    share = np.linspace(0, 1, blend)[:, None]
    song[-blend:] = song[-blend:] * (1 - share) + mix[enter - blend : enter] * share
    song[:200] *= np.linspace(0, 1, 200)[:, None]
    soundfile.write(target, song, RATE, subtype="PCM_16")
    print("volta em", round(enter / RATE, 4), "dura", round(len(song) / RATE, 2))


if __name__ == "__main__":
    if sys.argv[1] == "notes":
        find_notes(sys.argv[2])
    else:
        play(*sys.argv[2:4])
