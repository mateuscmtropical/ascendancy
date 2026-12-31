extends GutTest
## Erguendo o escudo no meio da corrida armada, o broquel não entra no tronco nem nas coxas mais do
## que já entrava no passo de antes ou na guarda parada: o braço do escudo entra por cima do balanço
## da corrida (WeaponHands._show_guard) e não pode varrer o broquel por dentro do corpo no caminho.
## E no passo armado o joelho que sobe não passa pelo broquel. Regressão medida em 15/12 (60
## quadros/s): o broquel ficava à frente do meio do peito, baixo, e o joelho direito entrava nele
## 7,3 cm na corrida rápida e 7,1 trotando; agora ele vai 6 cm para fora e 6 para cima
## (sword_moves.CARRY) e fica em 1,3 / 1,4. Erguendo a guarda, o pior quadro é o primeiro, ainda
## na pose do passo, e a guarda sai do corpo em 0,1 s.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const GAME_FPS: int = 60
const DRAW_SECONDS: float = 1.4
const RUN_SECONDS: float = 1.5
## a sprint stride (both feet) is under 1 s
const STRIDE_SECONDS: float = 1.0
const GUARD_SECONDS: float = 0.8
## every how many of the buckler's vertices the probe takes
const VERTEX_STRIDE: int = 7
## what the capsules' guessed radii leave room for beyond the standing guard (número do Claude,
## dono não escolheu)
const TOLERANCE: float = 0.015
## the gait's modifier (none: trot)
const GAITS: Array = [[&"sprint"], [&""], [&"walk"]]
## the clips of what he does between one step and another (MoveShift) with the buckler on the arm
const PASSING_CLIPS: String = "moves/*_Armed"
const CLIP_FPS: float = 30.0

var _player: PlayerController
var _hands: WeaponHands
var _fighter: UnarmedFighter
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
	_fighter = _player.get_node("UnarmedFighter")
	_model = _player.get_node("CharacterModel")
	_anchors.clear()

	for capsule in ApparelSway.BODY_CAPSULES:
		_anchor(capsule[0])
		_anchor(capsule[1])

	_anchor(WeaponHands.OFF_BONE)

	Engine.max_fps = GAME_FPS
	await wait_physics_frames(5)
	_hands.toggle_drawn()
	await wait_seconds(DRAW_SECONDS)


func after_each() -> void:
	Engine.max_fps = 0
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	Input.action_release(&"walk")


func test_running_and_raising_the_shield_keep_the_buckler_out_of_the_body(
	case: Array = use_parameters(GAITS)
) -> void:
	var gait: StringName = case[0]
	var standing: float
	var stepping: float
	var running: float

	_fighter.set_blocking(true)
	await _deepest_over(GUARD_SECONDS)
	standing = await _deepest_over(GUARD_SECONDS)
	_fighter.set_blocking(false)
	await wait_seconds(GUARD_SECONDS)

	Input.action_press(&"move_forward")
	if gait != &"":
		Input.action_press(gait)
	await wait_seconds(RUN_SECONDS)
	stepping = await _deepest_over(STRIDE_SECONDS)
	_fighter.set_blocking(true)
	running = await _deepest_over(GUARD_SECONDS)

	gut.p(
		(
			"%s: buckler %.1f cm into the body raising the guard, %.1f in the stride, %.1f standing"
			% [gait if gait else &"trot", running * 100.0, stepping * 100.0, standing * 100.0]
		)
	)
	assert_lt(
		stepping,
		TOLERANCE,
		"%s: the knee %.1f cm into the buckler" % [gait if gait else &"trot", stepping * 100.0]
	)
	assert_lt(
		running,
		maxf(stepping, standing) + TOLERANCE,
		(
			"%s: the buckler %.1f cm into the body raising the guard (stride %.1f, standing %.1f)"
			% [gait if gait else &"trot", running * 100.0, stepping * 100.0, standing * 100.0]
		)
	)


