extends GutTest
## A capa de viagem não entra nas costas do herói: correr para a frente e parar de uma vez, e
## nenhum osso solto do pano passa para dentro da pele do tronco que está atrás dele. (No jogo o
## colete aparecia através do pano no meio das costas logo depois de parar: o pano entrava 16 cm.)

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TRUNK_WORDS: Array[String] = ["pelvis", "spine", "neck"]
## Pele que conta como "atrás de um osso do pano": a que está a menos disto dele em altura e de
## lado (de lado é pouco: o pano que dá a volta no flanco não está dentro das costas).
const HEIGHT_WINDOW: float = 0.07
const SIDE_WINDOW: float = 0.03
## O osso do pano é o meio dele: pode encostar na pele até esta folga.
const TOUCH: float = 0.01
const RUN_FRAMES: int = 40
const SETTLE_FRAMES: int = 45
## The springs throw the cloth farther the fewer the frames: this is the pace of a struggling PC.
const SLOW_FPS: int = 30
const FALL_SPEED: float = 8.0
## Moments of the clip of the fall each run of the last test starts from.
const FALL_STARTS: int = 24

var _player: PlayerController
var _skeleton: Skeleton3D
## Um ponto da pele do tronco: o osso que mais o puxa e onde ele está nesse osso.
var _skin_bones: PackedInt32Array = PackedInt32Array()
var _skin_points: PackedVector3Array = PackedVector3Array()
var _behind: Vector3
var _deepest: float = -INF


func before_each() -> void:
	var inventory: Inventory

	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	inventory = _player.get_node("Inventory")
	_skeleton = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	await wait_seconds(0.2)
	_player.set_physics_process(false)
	_skeleton.find_children("*", "MeshInstance3D", false, false).map(_take_trunk_skin)
	inventory.add_item(&"gibao", 1)
	inventory.equip(&"gibao")
	await wait_seconds(0.5)
	_behind = _behind_the_back()


func test_the_cloth_stays_behind_the_back_when_the_hero_stops_dead() -> void:
	_skeleton.skeleton_updated.connect(_measure)
	# O modelo olha para +Z: é para lá que ele corre de frente.
	await _run(Vector3.BACK)
	await wait_process_frames(SETTLE_FRAMES)

	gut.p("cloth deepest into the back: %.1f cm" % (_deepest * 100.0))
	assert_gt(_deepest, -INF, "there is skin of the back behind the cloth to measure against")
	assert_lt(_deepest, TOUCH, "no loose bone of the cloth in front of the skin of the back")


## Stopping and landing, the cloth used to swing through the flank to the front of the belly.
func test_the_cloth_never_swings_round_to_the_front() -> void:
	var ahead: Array[float] = [-INF]

	Engine.max_fps = SLOW_FPS
	_skeleton.skeleton_updated.connect(func() -> void: ahead[0] = maxf(ahead[0], _cloth_ahead()))
	await _move(Vector3.BACK * PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN])
	await wait_process_frames(SETTLE_FRAMES)
	await _move(Vector3.DOWN * FALL_SPEED)
	await wait_process_frames(SETTLE_FRAMES)
	Engine.max_fps = 0

	gut.p("cloth farthest to the front of the pelvis: %.1f cm" % (ahead[0] * 100.0))
	assert_lt(ahead[0], 0.1, "the cloth stays at the back of the hips")


## The same with every frame given by hand, so that it is the same on any machine, and from any
## moment of the clip of the fall: with a wall that let a link through, some went to 10 cm.
func test_no_moment_of_the_fall_throws_the_cloth_to_the_front() -> void:
	_assert_no_fall_throws_the_cloth(1)


## The same where he is drawn twice for each step he takes, which is how a screen faster than the
## physics shows him and how the waits of GUT move him in the test that runs in real time: there a
## link that points straight at the wall went through his chest, 12 cm ahead of the pelvis.
func test_nor_on_a_screen_faster_than_the_physics() -> void:
	_assert_no_fall_throws_the_cloth(2)


func _assert_no_fall_throws_the_cloth(frames_a_step: int) -> void:
	var run: Vector3 = Vector3.BACK * PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN]
	var clip: AnimationPlayer = _player.find_children("*", "AnimationPlayer", true, false)[0]
	var ahead: Array[float] = [-INF]

	_skeleton.skeleton_updated.connect(func() -> void: ahead[0] = maxf(ahead[0], _cloth_ahead()))
	_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	clip.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	for start in FALL_STARTS:
		clip.seek(clip.current_animation_length * start / FALL_STARTS, true)

		for velocity: Vector3 in [Vector3.ZERO, run, Vector3.ZERO, Vector3.DOWN * FALL_SPEED]:
			for frame in SETTLE_FRAMES if velocity == Vector3.ZERO else SLOW_FPS * frames_a_step:
				if frame % frames_a_step == 0:
					_player.global_position += velocity / SLOW_FPS

				clip.advance(1.0 / SLOW_FPS)
				_skeleton.advance(1.0 / SLOW_FPS)
				_skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)

	gut.p("cloth farthest to the front of the pelvis, by hand: %.1f cm" % (ahead[0] * 100.0))
	assert_gt(ahead[0], -INF, "the cloth was measured")
	assert_lt(ahead[0], 0.06, "the cloth stays at the back of the hips from any moment of the fall")


