"""Cut the "Hearth and Steel" promo video from tests/promo/calm_storm.tscn captures (60 fps).

Story follows art/audio/music/temas/hearth_and_steel.ogg (181.40 s) from start to finish:
- Act 1 (0.00-48.05 s): Peaceful village, chimneys, square, farm, wilds flower meadows, golden road.
- Act 2 (48.05-65.25 s): Dusk omen, arrival of the Headless Fire Mule, heroine stands her ground.
- Act 3 (65.25-123.48 s): Escalating magic battle (fireballs, cleave, real world & ruins destruction).
- Act 4 (123.48-154.53 s): Opera climax, max explosion falling onto Mula, sudden drop into defeat.
- Act 5 (154.53-181.40 s): Quiet starry night, fireflies, meteor shower, "Ascendancy" in final seconds.

Usage:
    python tools_src/cut_calm_storm.py <music.ogg> <font.ttf> <work_dir> <output.mp4> <max_MB> <raw.avi>=<shot,shot,...> ...
"""

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

PROMO_DIR = Path(__file__).resolve().parent.parent / "tests" / "promo"
SHOT_FILE = PROMO_DIR / "calm_storm_shots.gd"
# Seconds each take was recorded with (act1..act5 .avi); the table may change after recording.
RECORDED_SECONDS = {
    "village_dawn": 11.5, "square_life": 11.0, "farm_peace": 8.5, "meadow_walk": 14.0,
    "west_road_golden": 13.0, "dusk_omen": 8.0, "mula_arrival": 8.0, "stand_ground": 7.0,
    "first_fireball_hit": 7.5, "cleave_trees": 8.0, "ruins_clash_fireball": 9.0, "cleave_hill": 11.0,
    "tense_breath": 5.5, "counter_barrage": 9.0, "ruins_cottage_shatter": 10.0,
    "storm_unleashed": 9.0, "calm_before_opera": 5.0,
    "opera_onslaught_1": 7.4, "opera_onslaught_2": 7.3, "final_charge_heroine": 7.6,
    "final_strike_drop": 6.6, "mula_defeat_silence": 3.9, "peace_fireflies": 9.2,
    "stargazing_finale": 18.4,
}
SETTLE_SECONDS = 2.0
WIDTH, HEIGHT, FPS = 1920, 1080, 60

# (shot_name, offset_after_settle, on_screen_seconds, transition_to_next)
# Exact durations sum to 181.40 s (matching art/audio/music/temas/hearth_and_steel.ogg).
TIMELINE = (
    # Act 1: Calm intro (0-25s) & gentle build (25-48.05s)
    ("village_dawn", 0.50, 9.55, "dissolve"),
    ("square_life", 0.50, 9.01, "dissolve"),
    ("farm_peace", 0.40, 6.44, "dissolve"),
    ("meadow_walk", 0.50, 12.03, "dissolve"),
    ("west_road_golden", 0.50, 11.02, "dissolve"),
    # Act 2: Rising / things start going wrong (48.05-65.25s)
    ("dusk_omen", 0.40, 6.06, "cut"),
    ("mula_arrival", 0.40, 5.98, "cut"),
    ("stand_ground", 0.20, 5.16, "flash"),
    # Act 3A: Intense fight begins (65.25-94.45s)
    ("first_fireball_hit", 0.40, 5.75, "cut"),
    ("cleave_trees", 0.30, 6.50, "flash"),
    ("ruins_clash_fireball", 0.30, 7.50, "cut"),
    ("cleave_hill", 0.30, 9.45, "fadeblack_short"),
    # Act 3B: Fight with breaths/dips (94.45-123.48s)
    ("tense_breath", 0.40, 3.58, "cut"),
    ("counter_barrage", 0.30, 7.08, "flash"),
    ("ruins_cottage_shatter", 0.30, 8.39, "cut"),
    ("storm_unleashed", 0.20, 6.76, "flash"),
    ("calm_before_opera", 0.30, 3.22, "cut"),
    # Act 4: Opera MAX climax (123.48-154.53s)
    ("opera_onslaught_1", 0.30, 7.02, "flash"),
    ("opera_onslaught_2", 0.30, 7.00, "cut"),
    ("final_charge_heroine", 0.20, 7.30, "cut"),
    ("final_strike_drop", 0.00, 6.30, "flash_long"),
    ("mula_defeat_silence", 0.00, 3.43, "fadeblack"),
    # Act 5: Calm peace & stargazing finale (154.53-181.40s)
    ("peace_fireflies", 0.50, 8.47, "dissolve_long"),
    ("stargazing_finale", 0.50, 18.40, "end"),
)

