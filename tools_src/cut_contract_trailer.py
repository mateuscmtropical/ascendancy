"""Cut "The Contract" pure-gameplay promo trailer onto an approved music track.

Analyzes the music with librosa (tempo, beat grid, strong onset impacts, dip
near 50 s, and final hit), resolves a beat-snapped edit plan over raw 1080p60
MJPEG takes, renders uniform hard-cut gameplay segments (no letterbox, grain,
wipes, or flashes; HUD intact), encodes _full, _leve, and _whatsapp 1080p60
MP4s, and prints a per-second motion + audio peak quality report.

Usage:
    python tools_src/cut_contract_trailer.py --music promo_contrato.m4a \\
        --takes takes_dir --cues cues.json (per shot: useful_start, seconds, optional "file", default <shot>.avi) --plan tools_src/contract_edit_plan.json \\
        --fonts fonts_dir --work work_dir --out out/the_contract

Optional: --analyze-only stops after writing <work>/beats.json.
Plan targets: "beats": N, or "until": "dip" | "impact:<k>" (0-based) | "end".
"""

from __future__ import annotations

import argparse, json, os, shutil, subprocess
from pathlib import Path

import librosa
import numpy as np

WIDTH, HEIGHT, FPS, AUDIO_KBPS = 1920, 1080, 60, 320
ANALYSIS_SR, HOP_LENGTH = 22050, 512
PUNCH_ZOOM, PUNCH_FRAMES = 0.06, 8
TITLE_TEXT, FONT_NAME = "ASCENDANCY", "IMFellEnglish-Regular.ttf"
LEVE_TARGET_MB, WHATSAPP_TARGET_MB = 90.0, 170.0
MOTION_FPS, MOTION_W, MOTION_H = 10, 160, 90
SEG_ENCODE = ["-r", str(FPS), "-video_track_timescale", "60000", "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "10", "-pix_fmt", "yuv420p"]


def run_cmd(cmd: list[str], cwd: Path | None = None) -> None:
    """Run a command and fail fast on non-zero exit."""
    subprocess.run(cmd, cwd=cwd, check=True)


def probe_duration(path: Path) -> float:
    """Return media duration in seconds via ffprobe."""
    cmd = ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)]
    return float(subprocess.run(cmd, capture_output=True, text=True, check=True).stdout.strip())


def detect_impacts(onset_env: np.ndarray, times: np.ndarray) -> list[dict]:
    """Find strong, well-spaced onset peaks representing major musical impacts."""
    fps = ANALYSIS_SR / HOP_LENGTH
    wait, pre_max, pre_avg = max(1, int(1.5 * fps)), max(1, int(0.35 * fps)), max(1, int(0.75 * fps))
    std = float(np.std(onset_env))
    peaks = np.array([], dtype=int)
    for factor in (1.25, 0.6):
        peaks = librosa.util.peak_pick(
            onset_env, pre_max=pre_max, post_max=pre_max,
            pre_avg=pre_avg, post_avg=pre_avg, delta=factor * std, wait=wait,
        )
        if len(peaks) >= 4:
            break
    if len(peaks) > 16:
        peaks = np.sort(peaks[np.argsort(onset_env[peaks])[-16:]])
    return [
        {"index": i, "time": round(float(times[p]), 4), "strength": round(float(onset_env[p]), 4)}
        for i, p in enumerate(peaks)
    ]


