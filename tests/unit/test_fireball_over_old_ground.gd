extends GutTest
## A bola de fogo cheia em cima do chão que uma explosão já abriu, e ao lado do muro da cidade.
## Regressões do dono (20/12): o rastro ficava liso, sem labareda e sem sulco.

const WORLD_SEED: int = 4242
const HALF_WIDTH: float = 1.2
const DEPTH: float = 0.4
## Passo do rastro da bola (FireballTrail.STEP é desta ordem).
const STEP: float = 1.0
const PATH: float = 16.0
## Da cratera larga até o caminho da bola: grama que a explosão não queimou.
const BESIDE: float = 100.0

var _streamer: WildsStreamer
var _scars: WildsScars


func test_a_trail_on_wide_ground_burns_in_small_cells_and_digs() -> void:
	var start: Vector3 = _open_world_at(null, Vector3.ZERO)
	var scar: WildsScar
	var before: float
	var middle: Vector3

	_scars.prepare_blast(start, ExplosionEffect.STRONG_RADIUS)
	_scars.flush_jobs()
	scar = _scars.scars()[0]
	assert_eq(scar.fire.cell_size, WildsScar.WIDE_FIRE_CELL, "chão largo")
	start += Vector3.RIGHT * BESIDE
	middle = start + Vector3.BACK * PATH * 0.5
	before = _lowest_near(middle)

	_fly_over(start)

	assert_eq(_scars.scars().size(), 1, "não abre outro chão")
	assert_eq(scar.fires.small.cell_size, WildsScar.FIRE_CELL)
	assert_gt(scar.fires.small.burning_cell_count(), roundi(PATH), "labaredas no rastro todo")
	assert_lt(_lowest_near(middle), before - DEPTH * 0.3, "o sulco aparece na grade larga")


func test_two_fires_on_one_ground_keep_each_other_s_marks() -> void:
	var start: Vector3 = _open_world_at(null, Vector3.ZERO)
	var far: Vector3 = start + Vector3.LEFT * BESIDE
	var scar: WildsScar

	_scars.prepare_blast(start, ExplosionEffect.STRONG_RADIUS)
	_scars.flush_jobs()
	scar = _scars.scars()[0]
	scar.fire._begin_step()
	scar.fires.for_radius(1.0)._begin_step()
	scar.fire._cells.light_cell(Vector2i(scar.fire._cell_position(far)), 1.0)
	scar.fires.small._cells.light_cell(Vector2i(scar.fires.small._cell_position(start)), 1.0)
	scar.fire._show_step()
	scar.fires.small._show_step()

	assert_gt(scar.ground.burn_at(far), 0.0, "o fogo largo não é desfeito pelo miúdo")
	assert_gt(scar.ground.burn_at(start), 0.0)


## Duas explosões cheias seguidas: o fogo da primeira segue em células largas no chão juntado.
func test_wide_fire_stays_wide_when_craters_join() -> void:
	var start: Vector3 = _open_world_at(null, Vector3.ZERO)
	var old: WildsScarFires
	var joined: WildsScarFires

	# No canto do pedaço dele: dali o quadrado dos dois chões cabe nos pedaços carregados em volta.
	start.x = floorf(start.x / WildsChunk.SIZE) * WildsChunk.SIZE
	start.z = floorf(start.z / WildsChunk.SIZE) * WildsChunk.SIZE
	start.y = _streamer.height_at(start.x, start.z)
	_scars.prepare_blast(start, ExplosionEffect.STRONG_RADIUS)
	_scars.flush_jobs()
	old = _scars.scars()[0].fires
	old.for_radius(ExplosionEffect.STRONG_RADIUS).ignite(start, 30.0)
	old.for_radius(1.0).ignite(start + Vector3.LEFT * BESIDE, 2.0)
	_scars.prepare_blast(start + Vector3.RIGHT * 60.0, ExplosionEffect.STRONG_RADIUS)
	_scars.flush_jobs()
	assert_eq(_scars.scars().size(), 1, "juntou")
	joined = _scars.scars()[0].fires

	assert_ne(joined, old)
	assert_eq(joined.all()[0].cell_size, WildsScar.WIDE_FIRE_CELL)
	assert_gt(joined.all()[0].burning_cell_count(), 0, "o largo no largo")
	assert_gt(joined.small.burning_cell_count(), 0, "o miúdo no miúdo")


