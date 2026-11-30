"""Assemble the "Hearth and Steel" v2 marketing trailer from WorldActionDirector raw takes.

Reads exact shot timings (song_in, song_out, lead_in) directly from tests/promo/world_action_shots_*.gd.
Each raw shot inside a .avi capture is laid out back-to-back as:
    SETTLE_SECONDS (2.0 s) + lead_in + (song_out - song_in) + TAIL_SECONDS (0.5 s).

Editing language (new vs v1):
- Zero tpad frame freezes, zero fadewhite flashes, live action on frame 1 (no black fade-in).
- Razor-sharp beat-locked hard cuts via ffmpeg concat, plus 3 micro whip-slides on peak aerial/action
  transitions and 1 gentle starry dissolve into the title shot (using real tail + lead_in frames).
- Act-specific filmic grading with lifted night shadows so moonlit combat & stargazing stay readable.
- Clean title "Ascendancy" (IM FELL English, no tagline) fading in at 173.9 s, gentle fade-out at end.

Usage:
    python tools_src/cut_world_action.py [--table-dir=<dir>] <music.ogg> <font.ttf> <work_dir> <out_full.mp4> <out_small.mp4> <raw.avi>=<shot,shot,...>[@<cues.txt|table_dir>] ...

Cue files:
    Each raw .avi may carry an explicit '@<cues.txt>' (or auto-discovered '<avi_stem>.cues.txt' /
    '<raw.avi>.cues.txt') with lines '<shot_name> <settle_end_seconds>'. When present, each shot's
    song window starts at (settle_end_seconds + lead_in); otherwise falls back to summed durations.
"""

from dataclasses import dataclass
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

PROMO_DIR = Path(__file__).resolve().parent.parent / "tests" / "promo"
SHOT_FILES = (
    "world_action_shots_a.gd",
    "world_action_shots_b.gd",
    "world_action_shots_c.gd",
    "world_action_shots_d.gd",
    "world_action_shots_e.gd",
)

SETTLE_SECONDS = 2.0
TAIL_SECONDS = 0.5
WIDTH = 1920
HEIGHT = 1080
FPS = 60
AUDIO_KBPS = 320
SMALL_TARGET_MB = 90.0
## Versão para WhatsApp (aceita até ~180 MB; mandar como documento para não recomprimir).
WHATSAPP_TARGET_MB = 170.0
## Leve a 30 qps: o mesmo tamanho com o dobro de bits por quadro (60 qps pixelava).
SMALL_FPS = 30
## Cenas de noite pixelavam: aq-mode 3 dá bits às áreas escuras.
X264_TUNING = "aq-mode=3:aq-strength=0.9:deblock=-1,-1:psy-rd=1.0,0.15"

TITLE_TEXT = "Ascendancy"
TITLE_SONG_START = 173.9
TITLE_FADE_SECONDS = 1.4
END_FADE_SECONDS = 2.4

# Disjoint transition pairs: first_shot_name -> (xfade_transition, overlap_seconds).
# Every overlap uses half from clip A's 0.5s tail and half from clip B's lead_in (zero freezes).
TRANSITION_PAIRS: dict[str, tuple[str, float]] = {
    "turbo_ignite": ("smoothleft", 0.12),
    "burning_timber": ("smoothright", 0.12),
    "opera_turbo_bank": ("smoothleft", 0.12),
    "milky_way_meteors": ("fade", 0.70),
}

# Act-specific filmic grading (engine now lifts cinematic night lighting, so curves stay subtle).
ACT_GRADES: dict[str, str] = {
    "act1_peace": (
        "eq=contrast=1.04:saturation=1.08:gamma=1.01,"
        "colorbalance=rs=0.02:gs=0.01:bs=-0.02,"
        "vignette=PI/9"
    ),
    "act2_eclipse": (
        "eq=contrast=1.05:saturation=1.10:gamma=1.02,"
        "vignette=PI/8"
    ),
    "act3_action": (
        "eq=contrast=1.05:saturation=1.09:gamma=1.02,"
        "vignette=PI/8"
    ),
    "act4_opera": (
        "eq=contrast=1.07:saturation=1.12:gamma=1.01,"
        "vignette=PI/8"
    ),
    "act5_stars": (
        "eq=contrast=1.05:saturation=1.08:gamma=1.02,"
        "colorbalance=bh=0.02,"
        "vignette=PI/9"
    ),
}


