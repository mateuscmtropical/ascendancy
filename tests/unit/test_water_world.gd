extends GutTest
## A água em jogo: entulho que boia ou afunda, jogador no raso, cratera que enche de volta e o
## choque da explosão (WaterWorld e os módulos dele, sobre os rios de uma semente).

const SEED: int = 20261128
const PIECE_SIZE: Vector3 = Vector3(0.6, 0.4, 0.6)

var _terrain: WildsTerrain
var _water: WaterWorld
var _spot: Vector3
var _level: float
var _material: StandardMaterial3D = StandardMaterial3D.new()


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)
	var river: PackedVector3Array = _first_river()
	@warning_ignore("integer_division")
	var node: Vector3 = river[river.size() / 2]

	_spot = Vector3(node.x, 0.0, node.z)
	_level = _terrain.rivers.water_level(Vector2(node.x, node.z))


func before_each() -> void:
	_water = WaterWorld.new()
	_water.rivers = _terrain.rivers
	add_child_autofree(_water)


func after_each() -> void:
	WildsCraterWater.clear()


func test_level_at_matches_the_river() -> void:
	assert_eq(_water.level_at(_spot), _level)
	assert_ne(_level, WildsRivers.NO_WATER, "o ponto de teste está na água")


func test_splash_registers_a_ring_hit() -> void:
	_water.splash_at(Vector3(_spot.x, _level, _spot.z), 1.5)

	assert_eq(_water.hits.count(), 1)
	assert_eq(_water.hits.hit_at(0).w, 1.5)


func test_wood_floats_stone_sinks_in_the_river() -> void:
	var wood: BreakablePiece = _drop_piece(Destruction.Substance.WOOD, -0.5, -1.4)
	var stone: BreakablePiece = _drop_piece(Destruction.Substance.STONE, -0.5, 1.4)
	var floaters: WaterFloaters = _floaters()

	await wait_physics_frames(150)

	assert_gt(floaters.wet_count(), 0, "o que está na água é empurrado")
	var wood_level: float = _water.level_at(wood.global_position)
	var stone_level: float = _water.level_at(stone.global_position)

	assert_between(
		wood.global_position.y, wood_level - 0.4, wood_level + 0.1, "madeira na superfície"
	)
	assert_lt(stone.global_position.y, stone_level - 1.0, "pedra afunda")
	assert_lt(stone.linear_velocity.length(), 4.0, "e devagar: a água a segura")


func test_floating_wood_is_carried_downstream() -> void:
	var wood: BreakablePiece = _drop_piece(Destruction.Substance.WOOD, -0.2)
	var flow: Vector2 = _terrain.rivers.flow_at(Vector2(_spot.x, _spot.z))
	var start: Vector2 = Vector2(wood.global_position.x, wood.global_position.z)

	_floaters()
	await wait_physics_frames(120)

	var moved: Vector2 = Vector2(wood.global_position.x, wood.global_position.z) - start

	assert_gt(flow.length(), 0.0)
	assert_gt(moved.dot(flow.normalized()), 0.3, "desce o rio com a correnteza")


func test_falling_piece_splashes_once() -> void:
	var piece: BreakablePiece = _drop_piece(Destruction.Substance.WOOD, 2.5)

	_floaters()
	await wait_physics_frames(90)

	assert_true(is_instance_valid(piece))
	assert_eq(_water.hits.count(), 1, "uma batida por queda, mesmo balançando na água")


func test_far_pieces_are_left_alone() -> void:
	var floaters: WaterFloaters = _floaters()
	var piece: BreakablePiece = _drop_piece(Destruction.Substance.WOOD, -0.5)

	piece.global_position += Vector3(WaterFloaters.NEAR_RADIUS * 3.0, 0.0, 0.0)
	floaters.scan()

	assert_eq(floaters.wet_count(), 0, "longe do jogador não se calcula nada")


func test_wading_slows_with_depth_and_splashes_once_on_entry() -> void:
	var feet_above: Vector3 = Vector3(_spot.x, _level + 1.0, _spot.z)
	var feet_in: Vector3 = Vector3(_spot.x, _level - 0.6, _spot.z)
	var scale_in: float

	assert_eq(WaterWading.speed_scale_for(0.0), 1.0)
	assert_gt(WaterWading.speed_scale_for(0.5), WaterWading.speed_scale_for(0.8))
	assert_eq(WaterWading.speed_scale_for(5.0), WaterWading.MIN_SPEED_SCALE)

	assert_eq(_water.wading.step(7, feet_above, Vector3.ZERO), 1.0, "fora da água, passo normal")
	assert_eq(_water.hits.count(), 0)

	scale_in = _water.wading.step(7, feet_in, Vector3(0.0, -3.0, 0.0))

	assert_lt(scale_in, 1.0, "a água segura o passo")
	assert_eq(_water.hits.count(), 1, "entrar dá uma batida")
	_water.wading.step(7, feet_in, Vector3.ZERO)
	assert_eq(_water.hits.count(), 1, "parado dentro da água não bate de novo")


