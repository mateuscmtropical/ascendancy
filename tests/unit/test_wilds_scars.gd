extends GutTest
## Chão de cratera no mundo gerado (features/wilds/wilds_scars.gd, wilds_scar.gd,
## wilds_scar_flora.gd): onde abre, emenda com o chão dos pedaços, furos no material, colisão
## afundada, pedaço recarregado, junção de explosões vizinhas, teto de chões vivos, grama alta
## lendo o estrago e nada perto do chão de uma cena fixa (cidade do hub).

const WORLD_SEED: int = 4242
const FIREBALL: float = 3.0
## A maior que cabe nos pedaços que load_around põe na hora, e ainda na grade fina.
const BIG_FIREBALL: float = 34.0
## A leitura para a um milésimo de amostra da beira (GroundRelief.height_over): na parede de um
## degrau do campo (WildsLedges) isso dá uns 2 mm.
const EDGE_TOLERANCE: float = 0.005
const SLOT: float = 30.0
const EDGE_SHARES: PackedFloat32Array = [0.0, 0.13, 0.5, 0.77, 1.0]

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


func test_area_covers_the_fire_reach_on_the_chunk_grid() -> void:
	var center: Vector3 = Vector3(13.3, 0.0, -7.9)
	var area: Rect2 = WildsScarArea.covering(center, FIREBALL)
	var reach: float = FIREBALL * ExplosionSpell.FIRE_SHARE + WildsScarArea.FIRE_MARGIN

	assert_eq(area.size.x, area.size.y, "quadrado")
	assert_eq(fmod(area.position.x, WildsChunk.CELL), 0.0, "canto na grade dos pedaços")
	assert_eq(fmod(area.position.y, WildsChunk.CELL), 0.0)
	assert_true(area.has_point(Vector2(center.x - reach, center.z - reach)))
	assert_true(area.has_point(Vector2(center.x + reach - 0.01, center.z + reach - 0.01)))
	assert_lt(area.size.x, reach * 2.0 + WildsChunk.CELL * 2.0, "sem sobra além de uma célula")


func test_a_blast_opens_a_scar_whose_edge_matches_the_chunk_ground() -> void:
	var scar: WildsScar = _blast_at(_spawn)

	assert_eq(_scars.scars().size(), 1)

	for index in EDGE_SHARES.size() * 4:
		var spot: Vector2 = _edge_spot(scar.rect, index)
		var expected: float = _streamer.height_at(spot.x, spot.y)

		assert_almost_eq(
			scar.ground.height_at(Vector3(spot.x, 0.0, spot.y)), expected, EDGE_TOLERANCE
		)

	assert_eq(
		WildsTownEdge.fit_crater(_scars, _spawn + Vector3.UP * 12.0, FIREBALL),
		0.0,
		"estouro lá no alto não cava"
	)
	assert_lt(
		scar.ground.height_at(_spawn),
		_streamer.height_at(_spawn.x, _spawn.z) - 0.1,
		"a cratera afunda o chão no meio"
	)


func test_cutouts_follow_the_live_scars() -> void:
	var material: ShaderMaterial = WildsGroundCutouts.GROUND_MATERIAL
	var scar: WildsScar = _blast_at(_spawn)
	var cutout: Vector4 = _scars.cutouts()[0]

	assert_eq(material.get_shader_parameter(&"cutout_count"), 1)
	assert_gt(cutout.x, scar.rect.position.x, "o furo fica um tico para dentro do chão")
	assert_lt(cutout.z, scar.rect.end.x)

	scar.ground.restore()

	await wait_process_frames(2)

	assert_eq(_scars.scars().size(), 0, "chão sarado sai")
	assert_eq(material.get_shader_parameter(&"cutout_count"), 0)


func test_chunk_collision_sinks_under_a_scar_and_comes_back() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var chunk: WildsChunk = _view_at(coords).chunk
	var sample: int = _collision_sample(chunk, _spawn)
	var before: float = chunk.collision_heights[sample]
	var scar: WildsScar = _blast_at(_spawn)

	assert_almost_eq(
		chunk.collision_heights[sample], before - WildsScarCollision.COLLISION_DROP, 0.001
	)

	scar.ground.restore()

	await wait_process_frames(2)

	assert_almost_eq(chunk.collision_heights[sample], before, 0.001)