func _move(velocity: Vector3) -> void:
	for frame in SLOW_FPS:
		_player.global_position += velocity / SLOW_FPS
		await wait_process_frames(1)


## How far (m) the loose bone nearest the front is ahead of the pelvis.
func _cloth_ahead() -> float:
	var pelvis: Vector3 = _skeleton.get_bone_global_pose(_skeleton.find_bone("pelvis")).origin
	var gaps: Array = ApparelSway.sway_bones(_skeleton).map(_gap_behind.bind(pelvis))

	return -(gaps.min() as float)


func _gap_behind(bone_name: String, pelvis: Vector3) -> float:
	var cloth: Vector3 = _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name)).origin

	return (cloth - pelvis).dot(_behind)


func _run(heading: Vector3) -> void:
	var step: Vector3 = (
		heading * PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN] / 60.0
	)

	for frame in RUN_FRAMES:
		_player.global_position += step
		await wait_process_frames(1)


## Os pontos da pele que o tronco puxa, de uma malha do corpo (a da capa fica de fora).
func _take_trunk_skin(mesh: MeshInstance3D) -> void:
	var skin: Skin = mesh.skin

	if skin == null or _is_cloth(skin):
		return

	for surface in mesh.mesh.get_surface_count():
		_take_surface(mesh.mesh.surface_get_arrays(surface), skin)


func _is_cloth(skin: Skin) -> bool:
	return range(skin.get_bind_count()).any(
		func(bind: int) -> bool: return _bind_name(skin, bind).begins_with(ApparelSway.BONE_PREFIX)
	)


func _take_surface(arrays: Array, skin: Skin) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_point: int = bones.size() / points.size()

	for index in points.size():
		_take_point(points[index], skin, _strongest(bones, weights, index * per_point, per_point))


func _strongest(bones: PackedInt32Array, weights: PackedFloat32Array, from: int, count: int) -> int:
	var slots: Array = range(from, from + count)

	slots.sort_custom(func(a: int, b: int) -> bool: return weights[a] > weights[b])

	return bones[slots[0]]


func _take_point(point: Vector3, skin: Skin, bind: int) -> void:
	var bone_name: String = _bind_name(skin, bind)

	if not TRUNK_WORDS.any(func(word: String) -> bool: return bone_name.contains(word)):
		return

	_skin_bones.append(_skeleton.find_bone(bone_name))
	_skin_points.append(skin.get_bind_pose(bind) * point)


func _bind_name(skin: Skin, bind: int) -> String:
	var bind_name: String = skin.get_bind_name(bind)

	return bind_name if bind_name != "" else _skeleton.get_bone_name(skin.get_bind_bone(bind))


## Para trás das costas, no esqueleto: do peito para o primeiro osso solto do meio do pano.
func _behind_the_back() -> Vector3:
	var chest: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone("spine_03")).origin
	var cloth: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone("sway_1_0")).origin

	return ((cloth - chest) * Vector3(1.0, 0.0, 1.0)).normalized()


func _measure() -> void:
	var poses: Dictionary[int, Transform3D] = {}
	var skin: PackedVector3Array = PackedVector3Array()

	for index in _skin_points.size():
		skin.append(_pose_of(_skin_bones[index], poses) * _skin_points[index])

	for bone_name: String in ApparelSway.sway_bones(_skeleton):
		var cloth: Vector3 = _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name)).origin

		_deepest = maxf(_deepest, _depth(cloth, skin))


func _pose_of(bone: int, poses: Dictionary[int, Transform3D]) -> Transform3D:
	if not poses.has(bone):
		poses[bone] = _skeleton.get_bone_global_pose(bone)

	return poses[bone]


## Quanto o osso do pano está à frente da pele das costas mais saliente perto dele (negativo:
## atrás).
func _depth(cloth: Vector3, skin: PackedVector3Array) -> float:
	var deepest: float = -INF
	var side: Vector3 = _behind.cross(Vector3.UP)

	for point: Vector3 in skin:
		var away: Vector3 = point - cloth

		if absf(away.y) < HEIGHT_WINDOW and absf(away.dot(side)) < SIDE_WINDOW:
			deepest = maxf(deepest, away.dot(_behind))

	return deepest
