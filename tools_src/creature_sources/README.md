# Floor-1 creatures: handoff

**Wolf update.** The wolf entries below describe the retired assets. Run
`python3 tools_src/build_wolf.py` with NumPy and Pillow for both current models. Import with
Godot before running `tools_src/bake_creature_arts.gd`. Preserve the 60 Hz contact samples.
The rig uses four joints per leg, a separate jaw and a three-part tail. Frostmane wears
the same skeleton, with ice fitted in `build_boss_trappings.py`.

Four creatures generated with Tripo AI (model H2.5 Legacy, free plan, non-commercial hobby project): boar, wolf,
slime, goblin. One branch and one draft PR per creature. Do not merge: the owner approves the video first.

## Raw models (not in the creature branches)
`boar.glb`, `wolf.glb`, `slime.glb`, `goblin.glb`: 15 to 21 MB each, 4K textures, 350k to 500k triangles, no
skeleton. They are never committed on the creature branches (size, and the free plan's terms were not checked
for redistribution). The pipeline reads them from `tools/vendor/creatures_tripo/<species>.glb` (ignored by
git). On a machine without them: `git show origin/fontes/noite:fontes/criaturas/<species>.glb.xz | xz -d >
tools/vendor/creatures_tripo/<species>.glb`. The mesh cache (`tools/vendor/creatures_tripo/cache/`) is local
and rebuilt from the raw model in about 15 s per creature (CPU bake).

## How to build
`blender --background --factory-startup --python tools_src/build_<species>.py` (Blender 5.2). A build file without
`cut_z` only renders `tools_src/_out/<species>_raw.jpg` (six views with a 0.1 ruler) to read the numbers from.
With the numbers it writes `art/creatures/<species>/<species>.glb` + `.import`, working sheets in
`tools_src/_out/` (`_look`: source against game mesh; `_rig`: bones; `_clips_left`: every clip from the side)
and the committed review sheets `docs/review/creatures/<species>/<Clip>.jpg` (eight moments from the side and
from three quarters) next to `REFERENCE.md` (what each clip was checked against).
On a box without Blender's download site: `pip install bpy==5.2.*` and a `blender` wrapper that runs the
`--python` script with that module; rendering needs `libegl1` (software GL is enough).
Review in Godot: `tests/shots/creature_reel.tscn -- --species=boar --view=Side --clip=Attack --seconds=0.5`, or
`--record` for every clip. Tests: `tests/unit/test_creature_models.gd` (clips, loops, size, the attack goes
toward +Z, death ends on the ground; a species without a model is skipped).

Pipeline options added for these four: `move_islands` (push a loose part of the raw model into the body before
the remesh), `rigid` (vertices of a held thing follow one bone only), `mirror: False` (left and right bones
listed one by one), `review_extras`, `part_chains` (a bone chain, such as
the tail, whose skin must not be shared with the legs), `fence_band` on a leg (metres over which the leg lets go
of the body above `skin_below`; default 0.08).

## State (2026-12-06, after the overnight cloud run)
All four are built end to end and pass the model tests. None is wired into the game: `combate/andar1` loads
`art/creatures/<species>/<species>.glb` by itself once these branches and that one meet.

- **boar** (`bichos/javali`): 7,800 triangles, 21 bones, Idle 3.0, Walk 0.7, Run 0.33, Attack 1.2, Hit 0.47,
  Death 1.6 s. Death used to end 0.695 m tall, which is the body's own width lying on its side; the barrel now
  sags 14% and the legs kick once and go limp: ends 0.60 m.
- **wolf** (`bichos/lobo`): 7,792 triangles, 21 bones (three in the tail), Idle 3.0, Walk 0.4, Run 0.33, Attack
  1.1 (lunge bite), Hit 0.47, Death 1.5 s. The loose tail is pushed into the rump (`move_islands`); the small
  loose fur tufts are dropped. The raw pose stands mid-step with the paws staggered, so the rest pose is not
  symmetric. The thin mane spikes do not survive the remesh (`height` 0.9 gives 0.85 m).
- **slime** (`bichos/slime`): 7,800 triangles, 15 bones, Idle 2.4, Walk 0.47, Run 0.4 (the hop), Attack 1.3
  (hop and slam), Hit 0.5, Death 1.4 s (melts to a puddle 0.11 m tall).
