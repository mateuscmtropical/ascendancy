"""Run the four documented CPU micro-workloads, or the eight-dungeon integrity sampler.
Use a separate, fully imported checkout of each revision (Godot 4.7.2); run identical commands
for both. The outputs are JSON. No external GPU, no network, no input events or account required.
"""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def run_checkout(engine, project, out, workloads):
    package = Path(__file__).resolve().parent
    project = project.resolve(strict=True)
    out.mkdir(parents=True, exist_ok=True)
    out = out.resolve()
    if not (project / "project.godot").is_file():
        raise ValueError(f"Not a Godot checkout: {project}")
    version = subprocess.check_output([engine, "--version"], text=True).strip()
    if version != "4.7.2.stable.official.ed1daf0bf":
        raise ValueError(f"Expected the official 4.7.2 engine, found {version}")
    # Only remove files created by this run: use a new random directory for instruments.
    with tempfile.TemporaryDirectory(prefix="cpu_probe_", dir=project/"tests") as work, \
         tempfile.TemporaryDirectory(prefix="asc-cpu-user-") as home:
        work = Path(work)
        home = Path(home)
        env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home/"data"),
                   XDG_CONFIG_HOME=str(home/"config"), XDG_CACHE_HOME=str(home/"cache"))
        base = [engine, "--headless", "--render-thread", "safe", "--audio-driver", "Dummy",
                "--path", str(project)]
        for name in workloads:
            script = work / (name+".gd")
            script.write_bytes((package/(name+".gd.txt")).read_bytes())
            output, log = out/(name+".json"), out/(name+".log")
            if output.exists() or log.exists():
                raise FileExistsError(f"Use a new output directory: {output}")
            if name == "masmorras":
                cmd = base+["--script", str(script)]
                env["DUNGEON_QA_OUT"] = str(output)
                expect = "DUNGEON_FOOTPRINT_OK 8"
            else:
                scene = work/(name+".tscn")
                scene.write_text(
                    '[gd_scene load_steps=2 format=3]\n'
                    f'[ext_resource type="Script" path="res://{script.relative_to(project).as_posix()}" id="1"]\n'
                    '[node name="LocalCpuProbe" type="Node"]\nscript = ExtResource("1")\n'
                )
                cmd = base+["res://"+scene.relative_to(project).as_posix()]
                env.update(CPU_A_OUT=str(out), CPU_A_LABEL=name)
                expect = "CPU_A "
            with log.open("x") as f:
                subprocess.run(cmd, env=env, stdout=f, stderr=subprocess.STDOUT,
                               timeout=300, check=True, cwd=project)
            report = log.read_text(errors="replace")
            if expect not in report or "SCRIPT ERROR" in report or not output.is_file():
                raise RuntimeError(f"Invalid probe; inspect {log}")
            print(output, flush=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("project", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--godot", default="godot")
    p.add_argument("--probes", nargs="+", choices=["atores","barrow","lugares","ciclos","masmorras"],
                   default=["atores","barrow","lugares","ciclos","masmorras"])
    a = p.parse_args()
    run_checkout(a.godot, a.project, a.out, a.probes)
