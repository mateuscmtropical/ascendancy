extends GutTest
## Cada ensaio termina depois de um número fixo de passos, inclusive sem avanço.

const HERO := preload("res://features/player/player.tscn")
var _hero: PlayerController
var _camera: PlayerCamera


## Isola o emissor de riscos. A colisão, a freada e a câmera continuam nas classes reais.
class WithoutWind:
	extends DashTrail

	var origin: Vector3

	func begin(way: Vector3, at: Vector3) -> void:
		origin = at
		super(way, at)

	func follow(seconds: float, _at: Vector3) -> void:
		super(seconds, origin)


func before_each() -> void:
	_box(Vector3.DOWN * 0.5, Vector3(30, 1, 30))
	_hero = HERO.instantiate()
	add_child_autoqfree(_hero)
	_camera = _hero.get_node(^"CameraYaw")
	await wait_physics_frames(5)


func after_each() -> void:
	for action in [&"move_forward", &"move_right", &"sprint"]:
		Input.action_release(action)


func test_dash_slides_into_a_corner_and_returns_control() -> void:
	_box(Vector3(1, 1, 0), Vector3(1, 3, 12))
	_box(Vector3(0, 1, -3), Vector3(12, 3, 1))
	var dodge: PlayerDodge = _hero.get_node(^"PlayerDodge")
	var model: CharacterModel = _hero.get_node(^"CharacterModel")
	dodge._trail.queue_free()
	dodge._trail = WithoutWind.new(model)
	dodge.add_child(dodge._trail)
	await wait_physics_frames(2)
	var peak := 0.0
	var parts := 0
	for attempt in 3:
		dodge.start(Vector3(1, 0, -1).normalized())
		assert_true(dodge.is_rolling())
		for frame in 45:
			await get_tree().physics_frame
			peak = maxf(peak, _camera.rush.lag.length())
		if attempt == 0:
			parts = dodge._trail._echoes[0].get_child_count()
			assert_gt(parts, 0)
		assert_eq(dodge._trail._echoes[0].get_child_count(), parts)
		assert_false(dodge.is_rolling())
		assert_true(_hero.is_physics_processing())
		assert_between(_hero.global_position.z, -2.5, -1.0)
		assert_lt(_hero.global_position.x, 0.5)
	assert_gt(peak, 0.0)
	assert_lte(peak, CameraRush.LAG_LONGEST)
	await wait_physics_frames(90)
	assert_false(_camera.rush.is_running())
	assert_false(dodge._trail.is_processing())


func test_sprint_over_step_into_two_walls_settles_without_more_emitters() -> void:
	_box(Vector3(0, 0.12, -3), Vector3(10, 0.24, 4))
	_box(Vector3(2, 1, 0), Vector3(1, 4, 14))
	_box(Vector3(0, 1, -4), Vector3(12, 4, 1))
	var dust: StepDust = _hero._dust
	var pool := dust.get_children()
	Input.action_press(&"move_forward")
	Input.action_press(&"move_right")
	Input.action_press(&"sprint")
	await wait_physics_frames(80)
	var corner := _hero.global_position
	assert_between(corner.y, 0.22, 0.27)
	assert_between(corner.x, 0.8, 1.5)
	assert_between(corner.z, -3.5, -2.8)
	await wait_physics_frames(100)
	assert_lt(_hero.global_position.distance_to(corner), 0.05)
	assert_eq(_camera.glide, Vector3.ZERO)
	assert_eq(dust.get_children(), pool)
	assert_eq(pool.size(), 3)


func test_advancing_cut_brakes_at_living_armor() -> void:
	var armor := Creature.new()
	armor.species = Creature.Species.LIVING_ARMOR
	armor.prey = _hero
	armor.group = [armor]
	armor.ground = func(_x: float, _z: float) -> float: return 0.0
	armor.position = Vector3(0, 0, -2)
	add_child_autoqfree(armor)
	armor.alert()
	await wait_process_frames(2)
	armor.set_physics_process(false)
	assert_true(armor._body.is_in_group(TargetLock.GROUP))
	var fighter: UnarmedFighter = _hero.get_node(^"UnarmedFighter")
	(_hero.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(4)
	Input.action_press(&"move_forward")
	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	assert_true(_hero._travel.is_carrying(fighter))
	assert_not_null(_hero._travel._foe)
	var nearest := 2.0
	for frame in 35:
		await get_tree().physics_frame
		if not _hero._travel.is_carrying(fighter):
			break
		nearest = minf(nearest, armor.global_position.distance_to(_hero.global_position))
	Input.action_release(&"move_forward")
	assert_lt(nearest, 2.0)
	assert_gte(nearest, BlowTravel.STAND_OFF - 0.05)
	await wait_physics_frames(90)
	assert_false(fighter.is_attacking())
	assert_lt(_hero.velocity.length(), 0.1)


func test_blocked_blade_and_abrupt_reversals_keep_a_bounded_ribbon() -> void:
	var tip := Node3D.new()
	var trail := BladeTrail.new()
	_hero.add_child(tip)
	_hero.add_child(trail)
	trail.follow(_hero, tip)
	trail.start_cut()
	for frame in 512:
		tip.position = Vector3.UP if frame < 256 else Vector3(2 if frame % 2 else -2, 1, 0)
		trail._process(0.0)
		if frame == 255 or frame == 511:
			trail._lay_places()
			assert_eq(trail._tips.size(), BladeTrail.MAX_SAMPLES)
			assert_lte(
				trail._place_tips.size(), (BladeTrail.MAX_SAMPLES - 1) * BladeTrail.CURVE_STEPS + 1
			)
	trail.stop_cut()
	trail._process(1.0)
	assert_false(trail.is_fading())
	assert_false(trail.is_processing())


func test_camera_repeatedly_passes_the_same_armor_without_accumulating_blockers() -> void:
	var blocker := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	blocker.add_child(mesh)
	add_child_autofree(blocker)
	SightClearer.watch(blocker, Vector2(0.5, 2.0))
	var clearer := _camera._clearer
	var eye := Vector3(0, 1, 4)
	var initial := blocker.tree_exiting.get_connections().size()
	for cycle in 20:
		blocker.position = Vector3(0, 0, 2)
		clearer.look(0.2, eye, Vector3.UP)
		assert_true(clearer.is_faded(blocker))
		blocker.position = Vector3(4, 0, 2)
		clearer.look(0.2, eye, Vector3.UP)
		assert_false(clearer.is_faded(blocker))
		assert_eq(blocker.tree_exiting.get_connections().size(), initial)
	await wait_process_frames(20)
	assert_almost_eq(mesh.transparency, 0.0, 0.001)


## A plataforma pode sumir entre o movimento na física e a última atualização da pose.
func test_removed_step_releases_the_feet_before_the_next_physics_tick() -> void:
	var feet := HeroFeet.of(_hero.get_node(^"CharacterModel"))
	var step := StaticBody3D.new()
	_hero.get_parent().add_child(step)
	step.position = Vector3(3, 0.24, -1)
	feet.ground = step
	feet.hold()
	feet._process_modification_with_delta(1.0 / 60.0)
	assert_eq(feet._ground.place(), step.global_transform)
	step.free()
	feet._process_modification_with_delta(1.0 / 60.0)
	assert_eq(feet._ground.place(), Transform3D.IDENTITY)
	assert_true(feet.planted_at(0).is_finite())


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)
