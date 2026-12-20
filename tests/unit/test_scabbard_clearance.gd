extends GutTest
## Sacando e guardando a espada, os antebraços passam por fora da bainha do cinto. Regressão de
## 15/12 (tests/shots/measure_scabbard.tscn): ao soltar o cabo a mão descia direto para a direita e
## o antebraço entrava 4 cm na boca da bainha, e no fim da guarda a mão esquerda passava 4 cm por
## ela na mistura para o descanso. E sacando no instante em que solta a corrida rápida, a mão
## esquerda saía do balanço da corrida 36 cm à frente e varria para trás por dentro da bainha
## (5,1 cm num quadro).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## forearm bone, the next bone down and the forearm's radius round them (m), about the character's
## mesh; the scabbard's radius
const FOREARMS: Array = [["lowerarm_l", "hand_l", 0.045], ["lowerarm_r", "hand_r", 0.045]]
const SCABBARD_RADIUS: float = 0.03
const SHARES: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
## what the capsules' guessed radii leave room for (the draw's hand at the hilt measures 1.2 cm)
const TOLERANCE: float = 0.015
const GESTURE_SECONDS: float = 1.4
const SPRINT_SECONDS: float = 1.5
## the gait's modifier (none: trot) and whether the switch draws (else it sheathes)
const STOPPING_CASES: Array = [
	[&"sprint", true],
	[&"", true],
	[&"walk", true],
	[&"sprint", false],
	[&"", false],
	[&"walk", false],
]
## a sprint stride (both feet) is under 1 s; how near the hand must be back to its furthest swing
## the sweep shows between frames at the game's rate (at 115 frames a second it hid)
const GAME_FPS: int = 60
const STRIDE_SECONDS: float = 1.0
const SWING_SLACK: float = 0.01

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


## P2: unarmed, the left forearm swung 3.9 cm (walk) and 1.4 cm (trot) through the scabbard.
func test_the_left_arm_swings_outside_the_scabbard(
	gait: StringName = use_parameters([&"walk", &""])
) -> void:
	var deepest: float

	Input.action_press(&"move_forward")
	if gait != &"":
		Input.action_press(gait)
	await wait_seconds(1.0)
	deepest = await _deepest_over(STRIDE_SECONDS * 2.0)

	assert_lt(deepest, TOLERANCE, "%s: a forearm %.1f cm in" % [gait, deepest * 100.0])


func test_switching_as_the_gait_stops_keeps_the_forearms_outside_the_scabbard(
	case: Array = use_parameters(STOPPING_CASES)
) -> void:
	var gait: StringName = case[0]
	var is_drawing: bool = case[1]
	var deepest: float

	Engine.max_fps = GAME_FPS

	if not is_drawing:
		_hands.toggle_drawn()
		await wait_seconds(GESTURE_SECONDS)

	Input.action_press(&"move_forward")
	if gait != &"":
		Input.action_press(gait)
	await wait_seconds(SPRINT_SECONDS)
	await _left_hand_at_its_furthest_forward()
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	Input.action_release(&"walk")
	_hands.toggle_drawn()
	deepest = await _deepest_over(GESTURE_SECONDS)

	assert_lt(
		deepest,
		TOLERANCE,
		(
			"%s, draw %s: a forearm %.1f cm in"
			% [gait if gait else &"trot", is_drawing, deepest * 100.0]
		)
	)


func after_each() -> void:
	Engine.max_fps = 0
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	Input.action_release(&"walk")


## Waits through one stride for the left hand's furthest swing forward, then until it is back
## there (the worst moment to draw: the hand has the longest way back past the scabbard).
func _left_hand_at_its_furthest_forward() -> void:
	var furthest: float = -INF
	var left: float = STRIDE_SECONDS

	while left > 0.0:
		await wait_process_frames(1)
		left -= get_process_delta_time()
		furthest = maxf(furthest, _left_hand_forward())

	while _left_hand_forward() < furthest - SWING_SLACK:
		await wait_process_frames(1)


func _left_hand_forward() -> float:
	var wrist: Vector3 = (_anchors["hand_l"] as Node3D).global_position
	var facing: Vector3 = _model.global_basis.z.normalized()

	return (wrist - _model.global_position).dot(facing)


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
