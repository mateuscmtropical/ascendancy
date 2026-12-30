class_name SheathSwing
extends RefCounted
## The scabbard (and the sword in it) hangs from the belt and swings away when a leg comes into
## it: about its hanger (the grip), just far enough for the blade to clear the left thigh and
## calf, then back to its rest more slowly. Rigid on the pelvis, the blade went up to 6 cm through
## the left thigh in the kick chain (P2, 2026-12-13).

## leg bone, the next bone down and the radius of the leg round them (m), about the character's
## mesh plus half the blade's thickness and the 1-2 cm a fast knee moves in the frame the anchors
## lag behind
const LEFT_LEG: Array = [[&"thigh_l", &"calf_l", 0.11], [&"calf_l", &"foot_l", 0.085]]
const RIGHT_LEG: Array = [[&"thigh_r", &"calf_r", 0.11], [&"calf_r", &"foot_r", 0.085]]
const BLADE_SHARES: Array[float] = [0.2, 0.4, 0.6, 0.8, 1.0]
const PUSHES_PER_FRAME: int = 3
const RETURN_SECONDS: float = 0.3
## Walking and trotting with the sword on the belt, the forearm of that side swung through the
## scabbard (3.9 and 1.4 cm): how far the arm hangs out from the body in each step (rad). Número
## do Claude, o dono não escolheu.
const ARM_OUT_BY_STEP: Dictionary[StringName, float] = {&"ual1/Walk": 0.14, &"ual1/Jog_Fwd": 0.07}
const ARM_OUT_PER_SECOND: float = 0.6

## The leg on the side it hangs.
var _leg: Array
var _weapon: Node3D
var _riders: Array[Node3D] = []
var _rest: Transform3D
var _grip: Vector3
var _tip: Vector3
var _turn: Quaternion = Quaternion.IDENTITY
var _arm_out: float = 0.0


func _init(leg: Array = LEFT_LEG) -> void:
	_leg = leg


## The scabbard (or the sheathed weapon) as it was just stowed (its rest), or null when there is
## none. Its hanger and point are the markers named `hanger` and `point`.
func follow(
	weapon: Node3D,
	hanger: String = WeaponHands.GRIP_MARKER,
	point: String = WeaponHands.BLADE_TIP_MARKER
) -> void:
	_weapon = weapon
	_riders = []
	_turn = Quaternion.IDENTITY

	if weapon == null:
		return

	_rest = weapon.transform
	_grip = _rest * (weapon.find_child(hanger, true, false) as Node3D).position
	_tip = _rest * (weapon.find_child(point, true, false) as Node3D).position


## Stowed at the same place as the followed one (the sword in its scabbard): turns with it from
## now on.
func carry(rider: Node3D) -> void:
	_riders = [rider]


## `anchor_of(bone)` gives a node at the bone as drawn (after the modifiers). A rider is turned
## too unless `is_rider_free` (something else is placing it, as the hand-over's settle).
func advance(anchor_of: Callable, delta: float, is_rider_free: bool = false) -> void:
	if not is_instance_valid(_weapon):
		return

	var to_holder: Transform3D = (_weapon.get_parent() as Node3D).global_transform.affine_inverse()
	var leg0: Array = _leg[0]
	var leg1: Array = _leg[1]
	var leg0_a: Vector3 = to_holder * (anchor_of.call(leg0[0]) as Node3D).global_position
	var leg0_b: Vector3 = to_holder * (anchor_of.call(leg0[1]) as Node3D).global_position
	var leg0_r: float = float(leg0[2])
	var leg1_a: Vector3 = to_holder * (anchor_of.call(leg1[0]) as Node3D).global_position
	var leg1_b: Vector3 = to_holder * (anchor_of.call(leg1[1]) as Node3D).global_position
	var leg1_r: float = float(leg1[2])

	_turn = _turn.slerp(Quaternion.IDENTITY, minf(delta / RETURN_SECONDS, 1.0))

	for push in PUSHES_PER_FRAME:
		if not _push_out_of(leg0_a, leg0_b, leg0_r, leg1_a, leg1_b, leg1_r):
			break

	var turned_basis: Basis = Basis(_turn)

	_weapon.transform = Transform3D(turned_basis, _grip - turned_basis * _grip) * _rest

	if is_rider_free:
		return

	for rider in _riders:
		if is_instance_valid(rider):
			rider.transform = _weapon.transform


## How far out that side's arm hangs now (BodyAccents.left_arm_out, right_arm_out) while the body
## plays `step`.
func arm_out(step: StringName, delta: float) -> float:
	var target: float = ARM_OUT_BY_STEP.get(step, 0.0) if is_instance_valid(_weapon) else 0.0

	_arm_out = move_toward(_arm_out, target, ARM_OUT_PER_SECOND * delta)

	return _arm_out


## Turns the blade about the grip just enough to take its deepest point out of the leg.
func _push_out_of(
	leg0_a: Vector3,
	leg0_b: Vector3,
	leg0_r: float,
	leg1_a: Vector3,
	leg1_b: Vector3,
	leg1_r: float
) -> bool:
	var blade: Vector3 = Basis(_turn) * (_tip - _grip)
	var deepest_depth: float = 0.0
	var deepest_dir: Vector3 = Vector3.ZERO
	var deepest_share: float = 0.0

	for share in BLADE_SHARES:
		var point: Vector3 = _grip + blade * share
		var away0: Vector3 = point - Geometry3D.get_closest_point_to_segment(point, leg0_a, leg0_b)
		var len0: float = away0.length()
		var depth0: float = leg0_r - len0

		if depth0 > deepest_depth and len0 > 0.001:
			deepest_depth = depth0
			deepest_dir = away0 / len0
			deepest_share = share

		var away1: Vector3 = point - Geometry3D.get_closest_point_to_segment(point, leg1_a, leg1_b)
		var len1: float = away1.length()
		var depth1: float = leg1_r - len1

		if depth1 > deepest_depth and len1 > 0.001:
			deepest_depth = depth1
			deepest_dir = away1 / len1
			deepest_share = share

	if deepest_depth <= 0.0:
		return false

	var axis: Vector3 = blade.cross(deepest_dir)

	if axis.length_squared() < 0.000001:
		return false

	_turn = Quaternion(axis.normalized(), deepest_depth / (blade.length() * deepest_share)) * _turn

	return true
