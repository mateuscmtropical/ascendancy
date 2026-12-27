"""Reproducible native Godot Forward+ A/B. Offline QA; Godot imports resources in two disposable checkouts."""

import argparse
import hashlib
import json
import os
import platform
import re
import struct
import subprocess
from datetime import datetime, timezone
from pathlib import Path

from log_checks import split_engine_errors

P = argparse.ArgumentParser(description=__doc__)
for arg in ("godot", "base", "candidate", "out"):
    P.add_argument("--" + arg, required=True, type=Path)
P.add_argument("--repetitions", type=int, default=3, choices=range(1, 11))
P.add_argument("--timeout", type=int, default=600)
P.add_argument("--shots-only", action="store_true")
P.add_argument(
    "--views",
    nargs="+",
    choices=(
        "city-gold",
        "vale-noon",
        "water-noon",
        "city-night",
        "creature-noon",
        "lagoon-near",
        "lagoon-far",
        "lagoon-gold",
        "lagoon-wide",
        "lagoon-wide-gold",
    ),
    help="Only capture these camera pairs. The default is the five standard views. Request the lagoon pairs by name.",
)
P.add_argument(
    "--allow-software",
    action="store_true",
    help="Technical screenshots only, never validate GPU performance on software",
)
a = P.parse_args()
BIN = a.godot.resolve(strict=True)
root = a.out.resolve()
if root.exists() and (not root.is_dir() or any(root.iterdir())):
    P.error("Output must be a new/empty directory (no stale proof).")
probe = Path(__file__).resolve().with_name("graphics_probe.gd")


