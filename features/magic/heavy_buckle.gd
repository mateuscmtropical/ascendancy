class_name HeavyBuckle
extends SkeletonModifier3D
## The body of who takes a blow of the black sword gives way under it: he is doubled over the blade,
## swept round by it or arched back off the ground, his hips are driven away, the knees go and the
## feet drag. He is there at once, stays there while the blow is held and comes back slowly. For the
## bodies with the bones of a man; over whatever his clip does.

const HIPS: StringName = &"pelvis"
## How much of the fold each bone takes.
const SPINE: Dictionary[StringName, float] = {
	&"spine_01": 0.36, &"spine_02": 0.32, &"spine_03": 0.22, &"neck_01": 0.14, &"Head": 0.3
}
const ARMS: Array[StringName] = [&"upperarm_l", &"upperarm_r"]
const FEET: Array[StringName] = [&"foot_l", &"foot_r"]
## The arms hang from who is doubled over, and fly up from who is arched back.
const HANG: float = 0.85
const FLY: float = 1.3
## How far the hips are driven away and down (m), and up with who is lifted.
const DRIVEN: Vector2 = Vector2(0.24, 0.27)
const LIFTED: float = 0.16
## How long he stays so, and how long he takes to come back (s).
const STAYS: float = 0.24
const BACK: float = 0.5

var _creature: Creature
var _legs: EclipseBearing = EclipseBearing.new()
## Where the blow drives him, over the ground, in the space of the bones.
var _away: Vector3 = Vector3.BACK
var _fold: float = 0.0
var _swing: float = 0.0
var _clock: float = INF


## That of the creature, or null if it is not built as a man.
static func of(creature: Creature) -> HeavyBuckle:
	var skeleton: Skeleton3D = creature._body._head_skeleton
	var buckle: HeavyBuckle

	if skeleton == null or skeleton.find_bone(HIPS) < 0 or skeleton.find_bone(FEET[0]) < 0:
		return null

	buckle = skeleton.get_node_or_null(^"HeavyBuckle") as HeavyBuckle

	if buckle == null:
		buckle = HeavyBuckle.new()
		buckle.name = &"HeavyBuckle"
		buckle._creature = creature
		skeleton.add_child(buckle)

	return buckle


## way: where the blow goes, in the world. fold (rad): how far he doubles over, below 0 arches back.
## swing (rad): how far it turns him.
func give_way(way: Vector3, fold: float, swing: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	_away = (skeleton.global_basis.orthonormalized().inverse() * way).slide(Vector3.UP).normalized()
	_fold = fold
	_swing = swing
	_clock = 0.0
	active = true
	skeleton.move_child(self, -1)


func share() -> float:
	return 1.0 - smoothstep(STAYS, STAYS + BACK, _clock)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var bent: float = share()
	var feet: Array[Transform3D] = []

	if bent <= 0.0 or CreatureFlinch.is_down(_creature._body._animation_player):
		active = false

		return

	if not HitFreeze.is_held(_creature):
		_clock += delta

	for bone in FEET:
		feet.append(skeleton.get_bone_global_pose(skeleton.find_bone(bone)))

	_drive_hips(skeleton, bent)
	_fold_over(skeleton, bent)

	for index in feet.size():
		if _fold < 0.0:
			feet[index].origin += (Vector3.UP * LIFTED + _away * 0.1 * index) * bent

		_legs._plant(skeleton, index, feet[index], 0.0, 0.6 * bent)


func _drive_hips(skeleton: Skeleton3D, bent: float) -> void:
	var hips: int = skeleton.find_bone(HIPS)
	var above: Transform3D = skeleton.get_bone_global_pose(skeleton.get_bone_parent(hips))
	var place: Vector3 = skeleton.get_bone_global_pose(hips).origin
	var size: float = skeleton.get_bone_global_rest(hips).origin.y
	var push: Vector3 = _away * DRIVEN.x + Vector3.DOWN * DRIVEN.y

	if _fold < 0.0:
		push = _away * -0.06 + Vector3.UP * LIFTED * 0.7

	skeleton.set_bone_pose_position(hips, above.affine_inverse() * (place + push * size * bent))


func _fold_over(skeleton: Skeleton3D, bent: float) -> void:
	# The head goes back towards who struck.
	var over: Vector3 = Vector3.UP.cross(-_away)

	for bone in SPINE:
		CastTension.turn_in_body(skeleton, bone, over, _fold * SPINE[bone] * bent)
		CastTension.turn_in_body(skeleton, bone, Vector3.UP, _swing * SPINE[bone] * bent)

	for bone in ARMS:
		var side: float = 1.0 if bone == ARMS[0] else -1.0

		CastTension.turn_in_body(
			skeleton, bone, over, -_fold * bent * (HANG if _fold > 0.0 else -FLY)
		)
		CastTension.turn_in_body(skeleton, bone, _away, side * 0.4 * bent)