func test_a_reloaded_chunk_gets_the_sunk_collision_and_burnt_plants_again() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar = _blast_at(_spawn)
	var fresh: WildsChunkView = WildsChunkView.build(
		WildsChunkBuilder.build(_streamer.terrain, coords)
	)
	var sample: int = _collision_sample(fresh.chunk, _spawn)
	var original: float = fresh.chunk.collision_heights[sample]
	var flora: WildsScarFlora
	var burnable: int

	_streamer.chunk_unloaded.emit(coords)
	_streamer.add_child(fresh)
	_streamer.chunk_loaded.emit(fresh.chunk, fresh)
	assert_true(
		fresh.is_cutout_enabled(),
		"o primeiro quadro já recorta o chão intacto, antes da fila de colisão e plantas"
	)
	_scars.flush_jobs()
	flora = scar.flora_of(coords)
	burnable = _burnt_plant(flora, scar.ground)

	assert_almost_eq(
		fresh.chunk.collision_heights[sample], original - WildsScarCollision.COLLISION_DROP, 0.001
	)
	assert_gt(flora.plant_count(), 0, "as plantas do pedaço novo ficam com o chão")
	assert_gt(burnable, -1, "há relva queimada embaixo")
	assert_true(flora.is_hidden(burnable), "a relva queimada some no pedaço recarregado")


## Regravar dezenas de milhares de plantas paradas custava 3 a 5 ms por quadro depois do estouro.
func test_settling_again_touches_no_plant_the_ground_did_not_move() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var content: WildsChunkContent = _view_at(coords).content()
	var scar: WildsScar = _blast_at(_spawn)
	var flora: WildsScarFlora = scar.flora_of(coords)

	await wait_process_frames(2)

	assert_true(content._dirty_groups.is_empty())
	flora.conform(scar.ground)
	assert_true(content._dirty_groups.is_empty(), "tudo já estava no lugar")

	scar.ground.dig_crater(_spawn, FIREBALL, 1.0)
	flora.conform(scar.ground)
	assert_false(content._dirty_groups.is_empty(), "o chão desceu de novo")


## Devolver o chão punha de volta, uma a uma, todas as plantas de todos os grupos (7 ms no quadro em
## que uma explosão junta a cratera antiga) e mandava todos para a placa de novo: o grupo desenhado
## igual ao de verdade fica como está, e o resto volta exato.
func test_restoring_skips_the_groups_already_drawn_as_they_are() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var content: WildsChunkContent = _view_at(coords).content()
	var scar: WildsScar = _blast_at(_spawn)
	var flora: WildsScarFlora = scar.flora_of(coords)
	var groups: Dictionary[MultiMeshInstance3D, bool] = {}

	for entry in flora.plant_count():
		groups[flora._group_of(entry)] = true

	content._upload_dirty_groups()
	flora.restore()

	assert_gt(groups.size(), content._dirty_groups.size(), "os grupos que não mudaram ficam")
	assert_gt(content._dirty_groups.size(), 0, "os que a cratera mexeu voltam")
	assert_eq(_misplaced_after_restore(flora), 0, "e toda planta volta a ser como é de verdade")


func test_live_scars_are_capped_and_the_quietest_leaves() -> void:
	var first: WildsScar

	for slot in WildsScars.MAX_SCARS + 1:
		var offset: Vector3 = Vector3((slot % 3 - 1) * SLOT, 0.0, (slot / 3 - 1) * SLOT)
		var scar: WildsScar = _blast_at(_spawn + offset)

		if slot == 0:
			first = scar

	assert_eq(_scars.scars().size(), WildsScars.MAX_SCARS)
	assert_false(_scars.scars().has(first), "o mais antigo cedeu o lugar")


func test_a_fixed_blast_ground_keeps_its_own_area() -> void:
	var fixed: BlastGround = BlastGround.new()

	fixed.size = 16.0
	fixed.has_grass = false
	fixed.position = _spawn
	add_child_autoqfree(fixed)
	fixed.add_to_group(&"blast_ground")
	_scars.dig_crater(_spawn, 2.0, 0.5)

	assert_eq(_scars.scars().size(), 0)


func test_the_scar_fire_is_ready_for_the_spell_and_spares_water() -> void:
	var scar: WildsScar = _blast_at(_spawn)

	assert_true(_scars.is_in_group(&"fire_grid"), "a magia acende o fogo pelo WildsScars")
	assert_false(scar.fire.is_in_group(&"fire_grid"), "e não direto, antes da cratera")
	assert_false(scar.fire.has_fuel_at.call(_spawn + Vector3(1.0e6, 0.0, 0.0)))


