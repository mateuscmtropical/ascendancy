extends GutTest
## O acerto das plantas de um chão de cratera só onde o chão mexeu (WildsScar.mark_flora_dirty,
## WildsScarFlora.conform_part com area): o talho do corte confere só a pegada dele.

const WORLD_SEED: int = 4242
const FIREBALL: float = 3.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)


func test_settling_a_far_area_touches_no_plant() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var content: WildsChunkContent = _view_at(coords).content()
	var scar: WildsScar = _blast_at(_spawn)
	var flora: WildsScarFlora = scar.flora_of(coords)
	var far: Rect2 = Rect2(_spawn.x + 500.0, _spawn.z + 500.0, 10.0, 10.0)

	await wait_process_frames(2)
	scar.ground.dig_crater(_spawn, FIREBALL, 1.0)
	flora.conform_part(scar.ground, Vector2i(0, 1), far)
	assert_true(content._dirty_groups.is_empty(), "longe do estrago nada é conferido")

	flora.conform_part(
		scar.ground, Vector2i(0, 1), Rect2(_spawn.x - 20.0, _spawn.z - 20.0, 40.0, 40.0)
	)
	assert_false(content._dirty_groups.is_empty(), "em volta da cratera as plantas descem")


func test_damage_areas_join_until_the_plants_are_settled() -> void:
	var scar: WildsScar = _blast_at(_spawn)

	scar.take_dirty_flora()
	assert_true(
		scar.mark_flora_dirty(Rect2(0.0, 0.0, 1.0, 1.0)), "primeira leva põe o acerto na fila"
	)
	assert_false(scar.mark_flora_dirty(Rect2(10.0, 0.0, 1.0, 1.0)), "a segunda entra no mesmo")
	assert_eq(scar.dirty_flora_area(), Rect2(0.0, 0.0, 11.0, 1.0))


func _blast_at(center: Vector3) -> WildsScar:
	var radius: float = FIREBALL * ExplosionSpell.CRATER_SHARE

	_scars.dig_crater(center, radius, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE)
	_scars.scorch(center, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()

	return _scars._scar_at(center)


func _view_at(coords: Vector2i) -> WildsChunkView:
	return _streamer.get_node("Chunk_%d_%d" % [coords.x, coords.y])