- **goblin** (`bichos/goblin`): 7,800 triangles, 17 bones, Idle 3.0, Walk 0.6, Run 0.4, Attack 1.2 (slash from
  behind the shield), Shoot 1.1 (overhand throw), Hit 0.47, Death 1.4 s (on its back). Shield and blade are one
  piece with the body in the raw file and did not need splitting: their vertices are bound to `forearm.L` and
  `hand.R` alone.

## Gaits at game speed (second overnight run, 2026-12-06)
`stride_for(speed, duty, seconds)` gives the step length; `step(..., centre=UNDER_TOP[leg])` centres a long step
under the leg (the raw poses rest with the feet staggered, so an uncentred long step is out of reach at one end
and the foot lifts). The test fails on the older models (boar Run measured 2.4 m/s against 6.5).
- boar: Walk 0.7 s at 1.0 m/s; Run 0.333 s (3 strides a second, each hoof down a fifth of the cycle, body low
  and thrown up between the hoof pairs) at 6.5 m/s. DONE on `bichos/javali`.
- wolf: Walk already 1.4 m/s; Run 0.333 s at 7.5 m/s (hind pair down 0..0.3 of the cycle, fore pair 0.5..0.8; a
  leg with phase p is down while the cycle is in [-p, duty - p]). DONE on `bichos/lobo`. The squat raw wolf has
  very short hind legs (0.26 m): in the Run sheet the reaching legs look long and flat, as they did before;
  worth a look in motion.
- goblin: Walk already 1.3 m/s; Run 0.4 s at 5.0 m/s (duty 0.25, stride 0.5 m). DONE on `bichos/goblin`.
- slime: Walk 0.467 s at 1.5 m/s (duty 0.45, stride 0.32 m, a quick waddle); Run is the hop, no foot on the
  ground to check. DONE on `bichos/slime`.

## Skin between the legs (third overnight run, 2026-12-06)
Seen on the wolf's Run sheet: a long flat blade on the ground between the left paws. Cause: in the raw pose the
left hind paw rests against the fore paw, the voxel remesh makes one skin across both and the heat weights leak
from leg to leg (978 vertices held by two legs). The pipeline now, after the weights: `part_legs` gives every
such vertex whole to the limb that holds most of it, `absorb_scraps` hands a stray patch to the limb it touches,
`cut_bridges` cuts the faces that join two limbs and closes each side (`SKIN` prints `parted`, `scraps`,
`bridges_cut`). Test: `test_no_skin_is_held_by_two_legs` (fails on the older wolf). All four models were rebuilt
with it. Also:
- wolf: hip and shoulder joints raised into the body (0.46 and 0.54 m; they sat at the belly line and the legs
  were at full stretch in the gallop); the tail is a `part_chains` limb. A few thin strips still stretch under
  the belly at the top of the legs in the Run (weights under `BRIDGE_SHARE`); in the Attack the tail whips up
  like a stick. Both worth a look in motion.
- goblin and slime: the arms are `part_chains` limbs too (the shield arm hangs in front of the thigh; the jelly
  body let weights leak from arm to leg). The test counts arm and hand bones as limbs.
- review sheets: a clip that leaves the usual tile (the boar's Attack was cut at the edge at the moment the
  tusks rip up) now gets a wider tile centred on the whole clip (`clip_frame`).
- Blender on the cloud box: `pip install "bpy==5.2.*"`, `apt-get update && apt-get install libegl1 libgl1`, and
  the wrapper must `import bpy` before running the script (`bmesh` only exists after it):
  `python3 -c 'import bpy, runpy, sys; runpy.run_path(sys.argv[1], run_name="__main__")' tools_src/build_<species>.py`.
  A build takes about 40 s per creature.