func test_the_fire_waits_for_the_crater_and_reports_when_it_dies() -> void:
	var fireball: float = BIG_FIREBALL
	var scar: WildsScar
	var watcher: Dictionary = {"died": false}

	_scars.prepare_blast(_spawn, fireball)
	scar = _scars._scar_at(_spawn)
	_scars.dig_crater(_spawn, fireball * ExplosionSpell.CRATER_SHARE, 1.0)
	_scars.scorch(_spawn, fireball * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.ignite(_spawn, fireball * ExplosionSpell.FIRE_SHARE)
	_scars.fire_died.connect(func() -> void: watcher["died"] = true)

	assert_null(scar.get_parent(), "nada pesado no quadro da explosão")
	assert_gt(_scars.burning_cell_count(), 0, "o fogo pedido conta como aceso para o som")

	_scars.flush_jobs()

	assert_false(scar.fire.is_burning_at(_spawn), "o meio da cratera já queimado não pega")
	assert_gt(scar.fire.burning_cell_count(), 0, "a grama em volta pega")

	scar.fire.restore()

	assert_true(watcher["died"], "avisa quando o último fogo apaga")


func test_the_open_and_the_blast_run_in_short_steps() -> void:
	var fireball: float = BIG_FIREBALL

	_scars.prepare_blast(_spawn, fireball)
	_scars.dig_crater(_spawn, fireball * ExplosionSpell.CRATER_SHARE, 1.0)
	_scars.scorch(_spawn, fireball * ExplosionSpell.SCORCH_SHARE, 1.0)

	# Folga para máquina lenta e teste sem otimização: o quadro de verdade é medido no print.
	assert_lt(_flush_slowest_usec(), 30000, "nenhuma tarefa da fila passa de alguns ms")


## O raio do mundo (WORLD_LAYER, o mesmo do corte e de onde se pisa) bate no fundo da cratera.
func test_world_ray_lands_on_the_crater_floor() -> void:
	var scar: WildsScar = _blast_at(_spawn)
	var floor_height: float = scar.ground.height_at(_spawn)
	var query: PhysicsRayQueryParameters3D
	var hit: Dictionary

	await wait_physics_frames(2)

	query = PhysicsRayQueryParameters3D.create(
		_spawn + Vector3.UP * 30.0, _spawn + Vector3.DOWN * 30.0, Destruction.WORLD_LAYER
	)
	hit = _scars.get_world_3d().direct_space_state.intersect_ray(query)

	assert_false(hit.is_empty(), "o raio acha chão")
	assert_almost_eq(hit.get("position", Vector3.ZERO).y, floor_height, 0.6)


func test_a_chunk_turning_solid_later_builds_the_sunk_collision() -> void:
	var view: WildsChunkView = _view_at(WildsChunk.coords_of(_spawn.x, _spawn.z))
	var sample: int = _collision_sample(view.chunk, _spawn)
	var sunk: float
	var shape: HeightMapShape3D

	view.set_solid(false)

	await wait_process_frames(1)

	_blast_at(_spawn)
	sunk = view.chunk.collision_heights[sample]
	view.set_solid(true)
	shape = view.get_node("Body").get_child(0).shape

	assert_almost_eq(shape.map_data[sample], sunk, 0.001, "o corpo novo já nasce afundado")


func test_wilds_grass_over_a_scar_reads_its_damage_and_goes_back_after() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var coords: Vector2i = WildsGrass.tile_of(_spawn.x, _spawn.z)
	var scar: WildsScar
	var material: ShaderMaterial

	grass.streamer = _streamer
	add_child_autoqfree(grass)
	_scars.grass = grass
	grass._start_tile(coords, true)
	grass._plant_grown_tile()
	scar = _blast_at(_spawn)
	material = grass.material_of(coords)

	assert_true(material.get_shader_parameter(&"ground_by_position"), "lê o chão de cratera")
	assert_eq(
		material.get_shader_parameter(&"mask_texture"),
		scar.ground.surface_material.get_shader_parameter(&"mask_texture")
	)
	grass._start_tile(coords, false)
	grass._plant_grown_tile()
	assert_eq(grass.material_of(coords), material, "ladrilho remontado também lê")

	scar.ground.restore()

	await wait_process_frames(2)

	assert_eq(grass.material_of(coords), grass._material, "a grama volta ao normal")


func test_no_scar_next_to_the_ground_of_a_fixed_scene() -> void:
	var city: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var farm: Rect2 = WildsClearing.HUB_FARM_FOOTPRINT
	var by_the_wall: Vector3 = Vector3(city.position.x - 1.0, 0.0, city.get_center().y)
	var in_the_fields: Vector3 = Vector3(farm.get_center().x, 0.0, farm.get_center().y)

	assert_eq(_hub_blast_at(by_the_wall).scars().size(), 0, "o chão da cidade fica com a cidade")
	assert_eq(_hub_blast_at(in_the_fields).scars().size(), 0, "nem nas lavouras")


func test_a_blast_near_town_opens_a_scar_that_stays_out_of_the_footprint() -> void:
	var city: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var near_wall: Vector3 = Vector3(city.position.x - 6.0, 0.0, city.get_center().y)
	var scars: WildsScars = _hub_blast_at(near_wall)
	var scar: WildsScar = scars._scar_at(near_wall)
	var inside: Vector3 = Vector3(city.position.x + 1.0, 0.0, near_wall.z)
	var chunk: WildsChunk = scars.streamer.chunk_at(inside.x, inside.z)
	var sample: int = _collision_sample(chunk, inside)
	var original: float = (
		WildsChunkBuilder.build(scars.streamer.terrain, chunk.coords).collision_heights[sample]
	)

	assert_eq(scars.scars().size(), 1, "abre chão mesmo encostando na pegada")
	assert_true(scar.rect.has_point(Vector2(inside.x, inside.z)), "o chão entra na pegada")
	assert_almost_eq(chunk.collision_heights[sample], original, 0.001, "lá a colisão não afunda")
	assert_almost_eq(
		scar.ground.height_at(inside) - scars.streamer.height_at(inside.x, inside.z),
		0.0,
		0.01,
		"a cratera encolhe e não chega na pegada"
	)
	assert_false(scar.fire.has_fuel_at.call(inside), "nem o fogo")


func test_a_blast_in_the_ruins_field_digs_the_ground_of_the_world() -> void:
	var field: Vector2 = WildsClearing.HUB_RUINS_FIELD.get_center() + Vector2(11.0, 0.0)
	var target: Vector3 = Vector3(field.x, 0.0, field.y)
	var scars: WildsScars = _hub_blast_at(target)

	assert_eq(scars.scars().size(), 1)
	assert_lt(
		scars._scar_at(target).ground.height_at(target),
		scars.streamer.height_at(target.x, target.z) - 0.2,
		"a cratera aparece"
	)


func test_a_blast_in_the_hub_ring_opens_a_scar_matching_the_ground() -> void:
	var city: Rect2 = WildsClearing.HUB_CITY_FOOTPRINT
	var out_west: Vector3 = Vector3(city.position.x - 80.0, 0.0, city.get_center().y)
	var scars: WildsScars = _hub_blast_at(out_west)
	var scar: WildsScar = scars._scar_at(out_west)
	var corner: Vector2 = scar.rect.position

	assert_eq(scars.scars().size(), 1)
	assert_almost_eq(
		scar.ground.height_at(Vector3(corner.x, 0.0, corner.y)),
		scars.streamer.height_at(corner.x, corner.y),
		EDGE_TOLERANCE
	)


## Mundo do hub (com a clareira da vila) carregado em volta de center e uma explosão fraca ali.
func _hub_blast_at(center: Vector3) -> WildsScars:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var scars: WildsScars = WildsScars.new()

	streamer.open_world(WORLD_SEED, 0, WildsClearing.hub_default())
	scars.streamer = streamer
	add_child_autoqfree(scars)
	streamer.load_around(center)
	scars.dig_crater(center, FIREBALL * ExplosionSpell.CRATER_SHARE, 0.5)
	scars.flush_jobs()

	return scars


## Faz a fila inteira, uma tarefa por vez; devolve a mais demorada.
func _flush_slowest_usec() -> int:
	var slowest: int = 0

	while not _scars._jobs.is_empty():
		var started: int = Time.get_ticks_usec()

		_scars._jobs.run(0)
		slowest = maxi(slowest, Time.get_ticks_usec() - started)

	return slowest


func _blast_at(center: Vector3) -> WildsScar:
	var radius: float = FIREBALL * ExplosionSpell.CRATER_SHARE

	_scars.dig_crater(center, radius, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE)
	_scars.scorch(center, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()

	return _scars._scar_at(center)


## Quantas plantas não estão desenhadas como são de verdade (base do pedaço).
func _misplaced_after_restore(flora: WildsScarFlora) -> int:
	var misplaced: int = 0

	for entry in flora.plant_count():
		if not flora._placed_of(entry).is_equal_approx(flora._base_of(entry)):
			misplaced += 1

	return misplaced


## Ponto na borda do quadrado: index / 4 escolhe o quanto anda nela, index % 4 qual lado.
func _edge_spot(area: Rect2, index: int) -> Vector2:
	var along: float = EDGE_SHARES[index / 4] * area.size.x
	var sides: Array[Vector2] = [
		Vector2(along, 0.0),
		Vector2(along, area.size.x),
		Vector2(0.0, along),
		Vector2(area.size.x, along),
	]

	return area.position + sides[index % 4]


func _view_at(coords: Vector2i) -> WildsChunkView:
	return _streamer.get_node("Chunk_%d_%d" % [coords.x, coords.y])


func _collision_sample(chunk: WildsChunk, world: Vector3) -> int:
	var local: Vector2i = Vector2i((Vector2(world.x, world.z) - chunk.area().position).round())

	return local.y * WildsChunk.COLLISION_SAMPLES + local.x


## Uma planta que queima e cujo chão queimou (-1 se nenhuma).
func _burnt_plant(flora: WildsScarFlora, ground: BlastGround) -> int:
	for entry in flora.plant_count():
		var is_burnt: bool = ground.burn_at(flora.spot_of(entry)) > WildsScarFlora.HIDDEN_BURN

		if is_burnt and flora.burns(entry):
			return entry

	return -1
