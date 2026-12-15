extends GutTest
## Sacando e guardando a espada, os antebraços passam por fora da bainha do cinto. Regressão de
## 15/12 (tests/shots/measure_scabbard.tscn): ao soltar o cabo a mão descia direto para a direita e
## o antebraço entrava 4 cm na boca da bainha, e no fim da guarda a mão esquerda passava 4 cm por
## ela na mistura para o descanso.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## forearm bone, the next bone down and the forearm's radius round them (m), about the character's
## mesh; the scabbard's radius
const FOREARMS: Array = [["lowerarm_l", "hand_l", 0.045], ["lowerarm_r", "hand_r", 0.045]]
const SCABBARD_RADIUS: float = 0.03
const SHARES: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
## what the capsules' guessed radii leave room for (the draw's hand at the hilt measures 1.2 cm)
const TOLERANCE: float = 0.015
const GESTURE_SECONDS: float = 1.4

var _player: PlayerController
var _hands: WeaponHands
var _model: CharacterModel
var _anchors: Dictionary = {}


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_hands = _player.get_node("WeaponHands")
	_model = _player.get_node("CharacterModel")
	_anchors.clear()

	for forearm in FOREARMS:
		_anchor(forearm[0])
		_anchor(forearm[1])

	await wait_physics_frames(5)


func test_the_forearms_pass_outside_the_scabbard_drawing_and_sheathing() -> void:
	var deepest: Dictionary = {}

	_hands.toggle_drawn()
	deepest["draw"] = await _deepest_over(GESTURE_SECONDS)
	_hands.toggle_drawn()
	deepest["sheathe"] = await _deepest_over(GESTURE_SECONDS)

	for gesture in deepest:
		assert_lt(
			deepest[gesture],
			TOLERANCE,
			"%s: a forearm %.1f cm into the scabbard" % [gesture, deepest[gesture] * 100.0]
		)


func _deepest_over(seconds: float) -> float:
	var deepest: float = 0.0
	var left: float = seconds

	while left > 0.0:
		await wait_process_frames(1)
		left -= get_process_delta_time()
		deepest = maxf(deepest, _deepest_now())

	return deepest


func _deepest_now() -> float:
	var scabbards: Array = _model.find_children("*", "Node3D", true, false).filter(
		func(node: Node) -> bool:
			return node.has_meta(WeaponMounts.SCABBARD_META) and node.is_inside_tree()
	)

	if scabbards.is_empty():
		return 0.0

	var holder: Node3D = scabbards[0]
	var top: Vector3 = (holder.find_child("scabbard_mouth", true, false) as Node3D).global_position
	var point: Vector3 = (
		(holder.find_child("scabbard_point", true, false) as Node3D).global_position
	)
	var depths: Array = FOREARMS.map(
		func(forearm: Array) -> float: return _depth(forearm, top, point)
	)

	return depths.max()


func _depth(forearm: Array, top: Vector3, point: Vector3) -> float:
	var elbow: Vector3 = (_anchors[forearm[0]] as Node3D).global_position
	var wrist: Vector3 = (_anchors[forearm[1]] as Node3D).global_position
	var depths: Array = SHARES.map(
		func(share: float) -> float:
			var probe: Vector3 = top.lerp(point, share)
			var closest: Vector3 = Geometry3D.get_closest_point_to_segment(probe, elbow, wrist)
			return float(forearm[2]) + SCABBARD_RADIUS - probe.distance_to(closest)
	)

	return depths.max()


func _anchor(bone: String) -> void:
	var anchor: BoneAttachment3D = BoneAttachment3D.new()

	anchor.bone_name = bone
	_model.skeleton().add_child(anchor)
	_anchors[bone] = anchor