TRANSITIONS = {
    "cut": ("fade", 1.0 / FPS),
    "dissolve": ("fade", 0.55),
    "dissolve_long": ("fade", 0.90),
    "flash": ("fadewhite", 0.16),
    "flash_long": ("fadewhite", 0.35),
    "fadeblack_short": ("fadeblack", 0.30),
    "fadeblack": ("fadeblack", 0.55),
    "end": (None, 0.0),
}

# Title "Ascendancy" fades in on the final gentle chord swell (~173.9 s = 10.9 s into finale).
TITLE_START_IN_FINALE = 10.90
TITLE_FADE_SECONDS = 1.50
GRADE = "eq=contrast=1.04:saturation=1.08:gamma=0.99,vignette=PI/7"


def read_shot_raw_lengths() -> dict[str, float]:
    """Raw duration (SETTLE_SECONDS + seconds) of each shot: current table, earlier takes fixed."""
    pattern = re.compile(r'"name": "(\w+)",.*?"seconds": ([\d.]+),', re.S)
    table = SHOT_FILE.read_text(encoding="utf-8")
    seconds = {name: float(value) for name, value in pattern.findall(table)}

    seconds.update(RECORDED_SECONDS)

    return {name: SETTLE_SECONDS + value for name, value in seconds.items()}


def resolve_sources(captures: list[str]) -> dict[str, tuple[Path, float]]:
    """Map shot name -> (capture path, raw start second) from '<avi>=<shot1,shot2,...>' args."""
    lengths = read_shot_raw_lengths()
    sources: dict[str, tuple[Path, float]] = {}

    for entry in captures:
        raw_path, names = entry.rsplit("=", 1)
        resolved = Path(raw_path).resolve()
        cursor = 0.0

        for name in names.split(","):
            name = name.strip()
            sources[name] = (resolved, cursor)
            cursor += lengths[name]

    return sources


def run(command: list) -> None:
    subprocess.run([str(arg) for arg in command], check=True)


def title_filter(font_name: str, start: float) -> str:
    """Clean end title 'Ascendancy' alone (no tagline), fading gently into the starry upper sky."""
    alpha = f"if(lt(t\\,{start:.2f})\\,0\\,min(1\\,(t-{start:.2f})/{TITLE_FADE_SECONDS:.2f}))"
    return (
        f"drawtext=fontfile='{font_name}':text='Ascendancy':fontsize=148:"
        f"fontcolor=0xFFF8EC:alpha={alpha}:shadowcolor=0x050814@0.85:shadowx=0:shadowy=4:"
        f"x=(w-text_w)/2:y=h*0.21"
    )


def render_segment(
    index: int,
    item: tuple[str, float, float, str],
    sources: dict[str, tuple[Path, float]],
    font_name: str,
    work: Path,
) -> Path:
    """Render one graded shot long enough to overlap the next shot's transition."""
    name, offset, duration, transition_kind = item
    overlap = TRANSITIONS[transition_kind][1]
    length = duration + overlap
    capture, raw_start = sources[name]
    available = read_shot_raw_lengths()[name] - SETTLE_SECONDS
    offset = max(0.0, min(offset, available - length))
    # Takes a hair shorter than the slot hold their last frame (keeps the music sync exact).
    filters = [GRADE, "tpad=stop_mode=clone:stop_duration=1"]
    output = work / f"seg_{index:02d}_{name}.mp4"

    if index == 0:
        filters.append("fade=t=in:st=0.0:d=0.65")

    if transition_kind == "end":
        filters.append(title_filter(font_name, TITLE_START_IN_FINALE))
        filters.append(f"fade=t=out:st={length - 2.20:.2f}:d=2.20")

    start_sec = raw_start + SETTLE_SECONDS + offset
    run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-ss",
            f"{start_sec:.3f}",
            "-t",
            f"{min(length, available - offset):.3f}",
            "-i",
            capture,
            "-vf",
            ",".join(filters),
            "-t",
            f"{length:.3f}",
            "-r",
            FPS,
            "-an",
            "-c:v",
            "libx264",
            "-crf",
            "10",
            "-preset",
            "fast",
            "-pix_fmt",
            "yuv420p",
            output.name,
        ]
    )
    return output