def detect_dip(y: np.ndarray, duration: float) -> tuple[float, float]:
    """Locate the near-silent dip near 50 s; return (dip_start_s, dip_min_s)."""
    rms = librosa.feature.rms(y=y, frame_length=2048, hop_length=HOP_LENGTH)[0]
    times = librosa.frames_to_time(np.arange(len(rms)), sr=ANALYSIS_SR, hop_length=HOP_LENGTH)
    win = max(3, int(0.25 * ANALYSIS_SR / HOP_LENGTH))
    smooth = np.convolve(rms, np.ones(win) / win, mode="same")

    lo, hi = max(0.0, min(45.0, duration * 0.45)), min(duration, max(55.0, duration * 0.6))
    indices = np.flatnonzero((times >= lo) & (times <= hi))
    if not len(indices):
        mid = round(duration * 0.5, 4)
        return mid, mid

    min_pos = int(indices[int(np.argmin(smooth[indices]))])
    thresh = float(smooth[min_pos] + 0.2 * (np.median(smooth[indices]) - smooth[min_pos]))
    start_pos = min_pos
    while start_pos > indices[0] and smooth[start_pos - 1] <= thresh:
        start_pos -= 1
    return round(float(times[start_pos]), 4), round(float(times[min_pos]), 4)


def detect_final_hit(y: np.ndarray, onset_env: np.ndarray, times: np.ndarray, duration: float) -> float:
    """Locate the final big musical hit right before the ending fade to silence."""
    rms = librosa.feature.rms(y=y, frame_length=2048, hop_length=HOP_LENGTH)[0]
    loud = np.flatnonzero(rms >= 0.12 * float(np.max(rms)))
    last_loud_t = float(times[min(int(loud[-1]), len(times) - 1)]) if len(loud) else duration - 2.5
    indices = np.flatnonzero((times >= max(0.0, last_loud_t - 2.5)) & (times <= min(duration, last_loud_t + 0.15)))
    if not len(indices):
        return round(max(0.0, duration - 3.5), 4)
    return round(float(times[int(indices[int(np.argmax(onset_env[indices]))])]), 4)


def build_beat_grid(beats: list[float], beat_period: float, duration: float) -> list[float]:
    """Build a monotonic beat grid starting at 0.0 s and extending past duration."""
    grid = list(beats) or [0.0]
    while grid[0] - beat_period > 0.25 * beat_period:
        grid.insert(0, round(grid[0] - beat_period, 4))
    if grid[0] > 0.05:
        grid.insert(0, 0.0)
    else:
        grid[0] = 0.0
    while grid[-1] < duration + 4.0 * beat_period:
        grid.append(round(grid[-1] + beat_period, 4))
    return grid


def snap_idx(target_t: float, grid: list[float]) -> int:
    """Return index of the beat in grid closest to target_t."""
    return int(np.argmin(np.abs(np.asarray(grid) - target_t)))


def analyze_music(music_path: Path, work_dir: Path) -> dict:
    """Run librosa beat/onset/dip/final-hit analysis and write <work>/beats.json."""
    wav_path = work_dir / "music_analysis.wav"
    run_cmd(["ffmpeg", "-v", "error", "-y", "-i", str(music_path), "-ac", "1", "-ar", str(ANALYSIS_SR), str(wav_path)])

    y, _ = librosa.load(str(wav_path), sr=ANALYSIS_SR, mono=True)
    duration = probe_duration(music_path)
    onset_env = librosa.onset.onset_strength(y=y, sr=ANALYSIS_SR, hop_length=HOP_LENGTH)
    onset_times = librosa.frames_to_time(np.arange(len(onset_env)), sr=ANALYSIS_SR, hop_length=HOP_LENGTH)

    tempo_raw, beat_frames = librosa.beat.beat_track(y=y, sr=ANALYSIS_SR, onset_envelope=onset_env, hop_length=HOP_LENGTH)
    tempo = float(np.atleast_1d(tempo_raw)[0])
    beat_period = 60.0 / tempo if tempo > 0 else 0.5
    beat_times = [round(float(t), 4) for t in librosa.frames_to_time(beat_frames, sr=ANALYSIS_SR, hop_length=HOP_LENGTH)]
    grid = build_beat_grid(beat_times, beat_period, duration)

    impacts = detect_impacts(onset_env, onset_times)
    dip_start, dip_min = detect_dip(y, duration)
    dip_beat = grid[snap_idx(dip_start, grid)]
    final_hit_raw = detect_final_hit(y, onset_env, onset_times, duration)
    final_hit = grid[snap_idx(final_hit_raw, grid)]

    step = max(1, int(round((ANALYSIS_SR / HOP_LENGTH) / 10.0)))
    analysis = {
        "music": str(music_path), "duration": round(duration, 4),
        "tempo_bpm": round(tempo, 2), "beat_period": round(beat_period, 4),
        "num_beats": len(beat_times), "beats": beat_times, "beat_grid": grid,
        "onset_10hz": [round(float(v), 4) for v in onset_env[::step]],
        "impacts": impacts, "dip_start": dip_start, "dip_min": dip_min,
        "dip_beat": round(dip_beat, 4), "final_hit_raw": final_hit_raw, "final_hit": round(final_hit, 4),
    }
    (work_dir / "beats.json").write_text(json.dumps(analysis, indent=2), encoding="utf-8")

    print(f"[beats] tempo={tempo:.1f} BPM ({beat_period:.3f}s/beat), beats={len(beat_times)}, duration={duration:.2f}s")
    print(f"[beats] dip={dip_start:.2f}s (min {dip_min:.2f}s, beat {dip_beat:.2f}s), final_hit={final_hit:.2f}s")
    print("[beats] impacts: " + ", ".join(f"{imp['index']}:{imp['time']:.2f}s" for imp in impacts))
    return analysis


