extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const REACH: float = 50.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func test_the_aim_ray_stops_on_the_first_wall() -> void:
	var space: PhysicsDirectSpaceState3D

	_add_wall(Vector3(0, 1, -12), Destruction.WORLD_LAYER)
	await wait_physics_frames(2)
	space = _stage.get_world_3d().direct_space_state

	assert_almost_eq(
		PlayerCamera.ray_aim_point(space, Vector3.UP, Vector3.FORWARD, REACH).z, -11.5, 0.01
	)


func test_with_nothing_in_the_way_the_aim_falls_back_to_the_full_reach() -> void:
	var space: PhysicsDirectSpaceState3D

	_add_wall(Vector3(0, 1, -12), Destruction.DEBRIS_LAYER)
	await wait_physics_frames(2)
	space = _stage.get_world_3d().direct_space_state

	assert_eq(
		PlayerCamera.ray_aim_point(space, Vector3.UP, Vector3.FORWARD, REACH),
		Vector3.UP + Vector3.FORWARD * REACH,
		"loose debris does not hold the aim"
	)


func test_the_cut_heads_flat_toward_the_aim_and_ignores_an_aim_at_the_feet() -> void:
	var body: Node3D = Node3D.new()
	var spell: CleaveSpell = CleaveSpell.new()

	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	assert_eq(spell.cut_direction(), Vector3.BACK, "no aim: where the body looks")

	spell.aim_at(Vector3(10, 6, 0))

	assert_eq(spell.cut_direction(), Vector3.RIGHT, "toward the aim, flat")
	assert_almost_eq(spell.cut_line()[0].y, CleaveSpell.CUT_HEIGHT, 0.001, "at chest height")

	spell.aim_at(Vector3(0.5, 0, 0.5))

	assert_eq(spell.cut_direction(), Vector3.BACK, "an aim at the feet gives no heading")


func test_charging_turns_the_body_to_the_middle_of_the_screen_and_aims_the_spell() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var cleave: CleaveSpell
	var model: Node3D
	var camera_yaw: Node3D
	var heading: Vector3

	_add_floor()
	_stage.add_child(player)
	cleave = player.get_node("CleaveSpell")
	model = player.get_node("CharacterModel")
	camera_yaw = player.get_node("CameraYaw")
	camera_yaw.rotation.y = PI / 2.0
	await wait_physics_frames(2)
	cleave.begin_charge()
	await wait_physics_frames(40)
	heading = Vector3(model.global_basis.z.x, 0.0, model.global_basis.z.z).normalized()
	cleave.cancel()

	assert_true(cleave.is_aimed)
	assert_almost_eq(cleave.cut_direction().dot(Vector3.LEFT), 1.0, 0.02, "the cut goes left")
	assert_almost_eq(heading.dot(Vector3.LEFT), 1.0, 0.02, "the body turned to the aim")


func _add_wall(center: Vector3, layer: int) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(6.0, 4.0, 1.0)
	shape.shape = box
	wall.collision_layer = layer
	wall.add_child(shape)
	wall.position = center
	_stage.add_child(wall)


func _add_floor() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)