func test_walking_in_the_water_leaves_rings_at_a_steady_pace() -> void:
	var feet_in: Vector3 = Vector3(_spot.x, _level - 0.3, _spot.z)

	_water.wading.step(7, feet_in, Vector3.ZERO)
	_water.wading.step(7, feet_in, Vector3(3.0, 0.0, 0.0))
	_water.wading.step(7, feet_in, Vector3(3.0, 0.0, 0.0))

	assert_eq(_water.hits.count(), 1, "um anel por passo, não um por quadro")


func test_crater_on_the_river_gets_a_rising_disc_and_loses_it_when_healed() -> void:
	var refill: WaterCraterRefill = _water.refill
	var on_water: Vector3 = Vector3(_spot.x, _spot.z, 6.0)
	var dry: Vector3 = Vector3(1.0e6, 1.0e6, 6.0)

	refill.set_process(false)
	refill.refill_seconds = 0.6
	refill.ground = func(point: Vector3) -> float: return point.y - 3.0
	refill.sync_with(PackedVector3Array([on_water, dry]))

	assert_eq(refill.disc_count(), 1, "só a cratera que encosta na água enche")

	var disc: MeshInstance3D = refill.disc_of(on_water)

	assert_lt(disc.position.y, _level - 1.0, "começa no fundo da cratera")
	assert_eq(disc.scale.x, 6.0, "do tamanho da cratera")
	await wait_seconds(0.9)
	assert_almost_eq(disc.position.y, refill.level_for(on_water), 0.05, "sobe até o nível da água")
	assert_gte(refill.level_for(on_water), _level, "e nunca abaixo do rio no centro")

	refill.sync_with(PackedVector3Array())
	await wait_physics_frames(2)

	assert_eq(refill.disc_count(), 0, "o chão sarou: o disco some")


func test_refill_follows_the_crater_list_by_itself() -> void:
	var refill: WaterCraterRefill = _water.refill

	refill.ground = func(point: Vector3) -> float: return point.y - 3.0
	WildsCraterWater.add(Vector3(_spot.x, 0.0, _spot.z), 6.0)
	await wait_seconds(WaterCraterRefill.POLL_SECONDS + 0.3)

	assert_eq(refill.disc_count(), 1, "a cratera nova ganha disco sem ninguém avisar")

	WildsCraterWater.clear()
	await wait_seconds(WaterCraterRefill.POLL_SECONDS + 0.3)

	assert_eq(refill.disc_count(), 0)


func test_explosion_near_water_shakes_it_and_far_one_does_not() -> void:
	var near: Impact = Impact.new(Vector3(_spot.x, _level, _spot.z), Vector3.DOWN, 20.0, 3000.0)
	var far: Impact = Impact.new(Vector3(1.0e6, 0.0, 1.0e6), Vector3.DOWN, 20.0, 3000.0)

	_water.shock_at(far)
	assert_eq(_water.hits.count(), 0, "sem água por perto nada acontece")

	_water.shock_at(near)

	assert_eq(_water.hits.count(), 1)
	assert_gt(_water.hits.hit_at(0).w, 3.0, "choque cheio é forte")


func _floaters() -> WaterFloaters:
	var floaters: WaterFloaters = WaterFloaters.new()
	var focus: Node3D = Node3D.new()

	add_child_autofree(focus)
	focus.global_position = _spot
	floaters.water = _water
	floaters.focus = focus
	add_child_autofree(floaters)

	return floaters


## Pedaço solto na água, offset metros acima (ou abaixo, negativo) do nível.
func _drop_piece(
	substance: Destruction.Substance, offset: float, sideways: float = 0.0
) -> BreakablePiece:
	var piece: BreakablePiece = BreakablePiece.make_box(PIECE_SIZE, substance, _material)

	add_child_autofree(piece)
	piece.global_position = Vector3(_spot.x + sideways, _level + offset, _spot.z)
	piece.break_free()

	return piece


func _first_river() -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()

	for offset in 9:
		@warning_ignore("integer_division")
		var region: Vector2i = Vector2i(offset % 3 - 1, offset / 3 - 1)
		var rivers: Array = _terrain.rivers.rivers_of_region(region)

		if found.is_empty() and not rivers.is_empty():
			found = rivers[0]

	return found
