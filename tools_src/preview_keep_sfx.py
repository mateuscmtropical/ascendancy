"""Build a level-matched audition outside the game using only recorded sounds.

Run python -I tools_src/preview_keep_sfx.py INPUT OUTPUT with numpy, scipy,
soundfile and ffmpeg. INPUT holds Freesound HQ MP3 previews named <id>.mp3,
listed in CREDITS.md. Use --installed to audition the finished WAVs. The matching hashes are in keep_sfx_sources.sha256.
The left/right positions and the room reflections are identical in A and B.
"""
import argparse
import hashlib
import json
import subprocess
from functools import lru_cache
from pathlib import Path
from io import BytesIO

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import uniform_filter1d

RATE = 48000
AUDIO = Path(__file__).resolve().parents[1] / "art/audio"
LENGTH = 11.3
GAP = 0.7

# Cue -> takes. Source id, in point, length, speed, lower/upper cutoffs in Hz,
# gain in dB relative to the front layer, delay in ms. Negative speed reverses.
TAKES = {
    "rise": [
        (767323, 6.56, .46, .65, 350, 7400, -5, 0),
        (740037, 5.01, .38, .58, 200, 7700, -5, 80),
        (406197, .294, .48, 1.24, 85, 1900, 0, 138),
        (181938, 5.031, .23, .49, 300, 5700, -6, 212),
    ],
    "heel": [
        (558477, .451, .32, .87, 58, 5500, 0, 0),
        (740037, 3.418, .23, .71, 400, 8000, -8, 13),
        (406197, .315, .12, 1.45, 140, 1100, -9, 6),
    ],
    "stride": [
        (558477, 1.979, .37, .92, 58, 6000, 0, 0),
        (740037, 6.98, .25, .63, 500, 7300, -9, 18),
    ],
    "blade": [
        (353708, .224, .34, .89, 72, 4200, 0, 8),
        (507466, .165, .4, .77, 210, 12200, -2, 0),
        (471095, 1.022, .25, -.81, 900, 6900, -12, 0),
    ],
    "shield": [
        (654177, 1.571, .33, .86, 78, 3100, 0, 0),
        (181938, 2.955, .29, .54, 750, 9800, -4, 0),
        (124403, 11.743, .3, .65, 280, 3100, -10, 3),
        (740037, 26.83, .25, .63, 850, 7100, -12, 46),
    ],
    "counter": [
        (507466, .18, .39, 1.12, 130, 13000, 0, 2),
        (353708, .754, .24, .96, 84, 3200, 0, 0),
    ],
    "plate": [
        (816825, 1.877, .25, .85, 57, 1700, 0, 0),
        (471095, .986, .5, .64, 370, 10500, -4, 1),
        (181938, 8.976, .21, .95, 1000, 12800, -6, 2),
        (740037, 6.977, .25, .83, 600, 8200, -11, 34),
    ],
    "knife_l": [
        (507466, .184, .28, 1.35, 300, 13100, 0, 7),
        (353708, .255, .27, 1.48, 86, 2100, -2, 4),
        (767323, 7.45, .16, 1.04, 1100, 10600, -8, 0),
    ],
    "knife_r": [
        (353708, .74, .24, 1.35, 90, 3800, -2, 0),
        (471097, 1.738, .27, 1.18, 250, 11600, 0, 0),
        (181938, 5.029, .12, 1.17, 1750, 13000, -8, 18),
    ],
    "slice": [
        (816825, 1.135, .2, 1.19, 79, 2400, 0, 0),
        (682173, .419, .22, 1.09, 380, 10300, -5, 0),
        (353708, 1.38, .28, 1.28, 900, 8100, -9, 9),
    ],
    "flesh": [
        (816825, 2.431, .24, .89, 60, 2200, 0, 2),
        (682173, .411, .28, .72, 310, 8700, -4, 1),
        (353708, 1.074, .23, .83, 260, 3200, -5, 2),
    ],
    "trigger": [
        (384919, 0, .49, .92, 100, 13200, 0, 0),
        (654177, 1.568, .144, 1.39, 110, 5600, -3, 2),
        (181938, 9.91, .17, 1.14, 1400, 11300, -10, 29),
    ],
    "flight": [
        (384910, 0, .47, 1.11, 450, 12400, -4, 0),
        (507466, .163, .38, 1.2, 180, 9600, 0, 66),
    ],
    "pierce": [
        (384919, .727, .47, .87, 110, 11800, 0, 0),
        (816825, 1.876, .21, 1.06, 70, 1070, -1, 0),
        (682173, .415, .17, 1.22, 580, 8700, -8, 5),
    ],
    "cast": [
        (124403, 7.572, .69, -1.87, 450, 9200, -3, 0),
        (507466, .13, .43, .65, 260, 10300, 0, 55),
        (471095, .981, .59, 1.44, 1200, 11600, -8, 360),
        (353708, .248, .36, .63, 58, 1250, 0, 188),
    ],
    "orb": [
        (124403, 11.83, .64, -1.33, 800, 7100, -7, 0),
        (507466, .11, .53, -.89, 230, 11900, 0, 85),
    ],
    "burst": [
        (124403, .215, .98, 1.52, 500, 10800, -7, 0),
        (406197, .316, .49, .83, 62, 1400, -2, 0),
        (166553, 3.855, .73, 1.04, 210, 8700, -4, 6),
        (740037, 3.407, .31, 1.39, 1550, 12000, -11, 10),
    ],
    "hinge": [
        (369988, 2.712, .55, .84, 83, 2600, -1, 0),
        (740037, 5.016, .28, .44, 400, 6200, -6, 7),
        (682173, .248, .46, -.73, 300, 5500, -5, 50),
    ],
    "jaw": [
        (654177, 1.57, .34, .82, 150, 5200, 0, 0),
        (369988, 2.704, .46, 1.21, 60, 740, -2, 0),
        (682173, .4, .46, .62, 150, 8700, -4, 0),
        (384919, .734, .27, 1.27, 720, 11400, -5, 32),
    ],
    "lightning": [
        (353708, .217, .35, .82, 65, 5200, 0, 0),
        (507466, .142, .37, .96, 350, 13200, -2, 8),
        (767323, 7.45, .21, .79, 850, 12600, -5, 35),
        (181938, 5.027, .18, 1.28, 1750, 14300, -7, 121),
        (181938, 8.974, .14, .77, 1100, 11100, -6, 173),
        (740037, 26.84, .28, 1.4, 2600, 14600, -12, 199),
    ],
    "parry": [
        (181938, 2.958, .29, .94, 650, 12700, -4, 0),
        (471095, .984, 1.19, .92, 480, 9800, -6, 0),
        (124403, 11.738, 1.43, 1.72, 700, 10000, -7, 4),
        (816825, 1.877, .34, .68, 60, 1300, 0, 1),
    ],
    "effort": [
        (788783, .023, .68, .87, 79, 5700, 0, 0),
        (740037, 6.976, .41, .52, 380, 5900, -8, 12),
    ],
    "greatsword": [
        (353708, .171, .48, .65, 45, 3200, 0, 20),
        (507466, .115, .55, .49, 190, 8700, -2, 0),
        (166553, 6.0, .63, .87, 140, 11000, -4, 182),
        (767323, 8.684, .4, .6, 610, 8600, -8, 108),
    ],
    "slam": [
        (816825, 2.434, .21, .62, 47, 970, 0, 0),
        (654177, 1.565, .43, .6, 105, 3700, -3, 0),
        (181938, 8.975, .3, .51, 520, 10500, -5, 2),
        (406197, .316, .97, .72, 56, 1050, -6, 17),
        (166553, 3.85, .83, .72, 120, 8800, -7, 24),
        (740037, 5.01, .46, .7, 810, 9800, -11, 95),
    ],
}