def resolve_target_idx(until: str, analysis: dict) -> tuple[int, int]:
    """Resolve an 'until' specifier to (end_beat_idx, default_freeze_beats)."""
    grid = analysis["beat_grid"]
    if until == "dip":
        return snap_idx(analysis["dip_beat"], grid), 1
    if until == "end":
        return snap_idx(analysis["final_hit"], grid), 0
    if until.startswith("impact:"):
        k = int(until.split(":", 1)[1])
        impacts = analysis["impacts"]
        if not 0 <= k < len(impacts):
            raise ValueError(f"Unknown {until!r}; valid impact indices: 0..{len(impacts) - 1}")
        return snap_idx(impacts[k]["time"], grid), 0
    raise ValueError(f"Unsupported 'until' value: {until!r} (expected dip, impact:<k>, or end)")


def resolve_plan(plan: list[dict], cues: dict, analysis: dict) -> tuple[list[dict], int]:
    """Resolve plan segments onto the beat grid with frame-exact timing and title length."""
    grid = analysis["beat_grid"]
    total_frames = int(round(analysis["duration"] * FPS))
    cursor_idx, resolved = 0, []

    for idx, entry in enumerate(plan):
        shot = entry["shot"]
        if shot not in cues:
            raise KeyError(f"Segment {idx}: shot {shot!r} missing from cues.json")
        if "until" in entry:
            end_idx, auto_freeze = resolve_target_idx(entry["until"], analysis)
            freeze_beats = int(entry.get("freeze_beats", auto_freeze))
        elif "beats" in entry:
            end_idx, freeze_beats = cursor_idx + int(round(float(entry["beats"]))), int(entry.get("freeze_beats", 0))
        else:
            raise ValueError(f"Segment {idx} ({shot}) must specify 'beats' or 'until'")
        if end_idx <= cursor_idx or end_idx + freeze_beats >= len(grid):
            raise ValueError(f"Segment {idx} ({shot}): invalid beat range {cursor_idx}..{end_idx + freeze_beats}")

        freeze_end_idx = end_idx + freeze_beats
        start_t, live_end_t, freeze_end_t = grid[cursor_idx], grid[end_idx], grid[freeze_end_idx]
        start_f, live_end_f, freeze_end_f = (int(round(t * FPS)) for t in (start_t, live_end_t, freeze_end_t))
        live_frames, freeze_frames = max(1, live_end_f - start_f), max(0, freeze_end_f - live_end_f)

        speed, in_offset = float(entry.get("speed", 1.0)), float(entry.get("in", 0.0))
        cue = cues[shot]
        src_start, src_dur = float(cue["useful_start"]) + in_offset, (live_frames / FPS) * speed
        if in_offset + src_dur > float(cue["seconds"]) + 0.05:
            print(f"[warn] seg {idx:02d} ({shot}): needs {in_offset + src_dur:.2f}s > cue {cue['seconds']:.2f}s")

        resolved.append({
            "index": idx, "shot": shot, "file": cue.get("file", f"{shot}.avi"), "start_t": start_t, "end_t": freeze_end_t,
            "src_start": src_start, "src_dur": src_dur, "speed": speed,
            "punch": bool(entry.get("punch", False)), "live_frames": live_frames, "freeze_frames": freeze_frames,
        })
        cursor_idx = freeze_end_idx

    last_frame = int(round(grid[cursor_idx] * FPS))
    if last_frame >= total_frames:
        print(f"[warn] plan ends at {last_frame / FPS:.2f}s >= song duration {analysis['duration']:.2f}s")
    title_frames = max(FPS, total_frames - last_frame)

    for seg in resolved:
        flags = (f" speed={seg['speed']}" if abs(seg["speed"] - 1.0) > 1e-3 else "") + (" punch" if seg["punch"] else "") + (f" +freeze({seg['freeze_frames']}f)" if seg["freeze_frames"] else "")
        print(f"[plan] {seg['index']:02d} {seg['shot']:14s} {seg['start_t']:6.2f}s -> {seg['end_t']:6.2f}s{flags}")
    print(f"[plan] -- {TITLE_TEXT:14s} {last_frame / FPS:6.2f}s -> {(last_frame + title_frames) / FPS:6.2f}s (black)")
    return resolved, title_frames


