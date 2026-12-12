extends GutTest
## Quem cai do mapa (sem chão embaixo) volta ao último chão firme; uma queda curta não mexe nele.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _rescue: FallRescue


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(10.0, 1.0, 10.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_rescue = _player.get_node("FallRescue")
	_rescue.rescue_after_seconds = 0.6
	await wait_seconds(0.3)


func test_a_player_falling_through_the_world_comes_back_to_the_last_ground() -> void:
	_player.global_position = Vector3(40.0, -5.0, 0.0)
	await wait_seconds(1.0)

	assert_lt(_player.global_position.distance_to(Vector3.ZERO), 2.0, "back on the floor")
	assert_eq(_player.velocity, Vector3.ZERO)


func test_after_flying_it_comes_back_to_the_ground_not_to_the_air() -> void:
	_player.is_flying = true
	_player.global_position = Vector3(0.0, 20.0, 0.0)
	await wait_seconds(0.3)
	_player.is_flying = false
	_player.global_position = Vector3(40.0, -5.0, 0.0)
	await wait_seconds(1.0)

	assert_lt(_player.global_position.distance_to(Vector3.ZERO), 2.0, "on the floor, not up there")


func test_a_short_fall_onto_the_floor_is_left_alone() -> void:
	_player.global_position = Vector3(3.0, 1.0, 0.0)
	await wait_seconds(1.0)

	assert_almost_eq(_player.global_position.x, 3.0, 0.3, "landed where it fell, not pulled back")