@dataclass(frozen=True)
class ShotSpec:
    name: str
    song_in: float
    song_out: float
    lead_in: float

    @property
    def song_duration(self) -> float:
        return self.song_out - self.song_in

    @property
    def raw_duration(self) -> float:
        return SETTLE_SECONDS + self.lead_in + self.song_duration + TAIL_SECONDS


def read_shot_specs(table_dir: Path = PROMO_DIR) -> list[ShotSpec]:
    """Parse all shots in table order from world_action_shots_*.gd inside table_dir."""
    block_pattern = re.compile(
        r'"name":\s*"(\w+)"[\s\S]*?'
        r'"song_in":\s*([\d.]+)[\s\S]*?'
        r'"song_out":\s*([\d.]+)([\s\S]*?)"cameras":',
    )
    lead_pattern = re.compile(r'"lead_in":\s*([\d.]+)')
    specs: list[ShotSpec] = []

    for filename in SHOT_FILES:
        file_path = table_dir / filename
        if not file_path.exists():
            continue
        text = file_path.read_text(encoding="utf-8")
        for match in block_pattern.finditer(text):
            lead_match = lead_pattern.search(match.group(4))
            lead_in = float(lead_match.group(1)) if lead_match else 0.0
            specs.append(
                ShotSpec(
                    name=match.group(1),
                    song_in=float(match.group(2)),
                    song_out=float(match.group(3)),
                    lead_in=lead_in,
                )
            )

    if not specs:
        raise RuntimeError(f"No shots parsed from {table_dir}")

    return specs


def read_cue_file(cue_path: Path) -> dict[str, float]:
    """Read '<shot_name> <settle_end_seconds>' lines written by WorldActionDirector --cues."""
    cues: dict[str, float] = {}

    for raw_line in cue_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) >= 2:
            cues[parts[0]] = float(parts[1])

    return cues


def auto_cue_path(avi_path: Path) -> Path | None:
    """Look for '<avi_stem>.cues.txt' or '<avi_name>.cues.txt' next to a raw .avi capture."""
    candidates = (
        avi_path.with_suffix(".cues.txt"),
        avi_path.with_name(f"{avi_path.name}.cues.txt"),
    )
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    return None


def resolve_sources(
    captures: list[str],
    default_table_dir: Path,
) -> tuple[dict[str, tuple[Path, float]], dict[str, ShotSpec]]:
    """Map shot_name -> (raw_avi_path, settle_end_seconds) and recorded ShotSpec per raw capture.

    Capture arg syntax: '<raw.avi>=<shot1,shot2,...>[@<cues.txt|table_dir>][@<table_dir>]'.
    - If a cue file is given (or auto-discovered next to the .avi), settle_end = cues[name].
    - Otherwise falls back to summing fixed raw durations + SETTLE_SECONDS.
    """
    cache: dict[Path, dict[str, ShotSpec]] = {}
    sources: dict[str, tuple[Path, float]] = {}
    recorded_specs: dict[str, ShotSpec] = {}

    for entry in captures:
        raw_path, rest = entry.rsplit("=", 1)
        resolved = Path(raw_path).resolve()
        parts = rest.split("@")
        names_text = parts[0]
        table_dir = default_table_dir
        cue_path: Path | None = None

        for extra in parts[1:]:
            extra_path = Path(extra).resolve()
            if extra_path.is_dir():
                table_dir = extra_path
            else:
                cue_path = extra_path

        if cue_path is None:
            cue_path = auto_cue_path(resolved)

        cues = read_cue_file(cue_path) if cue_path is not None else None

        if table_dir not in cache:
            cache[table_dir] = {spec.name: spec for spec in read_shot_specs(table_dir)}
        table_specs = cache[table_dir]
        cursor = 0.0

        for raw_name in names_text.split(","):
            name = raw_name.strip()
            if name not in table_specs:
                raise KeyError(f"Unknown shot '{name}' in '{entry}' (table_dir={table_dir})")
            if cues is not None:
                if name not in cues:
                    raise KeyError(f"Shot '{name}' missing from cue file '{cue_path}'")
                settle_end = cues[name]
            else:
                settle_end = cursor + SETTLE_SECONDS
                cursor += table_specs[name].raw_duration
            sources[name] = (resolved, settle_end)
            recorded_specs[name] = table_specs[name]

    return sources, recorded_specs