def hashf(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def cmd(*argv, cwd=None):
    return subprocess.check_output(
        [str(x) for x in argv], cwd=cwd, text=True, stderr=subprocess.STDOUT
    ).strip()


R = {"A": a.base.resolve(strict=True), "B": a.candidate.resolve(strict=True)}
if R["A"] == R["B"]:
    P.error("Use separate disposable checkouts for A and B")
if any(root == r or r in root.parents for r in R.values()):
    P.error("Place output outside both checkouts")
version = cmd(BIN, "--version")
if not version.startswith("4.7.2."):
    P.error("Godot 4.7.2 required, got " + version)


def state(r):
    sha = cmd("git", "rev-parse", "HEAD", cwd=r)
    changes = cmd("git", "diff", "--name-only", "HEAD", cwd=r).splitlines()
    if changes:
        P.error(
            "Tracked files differ from HEAD. Keep imported sidecars faithful or restore them in a disposable checkout: "
            + ", ".join(changes[:3])
        )
    if cmd("git", "ls-files", "--others", "--exclude-standard", cwd=r):
        P.error("Use a clean isolated checkout without untracked overrides: " + str(r))
    if not (r / "project.godot").is_file():
        P.error("Not a Godot project: " + str(r))
    if (r / "override.cfg").exists():
        P.error("Remove any *QA checkout* local override.cfg before comparing.")
    return sha


manifest = {
    "utc": datetime.now(timezone.utc).isoformat(),
    "host_os": platform.platform(),
    "godot": version,
    "revisions": {k: state(v) for k, v in R.items()},
    "probe_sha256": hashf(probe),
    "runner_sha256": hashf(Path(__file__)),
    "viewport": [1920, 1080],
    "seed": 20261128,
    "shots_fixed_fps": 30,
    "views": a.views
    or ["city-gold", "vale-noon", "water-noon", "city-night", "creature-noon"],
    "benchmark_fixed_fps": None,
    "runs": [],
}
if manifest["revisions"]["A"] == manifest["revisions"]["B"]:
    P.error("A/B point to the same revision")
root.mkdir(parents=True, exist_ok=True)
savepath = root / "profile"
savepath.mkdir()
gpuquery = [
    "nvidia-smi",
    "--query-gpu=name,driver_version,memory.total,memory.used",
    "--format=csv,noheader,nounits",
]
try:
    manifest["nvidia_baseline"] = cmd(*gpuquery)
except (OSError, subprocess.CalledProcessError):
    manifest["nvidia_baseline"] = "unavailable"


def save():
    (root / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf8"
    )


save()
for side, r in R.items():
    print("Importing checked revision", side, manifest["revisions"][side], flush=True)
    with (root / (side + "-import.log")).open("w", encoding="utf8") as f:
        rc = subprocess.run(
            [str(BIN), "--headless", "--editor", "--import", "--path", str(r)],
            stdout=f,
            stderr=subprocess.STDOUT,
            timeout=max(1800, a.timeout),
            env={
                **os.environ,
                "XDG_DATA_HOME": str(savepath / side),
                "APPDATA": str(savepath / side),
            },
        ).returncode
    if rc or not (r / ".godot/global_script_class_cache.cfg").exists():
        raise SystemExit("Import failed. See " + str(root / (side + "-import.log")))


def run(side, tag, scene, args, shot=False):
    print(side, tag, flush=True)
    d = root / side
    d.mkdir(exist_ok=True)
    image = d / (tag + ".png")
    log = d / (tag + ".log")
    argv = [
        str(BIN),
        "--path",
        str(R[side]),
        "--rendering-method",
        "forward_plus",
        "--audio-driver",
        "Dummy",
        "--disable-vsync",
        "--windowed",
        "--resolution",
        "1920x1080",
    ]
    if shot:
        argv += ["--fixed-fps", "30"]
    argv += [
        "--script",
        str(probe),
        "--",
        "--qa-scene=res://tests/shots/" + scene + ".tscn",
        "--seed=20261128",
        *args,
    ]
    if shot:
        argv += ["--shot-out=" + image.as_posix()]
    if scene == "world_lock_shots":
        argv += ["--qa-pose-at=2.0"]
    with log.open("w", encoding="utf8") as f:
        try:
            rc = subprocess.run(
                argv,
                stdout=f,
                stderr=subprocess.STDOUT,
                timeout=a.timeout,
                env={
                    **os.environ,
                    "XDG_DATA_HOME": str(savepath / side),
                    "APPDATA": str(savepath / side),
                },
            ).returncode
        except subprocess.TimeoutExpired:
            rc = 124
    txt = log.read_text(encoding="utf8", errors="replace")
    m = {
        "side": side,
        "tag": tag,
        "scene": scene,
        "args": args,
        "returncode": rc,
        "log": str(log.relative_to(root)),
    }
    manifest["runs"].append(m)
    save()

    def err(msg):
        m["error"] = msg
        save()
        raise SystemExit(msg + "; see " + str(log))

    device = re.search(r"^QA_DEVICE (.+)$", txt, re.M)
    memory = re.search(r"^QA_MEM (.+)$", txt, re.M)
    if device:
        m["device"] = json.loads(device.group(1))
    if memory:
        m["memory"] = json.loads(memory.group(1))
    rendering_errors, cleanup_errors = split_engine_errors(txt)
    m["cleanup_errors"] = cleanup_errors
    m["engine_warnings"] = [
        line for line in txt.splitlines() if line.startswith("WARNING:")
    ]
    if rc != 0 or not device or "SHOT skipped" in txt or rendering_errors:
        err("Godot errored, skipped, or failed to report a real device")
    if m["device"]["renderer"] != "forward_plus" or not m["device"]["device"]:
        err("Wrong renderer")
    software = bool(
        re.search(
            r"swiftshader|software|llvmpipe|lavapipe|basic render",
            m["device"]["device"],
            re.I,
        )
    )
    if software and (not a.allow_software or not a.shots_only):
        err("Software renderer; cannot certify hardware/performance")
    m["software"] = software
    controls = [
        v
        for v in manifest["runs"]
        if v["side"] != side and v["tag"] == tag and "device" in v
    ]
    if controls and m["device"] != controls[0]["device"]:
        err("A/B detected different adapters/renderers")
    if shot:
        if not image.is_file():
            err("No screenshot")
        with image.open("rb") as f:
            header = f.read(24)
        if header[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(
            ">II", header[16:24]
        ) != (1920, 1080):
            err("Unexpected image format/resolution")
        m["png_sha256"] = hashf(image)
        if image.stat().st_size < 6000:
            err("Suspiciously small frame; visually inspect before acceptance")
    else:
        m["bench_rows"] = [
            line.strip()
            for line in txt.splitlines()
            if line.startswith("BENCH ") and "fps=" in line
        ]
        if not m["bench_rows"]:
            err("No timings or counters")
    if (
        not memory
        or not m["memory"].get("samples")
        or not m["memory"].get("peak_engine_vram_bytes")
    ):
        m["memory_note"] = "not measured; zero is not zero VRAM"
    pose = re.findall(r"^QA_POSE (.+)$", txt, re.M)
    if pose:
        m["camera"] = json.loads(pose[-1])
    expected_mode = next(
        (item.split("=", 1)[1] for item in args if item.startswith("--qa-map-pose=")),
        None,
    )
    if expected_mode and (
        not pose
        or m["camera"].get("map_pose") != expected_mode
        or abs(m["camera"]["fov"] - 53.0) > 0.001
    ):
        err("Unable to verify the fixed lagoon camera")
    if expected_mode and controls and m["camera"] != controls[0].get("camera"):
        err("A/B lagoon camera, viewport or quality settings differ")
    save()


shots = [
    (
        "city-gold",
        "hub_shots",
        ["--camera=CityOverview", "--time-of-day=0.465", "--shot-delay=4", "--hide-ui"],
    ),
    (
        "lagoon-near",
        "wilds_shots",
        ["--view=lake", "--qa-map-pose=near", "--time-of-day=0.25"],
    ),
    (
        "lagoon-far",
        "wilds_shots",
        ["--view=lake", "--qa-map-pose=far", "--time-of-day=0.25"],
    ),
    (
        "lagoon-gold",
        "wilds_shots",
        ["--view=lake", "--qa-map-pose=near", "--time-of-day=0.465"],
    ),
    (
        "lagoon-wide",
        "wilds_shots",
        ["--view=lake", "--qa-map-pose=wide", "--time-of-day=0.25"],
    ),
    (
        "lagoon-wide-gold",
        "wilds_shots",
        ["--view=lake", "--qa-map-pose=wide", "--time-of-day=0.465"],
    ),
    ("vale-noon", "wilds_shots", ["--view=aerial", "--time-of-day=0.25"]),
    ("water-noon", "wilds_shots", ["--view=lake", "--time-of-day=0.25"]),
    (
        "city-night",
        "hub_shots",
        ["--camera=CityOverview", "--time-of-day=0.75", "--shot-delay=4", "--hide-ui"],
    ),
    (
        "creature-noon",
        "world_lock_shots",
        [
            "--start=-110,-57",
            "--heading=90",
            "--species=wolf",
            "--seconds=3",
            "--time-of-day=0.25",
        ],
    ),
]
for tag, scene, args in shots:
    if tag not in manifest["views"]:
        continue
    for side in "AB":
        run(side, tag, scene, args, True)
if not a.shots_only:
    benches = [
        (
            "city",
            "fps_bench",
            [
                "--cameras=CityOverview,LawnEye,SpawnEye",
                "--time-of-day=0.465",
                "--warmup=8",
                "--measure=20",
            ],
        ),
        (
            "play",
            "play_bench",
            [
                "--start=-110,-57",
                "--heading=90",
                "--time-of-day=0.25",
                "--warmup=8",
                "--seconds=20",
            ],
        ),
        (
            "water",
            "wilds_shots",
            ["--view=lake", "--time-of-day=0.25", "--bench=20", "--stand"],
        ),
    ]
    for i in range(a.repetitions):
        for tag, scene, args in benches:
            for side in "AB" if i % 2 == 0 else "BA":
                run(side, f"{tag}-{i + 1}", scene, args)
print("Evidence generated:", root / "manifest.json")
