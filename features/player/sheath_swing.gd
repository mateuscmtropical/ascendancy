class_name SheathSwing
extends RefCounted
## The scabbard (and the sword in it) hangs from the belt and swings away when a leg comes into it: about its
## hanger (the grip), just far enough for the blade to clear the left thigh and calf, then back to its rest more
## slowly.
## Rigid on the pelvis, the blade went up to 6 cm through the left thigh in the kick chain (P2, 2026-12-13).

## leg bone, the next bone down and the radius of the leg round them (m), about the character's mesh plus
## half the blade's thickness and the 1-2 cm a fast knee moves in the frame the anchors lag behind
const LEGS: Array = [[&"thigh_l", &"calf_l", 0.11], [&"calf_l", &"foot_l", 0.085]]
const BLADE_SHARES: Array[float] = [0.2, 0.4, 0.6, 0.8, 1.0]
const PUSHES_PER_FRAME: int = 3
const RETURN_SECONDS: float = 0.3

var _weapon: Node3D
var _riders: Array[Node3D] = []
var _rest: Transform3D
var _grip: Vector3
var _tip: Vector3
var _turn: Quaternion = Quaternion.IDENTITY


## The scabbard (or the sheathed weapon) as it was just stowed (its rest), or null when there is none.
## Its hanger and point are the markers named `hanger` and `point`.
func follow(
	weapon: Node3D, hanger: String = WeaponHands.GRIP_MARKER, point: String = WeaponHands.BLADE_TIP_MARKER
) -> void:
	_weapon = weapon
	_riders = []
	_turn = Quaternion.IDENTITY

	if weapon == null:
		return

	_rest = weapon.transform
	_grip = _rest * (weapon.find_child(hanger, true, false) as Node3D).position
	_tip = _rest * (weapon.find_child(point, true, false) as Node3D).position


## Stowed at the same place as the followed one (the sword in its scabbard): turns with it from now on.
func carry(rider: Node3D) -> void:
	_riders = [rider]


## `anchor_of(bone)` gives a node at the bone as drawn (after the modifiers). A rider is turned too unless
## `is_rider_free` (something else is placing it, as the hand-over's settle).
func advance(anchor_of: Callable, delta: float, is_rider_free: bool = false) -> void:
	if not is_instance_valid(_weapon):
		return

	var to_holder: Transform3D = (_weapon.get_parent() as Node3D).global_transform.affine_inverse()
	var legs: Array = LEGS.map(
		func(leg: Array) -> Array:
			return [
				to_holder * (anchor_of.call(leg[0]) as Node3D).global_position,
				to_holder * (anchor_of.call(leg[1]) as Node3D).global_position,
				leg[2],
			]
	)

	_turn = _turn.slerp(Quaternion.IDENTITY, minf(delta / RETURN_SECONDS, 1.0))

	for push in PUSHES_PER_FRAME:
		_push_out_of(legs)

	_weapon.transform = Transform3D(Basis(_turn), _grip - Basis(_turn) * _grip) * _rest

	for rider in _riders.filter(func(node: Node3D) -> bool: return is_instance_valid(node) and not is_rider_free):
		rider.transform = _weapon.transform


## Turns the blade about the grip just enough to take its deepest point out of the leg.
func _push_out_of(legs: Array) -> void:
	var blade: Vector3 = Basis(_turn) * (_tip - _grip)
	var deepest: Array = [0.0, Vector3.ZERO, 0.0]

	for probe in legs.size() * BLADE_SHARES.size():
		var leg: Array = legs[probe / BLADE_SHARES.size()]
		var share: float = BLADE_SHARES[probe % BLADE_SHARES.size()]
		var point: Vector3 = _grip + blade * share
		var away: Vector3 = point - Geometry3D.get_closest_point_to_segment(point, leg[0], leg[1])
		var depth: float = float(leg[2]) - away.length()

		if depth > deepest[0] and away.length() > 0.001:
			deepest = [depth, away.normalized(), share]

	var axis: Vector3 = blade.cross(deepest[1])

	if deepest[0] <= 0.0 or axis.length() < 0.001:
		return

	_turn = Quaternion(axis.normalized(), deepest[0] / (blade.length() * deepest[2])) * _turn