## Tail that whips (fourth overnight run, 2026-12-06)
- wolf: in the Attack the upright tail turned in one piece, like a stick. It now has three bones (`tail`,
  `tail_tip`, `tail_end`) and every clip moves each one 0.05 s after the one before it (`TAIL_LAG`,
  `attack_tail`): tucked in the crouch, thrown back by the spring, one swing past the rest. Test:
  `test_a_tail_bends_along_its_length_in_the_attack` (fails on the older wolf; a one-bone stub such as the
  boar's is skipped). Only the wolf model changed in this run; the test and this note went to all four branches.
- Reference study: web search works on the cloud box now but returns text only, and the article sites tried
  (`gamedeveloper.com`) are outside the allowed network. Still no footage seen: item 2 below stays open.
- The thin strips under the wolf's belly were fixed in the fifth run (below).

## Belly sheets (fifth overnight run, 2026-12-06)
- wolf: at full reach in the Run (and at each step of the Walk) the leg pulled a flat sheet of skin out of the
  belly: the leg let go of the body over 8 cm only (`FENCE_BAND`). The wolf's legs now fade from 0.26 to 0.48 m
  (`fence_band` 0.22), so the shoulder and the haunch give like muscle. In the Run the tail stays pressed low on
  the rump (the swing was wide enough to show the gap behind the thin tail). Test:
  `test_the_walk_pulls_no_sheet_of_skin_out_of_the_body` counts triangle corners whose edge is 2.5 times longer
  than at rest, worst moment of the Walk, under 80 (older wolf 114; today boar 41, wolf 18, slime 62, goblin 6).
  Only the wolf model changed; pipeline, test and this note went to all four branches.
- Same count in the Run, not under test: wolf 60 (was 172), slime 60, boar 93, goblin 158. The goblin's Run is
  the next place to look (arms or thighs pulling sheets at the sprint; try `fence_band` there).
- Reference footage: every video, GIF and wiki site tried (and Wikimedia, for the public-domain locomotion
  plates) answers 403 from the cloud box's network policy. Item 2 below stays open and can only be done on the
  owner's PC or with those hosts allowed in the environment.
- Godot ran on the cloud box (release zip from GitHub); Blender still as the `bpy` module.

## Proposals for the owner (sixth run, on the owner's PC with a GPU, 2026-12-06)
The owner saw the fight videos: the slime reads as a little green man and the wolf as a pale blue lion. Two
proposals were built **next to** the models in the game, which are untouched; each is one commit that can be
reverted alone, and the game does not load them until the owner picks one.
- **slime_blob** (`bichos/slime`, `tools_src/build_slime_blob.py`, `art/creatures/slime_blob/`): a dome of jelly
  with a flat foot, a small tip and two painted eyes, no limbs, modelled by the build file itself (`sculpt`; no
  raw model, no Tripo credit spent). 3,248 triangles, 4 bones (three up the middle, the first starting on the
  ground so a squash keeps the foot planted), one 512 px texture, opaque: glossy and a little lit from inside
  (real see-through skin was not tried: it cannot be judged without the game on screen). Idle 2.4, Walk 0.6 (a
  creep), Run 0.4 (the hop), Attack 1.3 (pounce and slam), Hit 0.5, Death 1.4 s (puddle 0.1 m tall).
- **wolf_grey** (`bichos/lobo`, `tools_src/build_wolf_grey.py`, `art/creatures/wolf_grey/`): the same raw wolf
  reshaped before its skin is rebuilt (`reshape`): mane pressed into the neck and back, muzzle 45% longer, two
  pointed ears and a low brush of a tail added, the lion's loose tail dropped (so nothing floats), coat tinted
  grey (`tint`), built 1.2 times larger (0.84 m to the ears, 1.3 m long). Same clips as the wolf plus a `jaw`
  bone that opens in the spring and bites (seen in close-up renders: only the lower jaw moves). 7,790 triangles,
  22 bones. The stocky legs and hunched stance of the
  raw model stay: longer legs need a new model.
- To see them: `docs/review/creatures/<slime|wolf>/proposta_vs_atual.jpg` (the one in the game above, the
  proposal below, same scale; `tools_src/creature_compare.py`) and the clip sheets in
  `docs/review/creatures/<slime_blob|wolf_grey>/`. In Godot: `creature_reel.tscn -- --species=slime_blob`.
- To adopt one: point the build file's `species` back at `slime` / `wolf` (and drop `source`), rebuild, and in
  `tests/unit/test_creature_models.gd` move the proposal's rows onto the species (the blob has no feet: walk
  speed 0). `combate/andar1` then loads it with no change. To refuse one: revert its commit.