## Braking, turning back, throwing a foot to the side and landing bring the knees up as much as the
## run: they went 7 to 10 cm into the buckler (31/12). At rest it already sits against the hip.
func test_no_knee_goes_through_the_buckler_between_two_steps() -> void:
	var animation: AnimationPlayer = _model.get_node("AnimationPlayer")
	var hand: Transform3D = (_anchors[WeaponHands.OFF_BONE] as Node3D).global_transform
	var held: PackedVector3Array = hand.affine_inverse() * _buckler_points()
	var clips: Array = Array(animation.get_animation_list()).filter(
		func(clip: String) -> bool: return clip.match(PASSING_CLIPS)
	)
	var resting: float = _deepest_in(animation, "melee/Idle_Armed", held)

	assert_gt(clips.size(), 15)
	assert_gt(held.size(), 100)

	for clip: String in clips:
		var deepest: float = _deepest_in(animation, clip, held)

		assert_lt(
			deepest, resting + TOLERANCE, "%s: %.1f cm into the buckler" % [clip, deepest * 100.0]
		)


## The most the buckler (held: its points from the hand) sits inside the body in that clip.
func _deepest_in(animation: AnimationPlayer, clip: String, held: PackedVector3Array) -> float:
	var skeleton: Skeleton3D = _model.skeleton()
	var deepest: float = -INF

	animation.play(clip)

	for frame in ceili(animation.get_animation(clip).length * CLIP_FPS):
		animation.seek(frame / CLIP_FPS, true)

		for bone: StringName in _anchors:
			(_anchors[bone] as Node3D).global_transform = (
				skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
			)

		var points: PackedVector3Array = (
			(_anchors[WeaponHands.OFF_BONE] as Node3D).global_transform * held
		)

		for capsule in ApparelSway.BODY_CAPSULES:
			deepest = maxf(deepest, _depth_into(capsule, points))

	return deepest


func _deepest_over(seconds: float) -> float:
	var deepest: float = -INF
	var left: float = seconds

	while left > 0.0:
		await wait_process_frames(1)
		left -= get_process_delta_time()
		deepest = maxf(deepest, _deepest_now())

	return deepest


func _deepest_now() -> float:
	var points: PackedVector3Array = _buckler_points()
	var depths: Array = ApparelSway.BODY_CAPSULES.map(
		func(capsule: Array) -> float: return _depth_into(capsule, points)
	)

	return depths.max()


func _buckler_points() -> PackedVector3Array:
	var holders: Array = _model.find_children("*", "BoneAttachment3D", true, false).filter(
		func(node: BoneAttachment3D) -> bool:
			return node.bone_name == WeaponHands.OFF_BONE and node.get_child_count() > 0
	)
	var meshes: Array = []
	var points: PackedVector3Array = PackedVector3Array()

	for holder: Node in holders:
		meshes.append_array(holder.find_children("*", "MeshInstance3D", true, false))

	for mesh_instance: MeshInstance3D in meshes:
		points.append_array(_world_vertices(mesh_instance))

	return points


func _world_vertices(mesh_instance: MeshInstance3D) -> PackedVector3Array:
	var vertices: PackedVector3Array = mesh_instance.mesh.get_faces()
	var placed: PackedVector3Array = PackedVector3Array()

	for index in range(0, vertices.size(), VERTEX_STRIDE):
		placed.append(mesh_instance.global_transform * vertices[index])

	return placed


## How far the deepest of the points sits inside the capsule (negative: the gap left).
func _depth_into(capsule: Array, points: PackedVector3Array) -> float:
	var from_bone: Node3D = _anchors[capsule[0]]
	var side: Vector3 = from_bone.global_basis.x.normalized() * float(capsule[3])
	var top: Vector3 = from_bone.global_position + side
	var bottom: Vector3 = (_anchors[capsule[1]] as Node3D).global_position + side
	var deepest: float = -INF

	for point in points:
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(point, top, bottom)
		deepest = maxf(deepest, float(capsule[2]) - point.distance_to(closest))

	return deepest


func _anchor(bone: StringName) -> void:
	if _anchors.has(bone):
		return

	var anchor: BoneAttachment3D = BoneAttachment3D.new()

	anchor.bone_name = bone
	_model.skeleton().add_child(anchor)
	_anchors[bone] = anchor