def join_segments(segment_files: list[Path], work: Path) -> Path:
    """Chain all shots via ffmpeg xfade in two stages to keep filtergraph memory modest."""
    inputs = []
    filters = []
    offset = 0.0
    previous = "0:v"
    output = work / "picture.mp4"

    for path in segment_files:
        inputs += ["-i", path.name]

    for index, item in enumerate(TIMELINE[:-1]):
        transition, duration = TRANSITIONS[item[3]]
        offset += item[2]
        label = f"v{index + 1}"
        filters.append(
            f"[{previous}][{index + 1}:v]xfade=transition={transition}:"
            f"duration={duration:.4f}:offset={offset:.4f}[{label}]"
        )
        previous = label

    run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            *inputs,
            "-filter_complex",
            ";".join(filters),
            "-map",
            f"[{previous}]",
            "-c:v",
            "libx264",
            "-crf",
            "10",
            "-preset",
            "fast",
            "-pix_fmt",
            "yuv420p",
            output.name,
        ]
    )
    return output


def encode_full(picture: Path, music: Path, output: Path) -> None:
    """Full-quality master (CRF 12, slow, 320k AAC)."""
    run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            picture.name,
            "-i",
            music,
            "-map",
            "0:v",
            "-map",
            "1:a",
            "-c:v",
            "libx264",
            "-preset",
            "slow",
            "-crf",
            "12",
            "-pix_fmt",
            "yuv420p",
            "-c:a",
            "aac",
            "-b:a",
            "320k",
            "-shortest",
            "-movflags",
            "+faststart",
            output,
        ]
    )


def encode_compressed(picture: Path, music: Path, output: Path, max_mb: float) -> None:
    """Two-pass H.264 + AAC sized cleanly under max_mb (preset slow, faststart)."""
    probe = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "csv=p=0",
            picture.name,
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    duration = float(probe.stdout.strip())
    audio_kbps = 192
    video_kbps = int(max_mb * 8192 / duration - audio_kbps)
    common = [
        "-i",
        picture.name,
        "-i",
        music,
        "-map",
        "0:v",
        "-map",
        "1:a",
        "-c:v",
        "libx264",
        "-preset",
        "slow",
        "-b:v",
        f"{video_kbps}k",
        "-pix_fmt",
        "yuv420p",
        "-shortest",
    ]
    null_sink = "NUL" if os.name == "nt" else "/dev/null"

    run(["ffmpeg", "-v", "error", "-y", *common, "-pass", "1", "-passlogfile", "pass", "-an", "-f", "mp4", null_sink])
    run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            *common,
            "-pass",
            "2",
            "-passlogfile",
            "pass",
            "-c:a",
            "aac",
            "-b:a",
            f"{audio_kbps}k",
            "-movflags",
            "+faststart",
            output,
        ]
    )


def main() -> None:
    music = Path(sys.argv[1]).resolve()
    font = Path(sys.argv[2]).resolve()
    work = Path(sys.argv[3]).resolve()
    output = Path(sys.argv[4]).resolve()
    max_mb = float(sys.argv[5])
    sources = resolve_sources(sys.argv[6:])

    total_seconds = sum(item[2] for item in TIMELINE)
    print(f"Timeline total: {total_seconds:.2f} s across {len(TIMELINE)} shots")

    work.mkdir(parents=True, exist_ok=True)
    output.parent.mkdir(parents=True, exist_ok=True)
    os.chdir(work)
    shutil.copy(font, work / font.name)

    segment_files = [
        render_segment(index, item, sources, font.name, work)
        for index, item in enumerate(TIMELINE)
    ]
    picture = join_segments(segment_files, work)

    full_output = output.with_name(f"{output.stem}_full{output.suffix}")
    print(f"Encoding full master -> {full_output}")
    encode_full(picture, music, full_output)
    print(f"Encoding compressed (<={max_mb:.0f} MB) -> {output}")
    encode_compressed(picture, music, output, max_mb)


if __name__ == "__main__":
    main()