def punch_filters() -> list[str]:
    """Quick 6% zoom punch-in on beat 0 easing out to 1.00 over ~8 frames."""
    dur = PUNCH_FRAMES / FPS
    zoom = f"if(lt(t,{dur:.5f}),1+{PUNCH_ZOOM:.4f}*(1-t/{dur:.5f})*(1-t/{dur:.5f}),1)"
    return [
        f"scale=w='trunc({WIDTH}*({zoom})/2)*2':h='trunc({HEIGHT}*({zoom})/2)*2':eval=frame",
        f"crop={WIDTH}:{HEIGHT}:x='(iw-{WIDTH})/2':y='(ih-{HEIGHT})/2'",
    ]


def render_segment(seg: dict, takes_dir: Path, work_dir: Path) -> Path:
    """Render one beat-locked 1080p60 segment (pure gameplay, optional slow-mo/punch/freeze)."""
    take_path = takes_dir / seg["file"]  # a recording batch holds several shots; cues say which file
    if not take_path.exists():
        raise FileNotFoundError(f"Missing take file: {take_path}")

    out_path = work_dir / f"seg_{seg['index']:02d}_{seg['shot']}.mp4"
    speed = seg["speed"]
    if speed < 0.999:
        filters = [f"setpts=(PTS-STARTPTS)/{speed:.6f}", f"minterpolate=fps={FPS}:mi_mode=blend"]
    elif speed > 1.001:
        filters = [f"setpts=(PTS-STARTPTS)/{speed:.6f}", f"fps={FPS}"]
    else:
        filters = ["setpts=PTS-STARTPTS", f"fps={FPS}"]

    if seg["punch"]:
        filters.extend(punch_filters())
    filters.append(f"trim=end_frame={seg['live_frames']},setpts=PTS-STARTPTS")
    if seg["freeze_frames"] > 0:
        filters.append(f"tpad=stop_mode=clone:stop_duration={(seg['freeze_frames'] + 2) / FPS:.4f}")
    filters.append("format=yuv420p")

    total_frames = seg["live_frames"] + seg["freeze_frames"]
    run_cmd([
        "ffmpeg", "-v", "error", "-y", "-ss", f"{seg['src_start']:.4f}", "-t", f"{seg['src_dur'] + 0.35:.4f}",
        "-i", str(take_path), "-vf", ",".join(filters), "-frames:v", str(total_frames), *SEG_ENCODE, out_path.name,
    ], cwd=work_dir)
    return out_path