def grade_for_time(song_in: float) -> str:
    """Choose the act color grade for a shot's song_in timestamp."""
    if song_in < 48.0:
        return ACT_GRADES["act1_peace"]
    if song_in < 65.0:
        return ACT_GRADES["act2_eclipse"]
    if song_in < 124.0:
        return ACT_GRADES["act3_action"]
    if song_in < 154.5:
        return ACT_GRADES["act4_opera"]
    return ACT_GRADES["act5_stars"]


def title_filter(font_filename: str, local_start: float) -> str:
    """Clean centered title 'Ascendancy' (no tagline) fading gently into the clear starry sky."""
    alpha = (
        f"if(lt(t\\,{local_start:.3f})\\,0\\,"
        f"min(1\\,(t-{local_start:.3f})/{TITLE_FADE_SECONDS:.3f}))"
    )
    return (
        f"drawtext=fontfile='{font_filename}':text='{TITLE_TEXT}':fontsize=148:"
        f"fontcolor=0xFFF6E8:alpha={alpha}:"
        f"shadowcolor=0x040712@0.85:shadowx=0:shadowy=4:"
        f"x=(w-text_w)/2:y=h*0.20"
    )


def run_ffmpeg(command: list[str], cwd: Path) -> None:
    subprocess.run([str(arg) for arg in command], cwd=cwd, check=True)


def render_clip(
    spec: ShotSpec,
    source: tuple[Path, float],
    trim_before: float,
    trim_after: float,
    font_filename: str,
    is_final: bool,
    output_name: str,
    work_dir: Path,
) -> Path:
    """Extract and grade one shot window (exact frames, zero tpad freezing)."""
    capture, settle_end = source
    if trim_before > spec.lead_in + 1e-6:
        raise ValueError(f"Shot '{spec.name}' lead_in ({spec.lead_in}s) < trim_before ({trim_before}s)")
    if trim_after > TAIL_SECONDS + 1e-6:
        raise ValueError(f"Shot '{spec.name}' TAIL ({TAIL_SECONDS}s) < trim_after ({trim_after}s)")

    start_sec = settle_end + spec.lead_in - trim_before
    clip_duration = spec.song_duration + trim_before + trim_after
    filters = [
        f"scale={WIDTH}:{HEIGHT}:flags=lanczos",
        f"fps={FPS}",
        grade_for_time(spec.song_in),
    ]

    if is_final:
        title_local_start = max(0.0, (TITLE_SONG_START - spec.song_in) + trim_before)
        filters.append(title_filter(font_filename, title_local_start))
        fade_start = max(0.0, clip_duration - END_FADE_SECONDS)
        filters.append(f"fade=t=out:st={fade_start:.3f}:d={END_FADE_SECONDS:.3f}")

    run_ffmpeg(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-ss",
            f"{start_sec:.4f}",
            "-t",
            f"{clip_duration:.4f}",
            "-i",
            str(capture),
            "-vf",
            ",".join(filters),
            "-r",
            str(FPS),
            "-video_track_timescale",
            "60000",
            "-an",
            "-c:v",
            "libx264",
            "-crf",
            "10",
            "-preset",
            "fast",
            "-pix_fmt",
            "yuv420p",
            output_name,
        ],
        cwd=work_dir,
    )
    return work_dir / output_name


