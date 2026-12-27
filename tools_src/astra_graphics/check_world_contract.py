"""Compare only gameplay-relevant geometry, records and placement of six real map chunks."""

import argparse
import json
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

CELLS = {"-14,-2", "-13,-2", "-5,-7", "-2,-1", "1,-1", "1,-7"}
FIELDS = frozenset(
    """heights ground_points ground_normals ground_triangles collision wetness_and_bare_ground roads obstacle_count obstacles_x_radius_z obstacle_feet climbable_steps water_vertex_count water_points water_triangles water_flow flora_counts_and_origins fruit_transforms building_transforms""".split()
)


def verify(report):
    if report.get("seed") != 20261128 or set(report.get("cells", {})) != CELLS:
        raise ValueError("Expected seed 20261128 and all six distinct map cells")
    values = report["cells"].values()
    if any(set(cell) != FIELDS for cell in values):
        raise ValueError("Missing gameplay data in one or more cells")
    if (
        not any(cell["water_vertex_count"] for cell in values)
        or not any(cell["obstacle_count"] for cell in values)
        or not any(not cell["water_vertex_count"] for cell in values)
    ):
        raise ValueError(
            "No meaningful combination of water, dry land and gameplay obstacles"
        )
    return report


def differences(base, candidate):
    rejected = []
    if (
        base.get("seed") != candidate.get("seed")
        or base["cells"].keys() != candidate["cells"].keys()
    ):
        return ["seed or sampled cells changed"]
    for cell, fields in base["cells"].items():
        other = candidate["cells"][cell]
        for name in sorted(fields.keys() | other.keys()):
            if fields.get(name) != other.get(name):
                rejected.append(f"{cell}: {name}")
    return rejected


def collect(binary, repo):
    script = Path(__file__).resolve().with_name("world_contract.gd")
    with TemporaryDirectory(prefix="astra-world-") as path:
        snapshot = Path(path) / "snapshot.json"
        process = subprocess.run(
            [
                binary,
                "--headless",
                "--render-thread",
                "safe",
                "--audio-driver",
                "Dummy",
                "--path",
                repo,
                "--script",
                script,
                "--",
                snapshot,
            ],
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=240,
        )
        if (
            process.returncode
            or not snapshot.is_file()
            or "SCRIPT ERROR:" in process.stdout
        ):
            raise RuntimeError(
                process.stdout[:1600] + "\n...\n" + process.stdout[-1600:]
            )
        return verify(json.loads(snapshot.read_text(encoding="utf-8")))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--base", required=True, type=Path)
    parser.add_argument("--candidate", required=True, type=Path)
    args = parser.parse_args()
    binary = args.godot.resolve(strict=True)
    version = subprocess.check_output([binary, "--version"], text=True).strip()
    if not version.startswith("4.7.2."):
        parser.error("Expected Godot 4.7.2 and two previously imported checkouts")
    base = collect(binary, args.base.resolve(strict=True))
    candidate = collect(binary, args.candidate.resolve(strict=True))
    bad = differences(base, candidate)
    print(
        json.dumps(
            {
                "godot": version,
                "seed": base["seed"],
                "cells_checked": len(base["cells"]),
                "differences": bad,
                "baseline": base,
                "candidate": candidate,
            },
            sort_keys=True,
        )
    )
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
