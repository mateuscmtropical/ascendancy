class_name GreatPoses
extends RefCounted
## The body with a great sword (WeaponMounts.BACK_WEAPONS) and no shield, after the warrior of the
## video the owner sent (2027-01-02: "exemplo de movimentação e combo com a espada grande"), the way
## of moving only: its weight is always behind him. Standing, walking and round an enemy it lies on
## his right shoulder, one hand on the hilt and the other arm loose, on guard too ("deveria ficar
## apoiada no ombro dele quando parada"); the left hand comes to the hilt as a blow starts, and
## leaves it as the blade goes home. Running it trails behind him in one hand. Before, he carried it
## ahead of his chest as a short sword. The clips are those of great_steps.glb
## (tools_src/great_steps.py), and the `_Great` ones of hero_moves.glb and hero_dash.glb; HandGear
## asks here.

const LIBRARY: String = "great_steps/"
## The ground (m) his feet cover in a cycle of the walk (WALK in tools_src/great_steps.py).
const WALK_GROUND: float = 1.6
## Of the clips that start, stop and turn a run, and of a jump (MoveShift), with these.
const ENDING: String = "_Great"
const STANCE_CLIPS: Dictionary[StringName, StringName] = {
	&"ual1/Idle": &"great_steps/Rest",
	&"ual1/Walk": &"great_steps/Walk",
	&"ual1/Jog_Fwd": &"great_steps/Run",
	&"ual1/Sprint": &"great_steps/Sprint",
	&"combat/Jump_Air": &"moves/Fall_Great",
}
## On guard, and round a locked enemy.
const GUARD_CLIPS: Dictionary[StringName, StringName] = {&"combat/Fight_Idle": &"great_steps/Guard"}
const FACING_CLIPS: Dictionary[StringName, StringName] = {
	&"ual1/Walk": &"great_steps/Walk_Facing",
	&"ual1/Jog_Fwd": &"great_steps/Run_Facing",
}
const DASH: StringName = &"dash/Dash_Great"
const HIT: StringName = &"great_steps/Hit"
const HOLDS: Array[WeaponPoses.Hold] = [WeaponPoses.Hold.FREE, WeaponPoses.Hold.TWO_HAND]


## Whether who holds that weapon so moves as here.
static func has(hold: WeaponPoses.Hold, weapon_name: String) -> bool:
	return hold in HOLDS and WeaponMounts.BACK_WEAPONS.has(weapon_name)


## The clip in the place of `animation`, or `usual` when there is none of these.
static func stance_clip(
	hold: WeaponPoses.Hold, animation: StringName, usual: StringName, faces_foe: bool = false
) -> StringName:
	var clip: StringName = STANCE_CLIPS.get(animation, usual)

	if hold == WeaponPoses.Hold.TWO_HAND:
		clip = GUARD_CLIPS.get(animation, clip)
		clip = FACING_CLIPS.get(animation, clip) if faces_foe else clip

	return clip


## Every clip named here (for the tests to look for them).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = [DASH, HIT]

	for table: Dictionary in [STANCE_CLIPS, GUARD_CLIPS, FACING_CLIPS]:
		clips.append_array(table.values())

	return clips