## Junto num chão maior, o antigo não devolve as plantas antes: elas acabam onde o maior as põe.
func test_plants_of_a_joined_crater_end_where_the_new_ground_puts_them() -> void:
	var start: Vector3 = _open_world_at(null, Vector3.ZERO)
	var off: int = 0
	var plants: int = 0
	var scar: WildsScar

	_scars.prepare_blast(start, 6.0)
	_scars.dig_crater(start, 4.0, 1.5)
	_scars.flush_jobs()
	_scars.prepare_blast(start + Vector3.RIGHT * 20.0, 6.0)
	_scars.flush_jobs()
	assert_eq(_scars.scars().size(), 1, "juntou")
	scar = _scars.scars()[0]

	for coords: Vector2i in scar._flora_by_chunk:
		var flora: WildsScarFlora = scar.flora_of(coords)
		var wrong: Array = range(flora.plant_count()).filter(_is_off_ground.bind(flora, scar))

		off += wrong.size()
		plants += flora.plant_count()

	assert_gt(plants, 0)
	assert_eq(off, 0)
	_scars.restore()
	_scars.flush_jobs()


func test_a_trail_by_the_town_wall_burns_up_to_its_foot() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var city: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var by_the_wall: Vector3 = Vector3(city.position.x - 4.0, 0.0, city.get_center().y)

	_open_world_at(clearing, by_the_wall)
	_fly_over(by_the_wall)

	assert_eq(_scars.scars().size(), 1)
	assert_gt(_scars.burning_cell_count(), roundi(PATH))
	assert_false(_scars.covers(Vector3(city.position.x - 1.0, 0.0, by_the_wall.z)), "nem no muro")


func test_a_throw_at_the_town_still_opens_the_ground_outside() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var city: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var start: Vector3 = Vector3(city.position.x - 8.0, 0.0, city.get_center().y)
	var scar: WildsScar

	_open_world_at(clearing, start)
	_scars._marks.open_groove(start, start + Vector3.RIGHT * 60.0, HALF_WIDTH)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1, "o fim do caminho na cidade não cancela o começo")
	scar = _scars.scars()[0]
	assert_true(scar.rect.has_point(Vector2(start.x, start.z)))


func test_a_throw_from_the_town_opens_the_ground_outside() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var city: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var start: Vector3 = Vector3(city.position.x + 4.0, 0.0, city.get_center().y)

	_open_world_at(clearing, start)
	_scars._marks.open_groove(start, start + Vector3.LEFT * 30.0, HALF_WIDTH)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1)


func test_a_big_blast_by_the_town_opens_over_its_hidden_chunks() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var city: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var near: Vector3 = Vector3(city.position.x - 20.0, 0.0, city.get_center().y)

	_open_world_at(clearing, near)
	_scars.prepare_blast(near, 60.0)
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1)
	assert_almost_eq(
		_scars.height_at(near), _streamer.height_at(near.x, near.z), 0.01, "na altura do mundo"
	)
	assert_true(is_nan(_scars.height_at(Vector3(44.0, 0.0, 11.0))), "a cidade tem o próprio chão")
	assert_lt(
		WildsTownEdge.hidden_chunk(clearing, WildsChunk.coords_of(44.0, 11.0)).heights[0],
		-6.0,
		"o chão de cratera não corta a cripta"
	)


## As alas, os barris e o banco dos portões são da cena fixa: não descem com a cratera.
func test_the_ground_around_the_gates_stays() -> void:
	var clearing: WildsClearing = WildsClearing.hub_default()
	var outside: Vector3 = Vector3(-125.0, 0.0, -57.0)
	var bench: Vector3 = Vector3(-107.2, 0.0, -46.9)

	_open_world_at(clearing, outside)
	_scars.prepare_blast(outside, 30.0)
	_scars.dig_crater(outside, 20.0, 5.0)
	_scars.flush_jobs()

	assert_lt(_scars.height_at(outside), _streamer.height_at(outside.x, outside.z) - 1.0)
	assert_almost_eq(_scars.scars()[0].ground.height_at(bench), clearing.ground_height, 0.05)
	assert_false(_scars.covers(bench), "nem queima")
	assert_lte(
		WildsTownEdge.kept_rects(clearing).size(), WildsTownEdge.SHADER_RECTS, "cabem no shader"
	)