# Seconds, pan, relative gain, new cue, existing stems at their relative levels.
# This is a timeline of individual cues, not a recording of the game engine.
SCENE = [
    (.10, -.21, -6, "rise", [("creatures/armor_fall_1", 0, .78)]),
    (.79, -.16, -8, "heel", [("creatures/armor_step_1", 0)]),
    (1.14, -.10, -7, "stride", [("creatures/armor_step_2", 0)]),
    (1.40, -.13, -4, "blade", [("creatures/creature_armor_strike_1", 0)]),
    (1.62, 0, -1, "shield", [("blows/guard_1", 0)]),
    (2.09, .07, -6, "counter", [("blows/swing_light_1", 0)]),
    (2.25, -.12, -1, "plate", [("blows/cut_steel_1", 0)]),
    (2.92, .21, -6, "knife_l", [("creatures/creature_armor_strike_2", 0)]),
    (3.05, .04, -3, "slice", [("blows/blunt_flesh_1", 0)]),
    (3.23, -.19, -6, "knife_r", [("creatures/creature_armor_strike_3", 0)]),
    (3.36, -.03, -2, "flesh", [("blows/cut_heavy_1", 0)]),
    (4.05, -.22, -3.5, "trigger", [("creatures/creature_bowstring_1", 0)]),
    (4.17, -.08, -8, "flight", [("bolt_flight", 0)]),
    (4.52, .10, -2, "pierce", [("blows/cut_flesh_1", 0)]),
    (5.00, .21, -5, "cast", [("arcane_throw_1", 0), ("creatures/creature_armor_strike_1", -6)]),
    (5.33, .09, -10, "orb", [("arcane_flight", 0)]),
    (5.89, 0, -3.5, "burst", [("arcane_burst_1", 0)]),
    (6.82, -.17, -6, "hinge", [("creatures/creature_brute_windup_1", 0)]),
    (7.26, -.08, -1, "jaw", [("creatures/creature_brute_strike_1", 0)]),
    (7.99, .14, -3, "lightning", [("knight/knight_cut_daggers_1", 0), ("knight/knight_crackle_1", -2)]),
    (8.22, 0, -.5, "parry", [("blows/perfect_guard_1", 0)]),
    (9.03, .13, -8, "effort", [("knight/knight_effort_1", 0)]),
    (9.23, .05, -3, "greatsword", [("knight/knight_cut_sword_1", 0), ("knight/knight_blaze_1", 0)]),
    (9.68, 0, 1, "slam", [("knight/knight_slam_1", 0)]),
]


