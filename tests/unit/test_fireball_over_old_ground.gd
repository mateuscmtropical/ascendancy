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