- Pipeline options added: `sculpt` (the build file makes the mesh), `source` (raw file of another species),
  `reshape` (`tube`, `stretch`, `lathe`), `tint`, `weight_smooth`; a creature may have no legs.
- Tests: the proposals are rows of the same tests (clips, loops, size, attack forward, death on the ground, feet
  at game speed, skin, tail whip, belly sheets) plus `test_the_proposed_slime_is_a_blob_without_limbs` and
  `test_the_proposed_wolf_opens_its_jaw_and_bites`.
  The blob test was run once against the humanoid and fails on it (arm, thigh, shin and foot bones).
- Not verified: nothing was seen in Godot or in motion, only Blender sheets and headless tests; that includes
  the blob's glossy, lit-from-inside look. The pipeline flags the `wolf_grey` Run (`ok: false`): a paw dips 3 cm
  under the ground at full reach (the wolf in the game dips 1.9 cm). `wolf_grey` mesh check: 4 edges with
  inconsistent winding and one pair of overlapping triangles (the wolf in the game has 2 such edges).
- Blocker: the browser extension was not connected on the owner's PC, so a helper could not play any video.
- Reference study (item 2): still no footage watched. A research pass read pages only; what it found is in each
  `REFERENCE.md` ("Read on the sixth run"). Most pages give behaviour, not timing.
- Boar Death: already ends 0.60 m tall, which is the body lying on its side; not changed.
- Goblin archer: kept the blade throw. The raw goblin carries a shield and a blade in its two hands; a bow has
  no hand to go in without a second model for the archer.

## Next
0. Not done in the second to fifth runs: reference study against footage (item 2) and items 4 to 6; no clip
   other than Walk and Run changed (the third run fixed skin and sheets, not keys).
0b. The owner picks: blob slime or the humanoid, grey wolf or the maned one (see "Proposals" above). If the
   grey wolf is liked but still too stocky, generate a new raw wolf (long legs, level back) instead of reshaping.
1. The owner looks at the sheets in `docs/review/creatures/` and at the clips moving in Godot
   (`creature_reel.tscn --record`): nothing here was seen in motion or on a GPU, only as still sheets.
2. Reference study against real footage. The cloud box could not open video sites or most game wikis, so the
   clips were keyed from written descriptions and animation principles; each `REFERENCE.md` says so. Only the
   boar's Attack was compared with footage (on the owner's PC, earlier).
3. Feet sliding: Walk and Run are now keyed for the game's own speeds (`Creature.SPEED_BY_SPECIES`; the build
   file's `"speeds"`, the pipeline prints `GAIT` per foot and `test_the_feet_on_the_ground_keep_up_with_the_speed_of_the_game`
   measures it in Godot). Done per branch: see "Gaits at game speed" below. `CreatureBody` still plays the clips
   at speed 1, so the feet slide when the creature circles or flees at a share of its chase speed: it should
   play Walk at `ground_speed / walk speed` and Run at `ground_speed / chase speed` (on `combate/andar1`).
4. The slime's Run is one hop of 0.4 s to match `Creature.SLIME_HOPS_PER_SECOND`; the game does not start the
   clip on the landing, so squash and landing can be out of step until `CreatureBody` seeks the clip by the hop.
5. The goblin archer throws with the blade in its hand; the raw model has no bow or missile (kept on the sixth
   run: both hands are taken; a bow needs an archer model of its own).
6. Wolf in the game: jaw and ears have no bones. The `wolf_grey` proposal has ears and a jaw bone.

## Blockers met
- `download.blender.org` is blocked on the cloud box; Blender ran as the `bpy` 5.2.5 module from PyPI.
- No GPU: bakes ran on the CPU (4 samples, same settings), sheets with software GL. Textures may differ by a
  few levels from a GPU bake.

## Rules that apply
- Before keying a clip, study reference footage of the same kind of creature (key poses, anticipation, strike,
  recovery, weight); write what was seen in `docs/review/creatures/<species>/REFERENCE.md` next to our sheets.
  Never commit the footage or frames of it.
- Shared files (`tools_src/creature_pipeline.py`, `tests/shots/creature_reel.*`, `tests/unit/test_creature_models.gd`, `features/mobs/creature_import.gd`,
  this note, the `CREDITS.md` paragraph, the `.gitignore` line) must stay identical in the four branches.
