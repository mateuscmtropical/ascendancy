extends GutTest
## Montaria no chão de verdade do mundo gerado (WildsStreamer). Regressão do dono: montou na mula,
## andou, apeou e caiu pelo mapa. Chamada numa encosta, a mula pousava na altura de quem chamou,
## enterrada no morro, e montar teleportava o corpo para dentro dele: o jogador caía por baixo do
## chão (montado não há resgate de queda, e apeando a queda seguia).

## O mundo da praça (semente padrão e a clareira da vila) e a encosta a sudoeste dela, onde a
## reprodução achou a queda.
const WORLD_SEED: int = Wilds.DEFAULT_SEED
const HILLSIDE: Vector3 = Vector3(-290.0, 0.0, -430.0)
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const MULA_SCENE: PackedScene = preload("res://features/mobs/mula_sem_cabeca.tscn")
## O lado do pouso fica pelo menos isto acima de quem chamou.
const MIN_RISE: float = 1.0
## A mula enterrada no teste de montar: bem mais fundo que a cápsula do jogador é alta.
const BURIED_DEPTH: float = 2.5
const STAND_SLACK: float = 0.6

var _streamer: WildsStreamer
var _spawn: Vector3
var _player: PlayerController
var _mula: MulaSemCabeca
var _mount: MulaMount


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED, 0, WildsClearing.hub_default())
	_spawn = Vector3(HILLSIDE.x, _streamer.terrain.height_at(HILLSIDE.x, HILLSIDE.z), HILLSIDE.z)
	_streamer.load_around(_spawn)
	_mula = add_child_autoqfree(MULA_SCENE.instantiate())
	_mount = _mula.get_node("MountReach") as MulaMount
	_player = add_child_autoqfree(PLAYER_SCENE.instantiate())
	_player.global_position = _spawn
	_mula.global_position = _spawn + Vector3(40.0, 0.0, 0.0)
	await wait_physics_frames(5)


func test_summoned_onto_a_hillside_the_mula_lands_on_the_ground() -> void:
	var caller: Node3D = add_child_autoqfree(Node3D.new())
	var spot: Vector3 = _hillside_spot(_player.global_basis * MulaMount.SUMMON_LANDING_OFFSET)
	var landing_ground: float

	assert_false(is_nan(spot.y), "a steep hillside (the world generator changed?)")
	caller.global_position = spot
	_mount.summon_to(caller)
	await wait_until(func() -> bool: return not _mount.is_flying_to_caller(), 10.0)
	landing_ground = _streamer.height_at(_mula.global_position.x, _mula.global_position.z)

	assert_gt(landing_ground - spot.y, MIN_RISE, "the landing side is up the hill")
	assert_almost_eq(_mula.global_position.y, landing_ground, 0.1, "on the hill, not inside it")


func test_mounting_a_mula_sunk_in_the_ground_keeps_the_rider_on_top() -> void:
	var beside: Vector3 = _spawn + Vector3(1.5, 0.0, 0.0)

	await wait_seconds(0.5)
	_mula.global_position = Vector3(
		beside.x, _streamer.height_at(beside.x, beside.z) - BURIED_DEPTH, beside.z
	)
	_mount.toggle_ride(_player)
	await wait_seconds(1.0)

	assert_true(_player.is_on_floor(), "riding on the ground")
	assert_almost_eq(
		_player.global_position.y,
		_streamer.height_at(_player.global_position.x, _player.global_position.z),
		STAND_SLACK,
		"not under the map"
	)

	_mount.toggle_ride(_player)
	await wait_seconds(1.0)

	assert_true(_player.is_on_floor(), "got off onto the ground")


## Um ponto do chão perto da encosta em que o lado do pouso (offset) sobe pelo menos MIN_RISE; sem
## nenhum, y é NAN.
func _hillside_spot(offset: Vector3) -> Vector3:
	var side: int = 120

	for index in side * side:
		var x: float = _spawn.x + (index % side - side / 2.0)
		var z: float = _spawn.z + (floori(float(index) / side) - side / 2.0)
		var here: float = _streamer.height_at(x, z)
		var there: float = _streamer.height_at(x + offset.x, z + offset.z)

		if there - here >= MIN_RISE:
			return Vector3(x, here, z)

	return Vector3(0.0, NAN, 0.0)
