extends GutTest
## O teletransporte pelo mapa (o dono, 20/12): o herói chega ao lugar clicado em cima do chão.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const HILLS: Vector2 = Vector2(1500.0, 900.0)
## Até onde o lugar livre pode ficar do ponto clicado (a praça da cidade tem torre no meio).
const NEAR: float = 45.0
const BIG_CITY: Vector2 = Vector2(3650.0, -3650.0)
const FALL_FRAMES: int = 90

var _hub: Node3D
var _player: PlayerController
var _world: OpenWorld


func before_each() -> void:
	_hub = HUB_SCENE.instantiate()
	add_child_autofree(_hub)
	_player = _hub.get_node("Player")
	_world = _hub.get_node("OpenWorld")
	_hub.start_playing(0)


func test_the_hero_lands_on_the_ground_wherever_the_map_sends() -> void:
	var map: WorldMapScreen = _player.get_node("WorldMapScreen")

	for spot: Vector2 in [HILLS, BIG_CITY, Vector2.ZERO]:
		map.travel_chosen.emit(spot)
		await wait_physics_frames(FALL_FRAMES)

		var here: Vector3 = _player.global_position
		var ground: float = _world.ground_at(here.x, here.z)

		assert_lt(Vector2(here.x, here.z).distance_to(spot), NEAR, "chegou em %s" % spot)
		assert_true(_player.is_on_floor(), "de pé em %s" % spot)

		if not is_nan(ground):
			assert_almost_eq(here.y, ground, 1.5, "no chão, não no telhado")


## O lugar de acordar depois da morte era guardado no alto, no meio da viagem.
func test_the_town_remembers_the_landing_and_not_the_sky() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var map: WorldMapScreen = _player.get_node("WorldMapScreen")

	map.travel_chosen.emit(HILLS)
	await wait_physics_frames(FALL_FRAMES)
	map.travel_chosen.emit(Vector2.ZERO)
	await wait_physics_frames(FALL_FRAMES)

	assert_true(combat.is_in_town)
	assert_almost_eq(combat._spawn.origin.y, _player.global_position.y, 1.5)
	assert_lt(Vector2(combat._spawn.origin.x, combat._spawn.origin.z).length(), NEAR)
