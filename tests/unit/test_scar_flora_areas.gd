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


## Ao fechar a cratera cada grupo volta inteiro de uma vez (planta por planta eram 97 ms), igual
## ao que o pedaço guarda como de verdade.
func test_closing_the_ground_brings_every_plant_back() -> void:
	var content: WildsChunkContent = _view_at(WildsChunk.coords_of(_spawn.x, _spawn.z)).content()
	var scar: WildsScar = _blast_at(_spawn)
	var moved: int = _moved_groups(content).size()

	scar.restore_flora()
	assert_gt(moved, 0, "a cratera levou plantas")
	assert_eq(_moved_groups(content), [], "todas de volta")


## O mundo fechou com a conta das plantas ainda na thread: os nós do pedaço já não existem, e a
## conta termina sem encostar neles.
func test_counting_the_plants_needs_no_node_of_the_chunk() -> void:
	var content: WildsChunkContent = _view_at(WildsChunk.coords_of(_spawn.x, _spawn.z)).content()
	var area: Rect2 = Rect2(_spawn.x - 20.0, _spawn.z - 20.0, 40.0, 40.0)
	var flora: WildsScarFlora = WildsScarFlora.new(content, area, false)

	for source in flora._sources:
		(source[0] as Node).free()

	flora._track(null)
	assert_gt(flora.plant_count(), 0, "as plantas são contadas mesmo assim")


func test_damage_areas_join_until_the_plants_are_settled() -> void:
	var scar: WildsScar = _blast_at(_spawn)

	scar.take_dirty_flora()
	assert_true(
		scar.mark_flora_dirty(Rect2(0.0, 0.0, 1.0, 1.0)), "primeira leva põe o acerto na fila"
	)
	assert_false(scar.mark_flora_dirty(Rect2(10.0, 0.0, 1.0, 1.0)), "a segunda entra no mesmo")
	assert_eq(scar.dirty_flora_area(), Rect2(0.0, 0.0, 11.0, 1.0))


## O sulco da bola de fogo baixa o chão: as plantas dele descem junto (antes ficavam no ar, a
## não ser que um talho ou cratera depois acertasse o chão inteiro).
func test_the_fireball_groove_brings_its_plants_down_with_it() -> void:
	var from: Vector3 = _spawn + Vector3(-6.0, 0.0, 0.0)
	var to: Vector3 = _spawn + Vector3(6.0, 0.0, 0.0)
	var scar: WildsScar
	var floras: Array[WildsScarFlora] = []

	_scars._marks.open_groove(from, to, 2.0)
	_scars.flush_jobs()
	await wait_process_frames(2)
	_scars._marks.dig_groove(from, to, 2.0, 0.6)
	_scars._marks.settle_groove()

	for _round in 4:
		_scars.flush_jobs()
		await wait_process_frames(2)

	scar = _scars._scar_at(_spawn)
	floras.assign(scar._flora_by_chunk.values())
	assert_gt(floras.size(), 0, "o chão do sulco leva plantas")

	for flora in floras:
		flora.conform(scar.ground)

	assert_true(
		floras.all(
			func(flora: WildsScarFlora) -> bool: return flora._content._dirty_groups.is_empty()
		),
		"nenhuma planta ficou no ar"
	)


func _blast_at(center: Vector3) -> WildsScar:
	var radius: float = FIREBALL * ExplosionSpell.CRATER_SHARE

	_scars.dig_crater(center, radius, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE)
	_scars.scorch(center, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()

	return _scars._scar_at(center)


## Os grupos desenhados diferente de como o pedaço os guarda.
func _moved_groups(content: WildsChunkContent) -> Array:
	return content.flora_groups().keys().filter(
		func(group: MultiMeshInstance3D) -> bool:
			return content._live_by_group[group] != content.chunk().flora[content.key_of(group)]
	)


func _view_at(coords: Vector2i) -> WildsChunkView:
	return _streamer.get_node("Chunk_%d_%d" % [coords.x, coords.y])
