# Floor-1 creatures: handoff

Four creatures generated with Tripo AI (model H2.5 Legacy, free plan, non-commercial hobby project): boar, wolf,
slime, goblin. One branch and one draft PR per creature. Do not merge: the owner approves the video first.

## Raw models (not in the repository)
`boar.glb`, `wolf.glb`, `slime.glb`, `goblin.glb`: 15 to 21 MB each, 4K textures, 350k to 500k triangles, no
skeleton. They are not committed (size, and the free plan's terms were not checked for redistribution). The
pipeline reads them from `tools/vendor/creatures_tripo/<species>.glb` (ignored by git), which exists only on the
owner's PC. Without those files only the clips of a creature whose mesh cache exists can be rebuilt; the cache
(`tools/vendor/creatures_tripo/cache/`) is local too. A machine without them can still review and wire the
committed `art/creatures/boar/boar.glb` in Godot.

## How to build
`blender --background --factory-startup --python tools_src/build_<species>.py` (Blender 5.2). A build file without
`cut_z` only renders `tools_src/_out/<species>_raw.jpg` (six views with a 0.1 ruler) to read the numbers from.
With the numbers it writes `art/creatures/<species>/<species>.glb` + `.import` and review sheets in
`tools_src/_out/` (`_look`: source against game mesh; `_rig`: bones; `_clips_left`: eight moments per clip).
Review in Godot: `tests/shots/creature_reel.tscn -- --species=boar --view=Side --clip=Attack --seconds=0.5`, or
`--record` for every clip.

## State
- **boar** (`bichos/javali`): done end to end. 7,800 triangles, 1K albedo + normal, 21 bones, clips Idle 3.0 s,
  Walk 0.8 s, Run 0.47 s, Attack 1.2 s, Hit 0.47 s, Death 1.6 s. Checked in Godot (facing +Z, loops, lengths).
  Attack was retimed against the Fang Boar of Dark Souls (head held low, then the rip); the other clips have had
  no reference study yet. Not wired into the game.
- **wolf** (`bichos/lobo`): only the raw sheet was read. Raw box: x ±0.324, y ±0.5, z 0 to 0.85, round base to
  cut at about z 0.06. Hunched, shoulders high. The tail and one tuft of fur are separate floating pieces behind
  the body: either move the tail island forward until it touches the rump before the remesh, or drop it.
- **slime** (`bichos/slime`): only the raw sheet. It is a humanoid slime in T-pose, no base (use a `cut_z` below
  zero). Raw box: x ±0.5 (arm tips), y ±0.167, z 0 to 0.898, already about the right size (0.9 m). Planned rig:
  hips (z 0.34), spine, chest, head (0.72 to 0.88), arm + forearm per side (shoulder x 0.17 z 0.66, elbow x 0.32,
  tip x 0.47), one leg pair (top x 0.11 z 0.33, ankle 0.07). Planned clips: arms lowered about 50 degrees in every
  clip, waddle walk, hop-slam attack (squash 0.45 s, hop, slam), death melting into a puddle (hips scaled flat).
- **goblin** (`bichos/goblin`): only the raw sheet. Raw box: x ±0.377, y ±0.436, z 0 to 1.0, base to cut at about
  z 0.075; target height 1.2 m. Crouched, round shield on its left forearm held in front of the body, curved
  blade in the right hand pointing back. Shield and blade must be split from the body before the remesh and
  weighted 100% to one bone each. Needs the extra clip `Shoot` (overhand throw).

## Rules that apply
- Before keying a clip, study reference footage of the same kind of creature (key poses, anticipation, strike,
  recovery, weight) and keep a reference-against-ours sheet outside the repository. Never commit the footage.
- Shared files (`tools_src/creature_pipeline.py`, `tests/shots/creature_reel.*`, `features/mobs/creature_import.gd`,
  this note, the `CREDITS.md` paragraph, the `.gitignore` line) must stay identical in the four branches.