## Restaurar o mundo no meio da troca de chão devolve as plantas do antigo.
func test_restoring_midway_through_a_join_gives_the_plants_back() -> void:
	var start: Vector3 = _open_world_at(null, Vector3.ZERO)
	var floras: Array = []
	var moved: int = 0

	_scars.prepare_blast(start, 6.0)
	_scars.dig_crater(start, 4.0, 1.5)
	_scars.flush_jobs()
	floras = _scars.scars()[0]._flora_by_chunk.values()

	for flora: WildsScarFlora in floras:
		moved += range(flora.plant_count()).filter(_is_moved.bind(flora)).size()

	assert_gt(moved, 0, "a cratera mexeu nas plantas")
	var old: WildsScar = _scars.scars()[0]
	_scars.prepare_blast(start + Vector3.RIGHT * 20.0, 6.0)
	assert_eq(_scars.scars().size(), 2, "o chão novo começa fora da cena")
	if _scars.scars().size() != 2:
		_scars.restore()
		return

	var joined: WildsScar = _scars.scars()[-1]
	var jobs: FrameJobs = _scars._jobs
	var next_before: int = jobs._next
	assert_same(old.get_parent(), _scars)
	assert_false(joined.is_inside_tree())
	assert_false(jobs._held_for.is_empty(), "a fila guarda o preparo da thread")
	assert_gt(jobs._jobs.size() - next_before, 1, "há colocação e trabalho posterior")
	if jobs.is_empty():
		_scars.restore()
		return

	assert_eq(jobs._jobs[next_before].get_method(), &"_place_scar")
	# A fila de produção espera o preparo; um orçamento zero faz só a colocação,
	# sem ceder um quadro que também poderia entregar as plantas e a colisão.
	var deadline: int = Time.get_ticks_msec() + 15000
	while jobs.is_held() and Time.get_ticks_msec() < deadline:
		OS.delay_msec(1)

	assert_false(jobs.is_held(), "o preparo acabou antes da colocação")
	if jobs.is_held():
		_scars.restore()
		return

	jobs.run(0)
	assert_same(joined.get_parent(), _scars, "a colocação correu pela fila real")
	assert_false(old.is_inside_tree(), "o chão antigo já saiu")
	assert_eq(_scars.scars().size(), 1, "os dois chãos já juntaram")
	assert_eq(jobs._next, next_before + 1, "só a colocação correu")
	assert_false(jobs.is_empty(), "ainda faltam plantas e colisão")
	assert_true(jobs._held_for.is_empty(), "o preparo foi esperado e liberado")
	if joined.get_parent() != _scars:
		_scars.restore()
		return

	var inherited_moved: int = 0
	for flora: WildsScarFlora in floras:
		inherited_moved += range(flora.plant_count()).filter(_is_moved.bind(flora)).size()
	assert_gt(inherited_moved, 0, "restaurar ainda precisa devolver as plantas herdadas")

	_scars.restore()
	moved = 0

	for flora: WildsScarFlora in floras:
		moved += range(flora.plant_count()).filter(_is_moved.bind(flora)).size()

	assert_eq(moved, 0)


## Abre o mundo com clearing e devolve onde começar (spot, ou o nascimento do mundo sem clareira).
func _open_world_at(clearing: WildsClearing, spot: Vector3) -> Vector3:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED, 0, clearing)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_streamer.solid_radius = 3

	if clearing == null:
		spot = Wilds.find_spawn(_streamer.terrain)

	_streamer.load_around(spot)

	return spot


## O que o FireballTrail pede às marcas numa bola que voa PATH metros a partir de start.
func _fly_over(start: Vector3) -> void:
	var marks: WildsSpellMarks = _scars._marks

	marks.open_groove(start, start + Vector3.BACK * PATH, HALF_WIDTH)

	for step in roundi(PATH / STEP):
		var from: Vector3 = start + Vector3.BACK * step * STEP

		marks.dig_groove(from, from + Vector3.BACK * STEP, HALF_WIDTH, DEPTH)
		marks.ignite(from + Vector3.BACK * STEP, HALF_WIDTH, null)

	marks.settle_groove()
	_scars.flush_jobs()

	for grid: FireGrid in _scars.scars()[0].fires.all():
		grid.advance(1.0)


func _is_moved(entry: int, flora: WildsScarFlora) -> bool:
	return flora._hidden[entry] != 0 or absf(flora._shifts[entry]) > 0.001


## A planta à vista está fora da altura do chão, ou está escondida sem queimado embaixo?
func _is_off_ground(entry: int, flora: WildsScarFlora, scar: WildsScar) -> bool:
	var spot: Vector3 = flora.spot_of(entry)
	var shift: float = flora.height_of(entry) - flora._base_of(entry).origin.y
	var ground: float = scar.ground.height_at(spot) - _streamer.height_at(spot.x, spot.z)

	if flora.is_hidden(entry):
		return scar.ground.burn_at(spot) <= WildsScarFlora.HIDDEN_BURN

	return absf(shift - ground) > 0.05


## O quanto o chão desceu abaixo do mundo no ponto mais fundo em volta de center.
func _lowest_near(center: Vector3) -> float:
	var lowest: float = INF

	for step in 9:
		var spot: Vector3 = center + Vector3.RIGHT * (step - 4) * 0.5

		lowest = minf(lowest, _scars.height_at(spot) - _streamer.height_at(spot.x, spot.z))

	return lowest