def render_pair(
    index: int,
    first: ShotSpec,
    second: ShotSpec,
    transition: str,
    overlap: float,
    sources: dict[str, tuple[Path, float]],
    font_filename: str,
    second_is_final: bool,
    work_dir: Path,
) -> Path:
    """Blend two adjacent shots with an exact-duration micro-whip or starry dissolve."""
    half = overlap / 2.0
    part_a = render_clip(
        first,
        sources[first.name],
        0.0,
        half,
        font_filename,
        False,
        f"tmp_{index:02d}_a_{first.name}.mp4",
        work_dir,
    )
    part_b = render_clip(
        second,
        sources[second.name],
        half,
        0.0,
        font_filename,
        second_is_final,
        f"tmp_{index:02d}_b_{second.name}.mp4",
        work_dir,
    )
    out_name = f"seg_{index:02d}_{first.name}__{second.name}.mp4"
    offset = first.song_duration - half
    expected_duration = first.song_duration + second.song_duration

    run_ffmpeg(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            part_a.name,
            "-i",
            part_b.name,
            "-filter_complex",
            (
                f"[0:v][1:v]xfade=transition={transition}:"
                f"duration={overlap:.4f}:offset={offset:.4f},format=yuv420p[v]"
            ),
            "-map",
            "[v]",
            "-t",
            f"{expected_duration:.4f}",
            "-r",
            str(FPS),
            "-video_track_timescale",
            "60000",
            "-an",
            "-c:v",
            "libx264",
            "-crf",
            "10",
            "-preset",
            "fast",
            "-pix_fmt",
            "yuv420p",
            out_name,
        ],
        cwd=work_dir,
    )
    return work_dir / out_name


def build_segments(
    specs: list[ShotSpec],
    sources: dict[str, tuple[Path, float]],
    font_filename: str,
    work_dir: Path,
) -> list[Path]:
    """Render all timeline segments (hard-cut singletons + 4 paired transitions)."""
    segments: list[Path] = []
    shot_index = 0
    seg_index = 0
    total_shots = len(specs)

    while shot_index < total_shots:
        spec = specs[shot_index]
        has_pair = spec.name in TRANSITION_PAIRS and shot_index + 1 < total_shots

        if has_pair:
            next_spec = specs[shot_index + 1]
            transition, overlap = TRANSITION_PAIRS[spec.name]
            segments.append(
                render_pair(
                    seg_index,
                    spec,
                    next_spec,
                    transition,
                    overlap,
                    sources,
                    font_filename,
                    shot_index + 1 == total_shots - 1,
                    work_dir,
                )
            )
            shot_index += 2
        else:
            segments.append(
                render_clip(
                    spec,
                    sources[spec.name],
                    0.0,
                    0.0,
                    font_filename,
                    shot_index == total_shots - 1,
                    f"seg_{seg_index:02d}_{spec.name}.mp4",
                    work_dir,
                )
            )
            shot_index += 1

        seg_index += 1

    return segments


def concat_segments(segments: list[Path], work_dir: Path) -> Path:
    """Lossless stream-copy concat of all uniform 1080p60 segments."""
    concat_file = work_dir / "concat_list.txt"
    lines = [f"file '{segment.name}'\n" for segment in segments]
    concat_file.write_text("".join(lines), encoding="utf-8")
    picture = work_dir / "picture.mp4"

    run_ffmpeg(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-f",
            "concat",
            "-safe",
            "0",
            "-i",
            concat_file.name,
            "-c",
            "copy",
            picture.name,
        ],
        cwd=work_dir,
    )
    return picture


def probe_duration(video_path: Path, cwd: Path) -> float:
    result = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "csv=p=0",
            str(video_path),
        ],
        cwd=cwd,
        capture_output=True,
        text=True,
        check=True,
    )
    return float(result.stdout.strip())


def encode_full(picture: Path, music: Path, output: Path, work_dir: Path) -> None:
    """Full-quality 1080p60 master (x264 CRF 12, slow, AAC 320k)."""
    run_ffmpeg(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            picture.name,
            "-i",
            str(music),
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
            f"{AUDIO_KBPS}k",
            "-shortest",
            "-movflags",
            "+faststart",
            str(output),
        ],
        cwd=work_dir,
    )