def render_title(frames: int, work_dir: Path) -> Path:
    """Render black end card with 'ASCENDANCY' (IM FELL) fading in over black."""
    out_path = work_dir / "seg_title.mp4"
    vf = f"drawtext=fontfile='{FONT_NAME}':text='{TITLE_TEXT}':fontsize=148:fontcolor=white:x=(w-text_w)/2:y=(h-text_h)/2:alpha='min(1,t/1.0)',format=yuv420p"
    run_cmd([
        "ffmpeg", "-v", "error", "-y", "-f", "lavfi",
        "-i", f"color=c=black:s={WIDTH}x{HEIGHT}:r={FPS}:d={(frames + 2) / FPS:.4f}",
        "-vf", vf, "-frames:v", str(frames), *SEG_ENCODE, out_path.name,
    ], cwd=work_dir)
    return out_path


def concat_picture(segment_paths: list[Path], work_dir: Path) -> Path:
    """Lossless stream-copy concat of all uniform 1080p60 segments."""
    list_file = work_dir / "concat.txt"
    list_file.write_text("".join(f"file '{p.name}'\n" for p in segment_paths), encoding="utf-8")
    picture = work_dir / "picture.mp4"
    run_cmd(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", list_file.name, "-c", "copy", picture.name], cwd=work_dir)
    return picture


def encode_full(picture: Path, music: Path, out_path: Path, work_dir: Path) -> None:
    """Encode 1080p60 master (CRF 12, slow, AAC 320k, +faststart)."""
    run_cmd([
        "ffmpeg", "-v", "error", "-y", "-i", picture.name, "-i", str(music),
        "-map", "0:v", "-map", "1:a", "-c:v", "libx264", "-preset", "slow", "-crf", "12",
        "-r", str(FPS), "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", f"{AUDIO_KBPS}k",
        "-shortest", "-movflags", "+faststart", str(out_path),
    ], cwd=work_dir)


def encode_two_pass(
    picture: Path, music: Path, out_path: Path, target_mb: float,
    work_dir: Path, pass_tag: str, x264_params: str | None = None,
) -> None:
    """Encode two-pass 1080p60 deliverable sized to target_mb (AAC 320k, +faststart)."""
    duration = probe_duration(picture)
    video_kbps = max(500, int(target_mb * 8000.0 / duration - AUDIO_KBPS))
    extra = ["-x264-params", x264_params] if x264_params else []
    v_args = ["-c:v", "libx264", "-preset", "slow", "-b:v", f"{video_kbps}k", *extra, "-r", str(FPS), "-pix_fmt", "yuv420p"]
    run_cmd(["ffmpeg", "-v", "error", "-y", "-i", picture.name, *v_args, "-pass", "1", "-passlogfile", pass_tag, "-an", "-f", "mp4", os.devnull], cwd=work_dir)
    run_cmd([
        "ffmpeg", "-v", "error", "-y", "-i", picture.name, "-i", str(music),
        "-map", "0:v", "-map", "1:a", *v_args, "-pass", "2", "-passlogfile", pass_tag,
        "-c:a", "aac", "-b:a", f"{AUDIO_KBPS}k", "-shortest", "-movflags", "+faststart", str(out_path),
    ], cwd=work_dir)


def measure_motion(video_path: Path) -> list[float]:
    """Compute per-second mean abs frame difference on downscaled grayscale frames."""
    proc = subprocess.run([
        "ffmpeg", "-v", "error", "-i", str(video_path),
        "-vf", f"scale={MOTION_W}:{MOTION_H},fps={MOTION_FPS},format=gray", "-f", "rawvideo", "pipe:1",
    ], capture_output=True, check=True)
    frame_size = MOTION_W * MOTION_H
    n_frames = len(proc.stdout) // frame_size
    if n_frames < 2:
        return []
    frames = np.frombuffer(proc.stdout[: n_frames * frame_size], dtype=np.uint8).reshape((n_frames, MOTION_H, MOTION_W)).astype(np.float32)
    diffs = np.mean(np.abs(frames[1:] - frames[:-1]), axis=(1, 2))
    return [float(np.mean(diffs[s * MOTION_FPS : (s + 1) * MOTION_FPS])) for s in range(len(diffs) // MOTION_FPS)]


def measure_audio_peak(video_path: Path) -> tuple[float, float]:
    """Measure peak audio amplitude and dBFS from the rendered video."""
    proc = subprocess.run(["ffmpeg", "-v", "error", "-i", str(video_path), "-vn", "-f", "f32le", "pipe:1"], capture_output=True, check=True)
    if not proc.stdout:
        return 0.0, -120.0
    peak = float(np.max(np.abs(np.frombuffer(proc.stdout, dtype=np.float32))))
    return peak, float(20.0 * np.log10(max(peak, 1e-12)))


def print_quality_report(full_mp4: Path, deliverables: list[Path]) -> None:
    """Print duration, output sizes, static seconds (< 1.0), and audio peak."""
    duration, scores = probe_duration(full_mp4), measure_motion(full_mp4)
    peak, peak_db = measure_audio_peak(full_mp4)
    static_secs = [(s, v) for s, v in enumerate(scores) if v < 1.0]

    print(f"\n=== QUALITY REPORT ===\nTotal duration: {duration:.2f} s")
    for path in deliverables:
        print(f"Output: {path.name} ({path.stat().st_size / 1_000_000.0:.2f} MB)")
    if scores:
        print(f"Motion score: mean={np.mean(scores):.2f}, min={np.min(scores):.2f}, max={np.max(scores):.2f}")
    static_str = ", ".join(f"{s}s ({v:.2f})" for s, v in static_secs) if static_secs else "none"
    print(f"Static moments (score < 1.0): {static_str}")
    print(f"Audio peak: {peak:.4f} ({peak_db:.2f} dBFS) [{'CLIPPING WARNING' if peak >= 0.99 else 'OK'}]")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Cut "The Contract" promo trailer.')
    for flag in ("--music", "--takes", "--cues", "--plan", "--fonts", "--work", "--out"):
        parser.add_argument(flag, required=True, type=Path)
    parser.add_argument("--analyze-only", action="store_true", help="Stop after writing beats.json")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    music, takes_dir, fonts_dir = args.music.resolve(), args.takes.resolve(), args.fonts.resolve()
    work_dir, out_prefix = args.work.resolve(), args.out.resolve()
    work_dir.mkdir(parents=True, exist_ok=True)
    out_prefix.parent.mkdir(parents=True, exist_ok=True)

    analysis = analyze_music(music, work_dir)
    if args.analyze_only:
        return

    font_src = fonts_dir / FONT_NAME
    if not font_src.exists():
        raise FileNotFoundError(f"Font not found: {font_src}")
    shutil.copy2(font_src, work_dir / FONT_NAME)

    cues = json.loads(args.cues.resolve().read_text(encoding="utf-8"))
    plan = json.loads(args.plan.resolve().read_text(encoding="utf-8"))
    segments, title_frames = resolve_plan(plan, cues, analysis)

    rendered = [render_segment(seg, takes_dir, work_dir) for seg in segments]
    rendered.append(render_title(title_frames, work_dir))
    picture = concat_picture(rendered, work_dir)

    out_full = out_prefix.parent / f"{out_prefix.name}_full.mp4"
    out_leve = out_prefix.parent / f"{out_prefix.name}_leve.mp4"
    out_wa = out_prefix.parent / f"{out_prefix.name}_whatsapp.mp4"
    print(f"[encode] {out_full.name}, {out_leve.name}, {out_wa.name}")
    encode_full(picture, music, out_full, work_dir)
    encode_two_pass(picture, music, out_leve, LEVE_TARGET_MB, work_dir, "pass_leve")
    encode_two_pass(picture, music, out_wa, WHATSAPP_TARGET_MB, work_dir, "pass_wa", x264_params="aq-mode=3")
    print_quality_report(out_full, [out_full, out_leve, out_wa])


if __name__ == "__main__":
    main()
