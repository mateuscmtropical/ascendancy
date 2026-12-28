class_name SlopeFeet
extends SkeletonModifier3D
## The hero's feet on ground that is not flat: the clips and Footwork keep them on the plane of the
## body, so on a ramp the foot uphill sank into it and the other one floated. A ray under each foot
## finds the ground; here the foot goes up or down to it and the hips sink as much as the lower leg
## asks for, then legs (TwoBoneIK3D) bends the knees and soles (SoleTilt) lays the sole on the
## slope. On flat ground, in the air and in a roll all three sleep. Numbers in MotionTuning.

const LEGS: Array[Array] = Footwork.LEGS
const HIPS: StringName = &"pelvis"
## The world and what breaks in it: not people, enemies or debris.
const GROUND_LAYERS: int = 1 | 1 << 5
## Nearly the straight leg.
const REACH_SHARE: float = 0.985
## A foot this high (m) over the plane of the body in the clip is in the air (from, to): the hips
## do not sink for it.
const LIFTED: Vector2 = Vector2(0.06, 0.2)
## The most the hips sink (m).
const MAX_SINK: float = 0.3
const POLE_DISTANCE: float = 0.5
const LOOSE_SECONDS: float = 0.1
const REST: float = 0.004

@export var tuning: MotionTuning

var legs: TwoBoneIK3D = TwoBoneIK3D.new()
var soles: SoleTilt = SoleTilt.new()

## The ground under each foot against the plane of the body: its height at the middle of the body
## (y) and how much it rises per metre along the world's X and Z (x, z). As it was found and, after
## smoothing, as it shows. Following the plane and not the foot, a steady ramp has no lag.
var _found: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shown: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _sink: float = 0.0
var _untold_seconds: float = 0.0
var _bones: Array[PackedInt32Array] = []
var _hips: int = -1
var _leg_length: float = 0.0
var _targets: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _poles: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _init(shared_tuning: MotionTuning = null) -> void:
	tuning = shared_tuning
	name = &"SlopeFeet"
	legs.name = &"SlopeLegs"
	_ray.collision_mask = GROUND_LAYERS

	for marker: Node3D in _targets + _poles:
		marker.top_level = true
		add_child(marker)

	_sleep()


func _skeleton_changed(_old_skeleton: Skeleton3D, new_skeleton: Skeleton3D) -> void:
	if new_skeleton == null:
		return

	_hips = new_skeleton.find_bone(HIPS)
	_bones.clear()

	for leg in LEGS:
		_bones.append(PackedInt32Array(leg.map(new_skeleton.find_bone)))

	_leg_length = LegReach.length(new_skeleton, [&"thigh_l", &"calf_l", &"foot_l"])


## Once legs and this node are in the skeleton.
func bind_legs() -> void:
	legs.mutable_bone_axes = false
	legs.setting_count = LEGS.size()

	for side in LEGS.size():
		legs.set_root_bone_name(side, LEGS[side][0])
		legs.set_middle_bone_name(side, LEGS[side][1])
		legs.set_end_bone_name(side, LEGS[side][2])
		legs.set_target_node(side, legs.get_path_to(_targets[side]))
		legs.set_pole_node(side, legs.get_path_to(_poles[side]))


## Each physics step, with the body where it is now.
func follow(body: CharacterBody3D, is_grounded: bool) -> void:
	var is_on: bool = is_grounded and tuning.slope_influence > 0.0

	_untold_seconds = 0.0

	for side in LEGS.size():
		_found[side] = _ground_under(side, body) if is_on else Vector3.ZERO

	if not active and _is_uneven(_found):
		_wake()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var to_world: Transform3D = skeleton.global_transform
	var follow_share: float = 1.0 - exp(-delta / tuning.slope_seconds)
	var feet: Array[Transform3D] = []

	_untold_seconds += delta

	if _untold_seconds > LOOSE_SECONDS:
		_found.fill(Vector3.ZERO)

	for side in LEGS.size():
		_shown[side] = _shown[side].lerp(_found[side], follow_share)
		feet.append(to_world * skeleton.get_bone_global_pose(_bones[side][2]))

	if not _is_uneven(_shown) and not _is_uneven(_found) and _sink < REST:
		_sleep()

	_sink_hips(skeleton, feet, follow_share)

	for side in LEGS.size():
		var foot: Transform3D = feet[side]
		var target: Vector3 = foot.origin + Vector3.UP * _rise_at(side, foot.origin)

		_place_pole(skeleton, side, target)
		_targets[side].global_position = target
		soles.turns[side] = (
			(to_world.basis.orthonormalized().inverse() * _tilt(side) * foot.basis)
			. get_rotation_quaternion()
		)


## How far the foot at that point (world) goes up or down.
func _rise_at(side: int, point: Vector3) -> float:
	var ground: Vector3 = _shown[side]
	var from_body: Vector3 = point - get_skeleton().global_position
	var rise: float = ground.y + ground.x * from_body.x + ground.z * from_body.z

	return clampf(rise, -tuning.slope_reach, tuning.slope_reach) * tuning.slope_influence