def encode_small(
    picture: Path, music: Path, output: Path, work_dir: Path, target_mb: float, fps: int
) -> None:
    """Two-pass 1080p delivery sized to target_mb (AAC 320k); fps 0 keeps the source rate."""
    duration = probe_duration(picture, work_dir)
    video_kbps = max(1000, int(target_mb * 8192.0 / duration - AUDIO_KBPS))
    rate = ["-r", str(fps)] if fps else []
    null_sink = "NUL" if os.name == "nt" else "/dev/null"
    common = [
        "-i",
        picture.name,
        "-i",
        str(music),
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
        *rate,
        "-x264-params",
        X264_TUNING,
        "-pix_fmt",
        "yuv420p",
        "-shortest",
    ]

    run_ffmpeg(
        ["ffmpeg", "-v", "error", "-y", *common, "-pass", "1", "-passlogfile", "pass2", "-an", "-f", "mp4", null_sink],
        cwd=work_dir,
    )
    run_ffmpeg(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            *common,
            "-pass",
            "2",
            "-passlogfile",
            "pass2",
            "-c:a",
            "aac",
            "-b:a",
            f"{AUDIO_KBPS}k",
            "-movflags",
            "+faststart",
            str(output),
        ],
        cwd=work_dir,
    )


def parse_cli(argv: list[str]) -> tuple[Path, list[str]]:
    """Extract optional --table-dir=<dir> anywhere in argv and return (table_dir, positional)."""
    table_dir = PROMO_DIR
    positional: list[str] = []

    for arg in argv:
        if arg.startswith("--table-dir="):
            table_dir = Path(arg.split("=", 1)[1]).resolve()
        else:
            positional.append(arg)

    return table_dir, positional


def main() -> None:
    default_table_dir, positional = parse_cli(sys.argv[1:])
    if len(positional) < 6:
        raise SystemExit(
            "Usage: cut_world_action.py [--table-dir=<dir>] <music.ogg> <font.ttf> <work_dir> "
            "<out_full.mp4> <out_small.mp4> <raw.avi>=<shot,shot,...>[@<table_dir>] ..."
        )

    music = Path(positional[0]).resolve()
    font = Path(positional[1]).resolve()
    work_dir = Path(positional[2]).resolve()
    out_full = Path(positional[3]).resolve()
    out_small = Path(positional[4]).resolve()
    captures = positional[5:]

    timeline_order = read_shot_specs(default_table_dir)
    sources, recorded_specs = resolve_sources(captures, default_table_dir)
    missing = [spec.name for spec in timeline_order if spec.name not in sources]
    if missing:
        raise RuntimeError(f"Missing shots in raw captures: {', '.join(missing)}")

    # Use each shot's recorded ShotSpec (lead_in matches the exact .avi take that recorded it).
    specs = [recorded_specs[spec.name] for spec in timeline_order]
    total_seconds = sum(spec.song_duration for spec in specs)
    print(f"Timeline: {len(specs)} shots, {total_seconds:.2f} s total")

    work_dir.mkdir(parents=True, exist_ok=True)
    out_full.parent.mkdir(parents=True, exist_ok=True)
    out_small.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(font, work_dir / font.name)

    segments = build_segments(specs, sources, font.name, work_dir)
    picture = concat_segments(segments, work_dir)

    print(f"Encoding full master (CRF 12) -> {out_full}")
    encode_full(picture, music, out_full, work_dir)
    print(f"Encoding compressed (~{SMALL_TARGET_MB:.0f} MB, <98 MB, {SMALL_FPS} fps) -> {out_small}")
    encode_small(picture, music, out_small, work_dir, SMALL_TARGET_MB, SMALL_FPS)
    out_whatsapp = out_small.with_name(out_small.stem.removesuffix("_leve") + "_whatsapp.mp4")
    print(f"Encoding WhatsApp (~{WHATSAPP_TARGET_MB:.0f} MB, 60 fps) -> {out_whatsapp}")
    encode_small(picture, music, out_whatsapp, work_dir, WHATSAPP_TARGET_MB, 0)


if __name__ == "__main__":
    main()