def gain(db):
    return 10 ** (db / 20)


def frame(seconds):
    return round(seconds * RATE)


def fade(samples, attack=.001, release=.036):
    samples = samples.copy()
    for end, seconds in ((samples, attack), (samples[::-1], release)):
        n = min(len(samples) // 2, frame(seconds))
        end[:n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    return samples


def level(samples):
    # Match the loudest 40 ms of a layer, preserving its attack and decay.
    energy = uniform_filter1d(samples**2, frame(.04), mode="constant").max()
    if not np.isfinite(energy) or energy < 1e-12:
        raise ValueError("Unusable audio")
    return samples / np.sqrt(energy)


@lru_cache(maxsize=32)
def read(path):
    if path.suffix == ".mp3":
        if path.is_symlink() or path.stat().st_size > 12_000_000:
            raise ValueError(path)
        data = path.read_bytes()
        manifest = Path(__file__).with_name("keep_sfx_sources.sha256")
        if f"{hashlib.sha256(data).hexdigest()}  {path.name}" not in manifest.read_text().splitlines():
            raise ValueError(f"Unknown recording: {path.name}")
        path = BytesIO(data)
    with sf.SoundFile(path) as src:
        if src.channels > 2 or not 16000 <= src.samplerate <= 96000 or src.frames > 60 * src.samplerate:
            raise ValueError(path)
        data = src.read(always_2d=True).mean(axis=1)
        return signal.resample_poly(data, RATE, src.samplerate)


def layer(folder, source, start, duration, speed, low, high, db, delay):
    path = folder / f"{source}.mp3"
    source_audio = read(path)
    if frame(start + duration) > len(source_audio):
        raise ValueError(f"Short take: {path.name}")
    clip = source_audio[frame(start):frame(start + duration)]
    if speed < 0:
        clip = clip[::-1]
    paced = signal.resample_poly(clip, 100, round(abs(speed) * 100))
    sos = signal.butter(3, (low, high), btype="bandpass", fs=RATE, output="sos")
    shaped = signal.sosfilt(sos, fade(paced, .001, min(.075, duration / 3)))
    # Let the resonant layers fall behind the next cue. Soften the swell
    # entrances when reversing metal and air.
    t = np.arange(len(shaped)) / RATE
    if source in (406197, 124403) and speed > 0:
        shaped *= np.exp(-np.maximum(t - .055, 0) / .28)
    if speed < 0:
        shaped *= np.minimum(1, t / .18) ** 1.5
    return np.pad(level(shaped) * gain(db), (frame(delay / 1000), 0))


def original(name, db, speed=1):
    samples = read(AUDIO / (name + ".wav"))
    if speed != 1:
        samples = signal.resample_poly(samples, 100, round(speed * 100))
    return samples * gain(db)


def stack(layers):
    result = np.zeros(max(map(len, layers)))
    for samples in layers:
        result[:len(samples)] += samples
    return result


# Same cue order as SCENE. The hero's counter-swing is unchanged.
INSTALLED = [
    "armor_rise_1", "yard_step_1", "yard_step_2", "warrior_attack_1",
    "armor_guard_1", None, "armor_hit_1", "assassin_attack_1", "flesh_2",
    "assassin_attack_2", "heavy_1", "release_1", "bolt", "pierce_1",
    "throw_1", "orb", "burst_magic_1", "jaw_ready_1", "jaw_attack_1",
    "knight_cut_daggers_2", "perfect_1", "knight_effort_1", "knight_cut_sword_1",
    "knight_slam_1",
]
OVERLAYS = {
    "lightning": ("knight_crackle_1", -6),
    "greatsword": ("knight_blaze_1", -2),
    "cast": ("mage_attack_1", -6),
}


def scene(folder, out, installed=False):
    track = np.zeros((frame(LENGTH), 2))
    for (when, pan, db, name, old), take in zip(SCENE, INSTALLED, strict=True):
        if folder is None or (installed and take is None):
            layers = [original(*settings) for settings in old]
        elif installed:
            layers = [original("keep/" + take, 0)]
            if name in OVERLAYS:
                extra, offset = OVERLAYS[name]
                layers.append(original("keep/" + extra, offset))
        else:
            layers = [layer(folder, *settings) for settings in TAKES[name]]
        clip = stack(layers)
        if name in ("flight", "orb"):
            clip = clip[:frame(.38 if name == "flight" else .58)]
        clip = fade(level(clip), .0003, .042)
        if name in ("burst", "slam"):
            clip *= np.exp(-np.maximum(np.arange(len(clip)) / RATE - .15, 0) / .58)
        if folder is not None:
            sf.write(out / (name + ".wav"), clip * .88 / np.max(abs(clip)), RATE, subtype="PCM_24")
        # Same early reflections and same per-event faders in both takes.
        for delay, reflection, position in [(0, 0, pan), (.029, -20, -.61), (.047, -21, .63), (.082, -25, -.28)]:
            target = track[frame(when + delay):][:len(clip)]
            stereo = np.sqrt([1 - position, 1 + position])
            target += clip[:len(target), None] * stereo * gain(db + reflection - 13)
    return np.column_stack(
        [fade(.9 * np.tanh(channel / .9), .001, .12) for channel in track.T]
    )


def measure(track):
    args = ["ffmpeg", "-nostdin", "-hide_banner", "-f", "f32le", "-ar", str(RATE),
            "-ac", "2", "-i", "pipe:0", "-af", "loudnorm=print_format=json", "-f", "null", "-"]
    log = subprocess.run(args, input=track.astype("<f4").tobytes(), stderr=subprocess.PIPE, check=True)
    metrics = json.loads(log.stderr[log.stderr.rfind(b"{"):])
    return float(metrics["input_i"]), float(metrics["input_tp"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("recordings", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--installed", action="store_true")
    args = parser.parse_args()
    folder = args.recordings.resolve()
    out = args.output.resolve()
    if out == folder or folder in out.parents:
        parser.error("Keep recordings and output separate")
    out.mkdir(exist_ok=True, parents=True)
    tracks = [scene(None, out), scene(folder, out, args.installed)]
    measured = [measure(t) for t in tracks]
    target = min(-18, *(lufs - peak - 2.5 for lufs, peak in measured))
    before, after = [t * gain(target - m[0]) for t, m in zip(tracks, measured)]
    mix = np.vstack([before, np.zeros((frame(GAP), 2)), after])
    path = out / ("aldric-sfx-bancos-finais.mp3" if args.installed else "aldric-sfx-antes-depois.mp3")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
                    "-i", "pipe:0", "-codec:a", "libmp3lame", "-b:a", "320k", str(path)],
                   input=mix.astype("<f4").tobytes(), check=True)
    decoded, rate = sf.read(path)
    if rate != RATE or decoded.shape != mix.shape or not np.isfinite(decoded).all():
        raise ValueError("Invalid MP3")
    a, b = measure(decoded[:len(before)]), measure(decoded[-len(after):])
    print("A/B (LUFS, dBTP)", a, b)
    if max(a[1], b[1]) > -1 or abs(a[0] - b[0]) > .25:
        raise ValueError("Clipped or mismatched audition")


if __name__ == "__main__":
    main()