## The turn (world) that lays the sole on the ground of that foot.
func _tilt(side: int) -> Basis:
	var normal: Vector3 = Vector3(-_shown[side].x, 1.0, -_shown[side].z).normalized()
	var angle: float = minf(Vector3.UP.angle_to(normal), deg_to_rad(tuning.sole_limit))
	var axis: Vector3 = Vector3.UP.cross(normal)

	if axis.length_squared() < 1e-8:
		return Basis.IDENTITY

	return Basis(axis.normalized(), angle * tuning.slope_influence)


## The plane of the ground under the middle of that foot, in the measure of _found; flat when there
## is none within reach (an edge) or it is a wall.
func _ground_under(side: int, body: CharacterBody3D) -> Vector3:
	var skeleton: Skeleton3D = get_skeleton()
	var ankle: Vector3 = skeleton.get_bone_global_pose(_bones[side][2]).origin
	var toes: Vector3 = skeleton.get_bone_global_pose(_bones[side][3]).origin
	var spot: Vector3 = skeleton.global_transform * ((ankle + toes) * 0.5)
	var from_body: Vector3 = spot - body.global_position
	var hit: Dictionary
	var normal: Vector3
	var slope: Vector3

	# Centre the probe at the predicted floor height below these toes. A long stride can
	# otherwise carry the real uphill floor entirely above the ray. Only a real hit counts;
	# the allowed reach and the limit on the leg correction do not change.
	var floor_up: Vector3 = body.get_floor_normal()
	var probe_height: float = body.global_position.y

	if floor_up.y > 0.001:
		probe_height -= (floor_up.x * from_body.x + floor_up.z * from_body.z) / floor_up.y

	_ray.from = Vector3(spot.x, probe_height + tuning.slope_reach, spot.z)
	_ray.to = Vector3(spot.x, probe_height - tuning.slope_reach, spot.z)
	hit = body.get_world_3d().direct_space_state.intersect_ray(_ray)

	if hit.is_empty():
		return Vector3.ZERO

	normal = hit.normal

	if normal.angle_to(Vector3.UP) > body.floor_max_angle:
		return Vector3.ZERO

	slope = Vector3(-normal.x, 0.0, -normal.z) / normal.y
	slope.y = (
		hit.position.y - body.global_position.y - slope.x * from_body.x - slope.z * from_body.z
	)

	return slope


## Lowers the hips until the standing feet reach their ground (feet: in the world).
func _sink_hips(skeleton: Skeleton3D, feet: Array[Transform3D], follow_share: float) -> void:
	var asked: float = 0.0
	var floor_height: float = skeleton.global_position.y
	var down: Vector3

	for side in LEGS.size():
		var hip: Vector3 = (
			skeleton.global_transform * skeleton.get_bone_global_pose(_bones[side][0]).origin
		)
		var ankle: Vector3 = feet[side].origin
		var toes: Vector3 = (
			skeleton.global_transform * skeleton.get_bone_global_pose(_bones[side][3]).origin
		)
		var reach: float = maxf(_leg_length * REACH_SHARE, hip.distance_to(ankle))
		var away: Vector3 = hip - ankle
		var highest: float = sqrt(maxf(reach * reach - away.x * away.x - away.z * away.z, 0.0))
		var stands: float = 1.0 - smoothstep(LIFTED.x, LIFTED.y, toes.y - floor_height)

		asked = maxf(asked, (away.y - _rise_at(side, ankle) - highest) * stands)

	_sink = lerpf(_sink, minf(asked, MAX_SINK), follow_share)
	down = skeleton.global_basis.inverse() * Vector3.DOWN * _sink
	skeleton.set_bone_pose_position(
		_hips, skeleton.get_bone_pose_position(_hips) + BattleBreath.above(skeleton, _hips) * down
	)


## The knee keeps bending to the side the clip bends it: the pole stands out past it.
func _place_pole(skeleton: Skeleton3D, side: int, target: Vector3) -> void:
	var to_world: Transform3D = skeleton.global_transform
	var hip: Vector3 = to_world * skeleton.get_bone_global_pose(_bones[side][0]).origin
	var knee: Vector3 = to_world * skeleton.get_bone_global_pose(_bones[side][1]).origin
	var ankle: Vector3 = to_world * skeleton.get_bone_global_pose(_bones[side][2]).origin
	var out: Vector3 = (knee - hip).slide((ankle - hip).normalized())

	# A straight leg says nothing of the knee: it bends forwards.
	out += to_world.basis.z.normalized() * 0.02
	_poles[side].global_position = (hip + target) * 0.5 + out.normalized() * POLE_DISTANCE


static func _is_uneven(grounds: Array[Vector3]) -> bool:
	return grounds[0].length() > REST or grounds[1].length() > REST


func _wake() -> void:
	active = true
	legs.active = true
	soles.active = true


func _sleep() -> void:
	active = false
	legs.active = false
	soles.active = false
