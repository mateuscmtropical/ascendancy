extends GutTest
## O corte que entra numa encosta abre um talho (features/destruction/cut_trench.gd,
## features/wilds/wilds_scar_ground.gd, WildsSpellMarks): dentro da faixa da lâmina o chão acima do
## fio desce até o fundo do talho, fora dela e no chão reto nada muda, e o talho sara e volta com o
## resto.

const SIZE: float = 48.0
## Encosta que sobe para +Z: do pé (z = -24) ao alto (z = +24).
const SLOPE_RISE: float = 20.0
const BLADE_HEIGHT: float = 2.0
const HALF_WIDTH: float = 3.0
const BLADE_LENGTH: float = 30.0
const WORLD_SEED: int = 4242
const PROBE_DISTANCE: float = 24.0


func test_the_blade_floor_is_under_the_strip_and_nowhere_else() -> void:
	var blade: Impact = _level_blade()
	var middle: float = CutTrench.floor_at(blade, Vector2(0.0, 0.0))
	var edge: float = CutTrench.floor_at(blade, Vector2(HALF_WIDTH * 0.99, 0.0))

	assert_almost_eq(middle, BLADE_HEIGHT - CutTrench.CENTER_DEPTH, 0.01, "fundo no meio da faixa")
	assert_gt(edge, middle, "nas beiradas o fundo é mais raso")
	assert_eq(CutTrench.floor_at(blade, Vector2(HALF_WIDTH + 0.5, 0.0)), INF, "fora da faixa")
	assert_eq(CutTrench.floor_at(blade, Vector2(0.0, -24.0)), INF, "atrás de onde sai")
	assert_eq(CutTrench.floor_at(blade, Vector2(0.0, 7.5)), INF, "depois de onde acaba")


func test_a_tilted_blade_cuts_lower_on_its_low_side() -> void:
	var blade: Impact = _level_blade()

	blade.roll = deg_to_rad(30.0)

	assert_lt(
		CutTrench.floor_at(blade, Vector2(1.5, 0.0)),
		CutTrench.floor_at(blade, Vector2(-1.5, 0.0)),
		"indo para +Z a direita é -X, e ela sobe com a inclinação"
	)


func test_the_cut_bites_a_slope_only_inside_the_strip() -> void:
	var ground: WildsScarGround = _ground(_slope())
	var blade: Impact = _level_blade()
	var inside: Vector3 = Vector3(0.0, 0.0, 0.0)
	var beside: Vector3 = Vector3(HALF_WIDTH + 3.0, 0.0, 0.0)
	var foot: Vector3 = Vector3(0.0, 0.0, -21.0)
	var before: Array[float] = [
		ground.height_at(inside), ground.height_at(beside), ground.height_at(foot)
	]

	ground.cut_trench(blade, blade)

	assert_almost_eq(ground.height_at(inside), BLADE_HEIGHT - CutTrench.CENTER_DEPTH, 0.05)
	assert_lt(ground.height_at(inside), before[0] - 5.0, "a encosta afunda dentro da faixa")
	assert_almost_eq(ground.height_at(beside), before[1], 0.001, "ao lado da faixa fica igual")
	assert_almost_eq(ground.height_at(foot), before[2], 0.001, "abaixo do fio fica igual")
	assert_true(ground.is_damaged(), "o talho sara com o resto")


## Parede a pino na grade de um metro virava uma caixa com dentes de serra.
func test_the_trench_walls_lean_instead_of_dropping_like_a_box() -> void:
	var blade: Impact = _level_blade()
	var top: float = BLADE_HEIGHT + 6.0
	var rim: float = CutTrench.dug_height(blade, blade, Vector2(HALF_WIDTH - 0.1, 0.0), top)
	var wall: float = CutTrench.dug_height(blade, blade, Vector2(HALF_WIDTH - 0.9, 0.0), top)
	var middle: float = CutTrench.dug_height(blade, blade, Vector2.ZERO, top)

	assert_gt(rim, top - 1.0, "na beirada o chão mal desce")
	assert_between(wall, middle + 1.0, rim - 1.0, "no meio da parede, meio caminho")
	assert_almost_eq(middle, BLADE_HEIGHT - CutTrench.CENTER_DEPTH, 0.01, "e o fundo continua")


## Uma arvorezinha dentro do talho ficava de pé no fundo, descida com o chão.
func test_a_plant_whose_ground_is_cut_away_goes_with_it() -> void:
	var hit: WildsFloraHit = WildsFloraHit.of_spell(_level_blade(), null)
	var on_slope: Vector3 = Vector3(1.0, BLADE_HEIGHT + 5.0, 0.0)
	var on_flat: Vector3 = Vector3(1.0, BLADE_HEIGHT - 1.5, 0.0)
	var beside: Vector3 = Vector3(HALF_WIDTH + 2.0, BLADE_HEIGHT + 5.0, 0.0)

	assert_true(hit.undermines(on_slope))
	assert_false(hit.slices(on_slope), "a lâmina passou por baixo: arranca, não parte")
	assert_gt(hit.energy_on(Transform3D(Basis.IDENTITY, on_slope), 4.0), 1000.0)
	assert_false(hit.undermines(on_flat), "lâmina no tronco: parte")
	assert_true(hit.slices(on_flat))
	assert_false(hit.undermines(beside), "fora da faixa fica")


func test_a_level_cut_over_flat_ground_leaves_it_alone() -> void:
	var ground: WildsScarGround = _ground(null)
	var blade: Impact = _level_blade()

	ground.cut_trench(blade, blade)

	assert_almost_eq(ground.height_at(Vector3.ZERO), 0.0, 0.001)
	assert_false(ground.is_damaged())


## Um risco puxado para o chão à frente não fazia nada: só a encosta que sobe acima de onde o corte
## sai era talhada. Agora o chão abre uma vala onde o plano da lâmina o atravessa, e só lá (nada de
## rampa cavada até o fim da lâmina).
func test_a_cut_aimed_down_into_flat_ground_opens_a_slit_where_it_crosses() -> void:
	var ground: WildsScarGround = _ground(null)
	var blade: Impact = _downward_blade()
	var crossing: Vector3 = blade.origin + blade.direction * (blade.origin.y / -blade.direction.y)
	var near: Vector3 = blade.origin + blade.direction * 2.0
	var far: Vector3 = blade.origin + blade.direction * BLADE_LENGTH * 0.9

	ground.cut_trench(blade, blade)

	assert_true(ground.is_damaged(), "the ground under the drawn line is cut")
	assert_lt(ground.height_at(crossing), -CutTrench.CENTER_DEPTH * 0.6, "a deep slit on the line")
	assert_almost_eq(ground.height_at(crossing + Vector3.RIGHT * (HALF_WIDTH + 1.0)), 0.0, 0.001)
	assert_almost_eq(ground.height_at(Vector3(near.x, 0.0, near.z)), 0.0, 0.001, "short of it")
	assert_almost_eq(ground.height_at(Vector3(far.x, 0.0, far.z)), 0.0, 0.001, "no pit beyond it")


## Perto de um rio a fita de água corre debaixo da margem, abaixo do chão: o talho que descia
## abaixo dela mostrava um pedaço de água de beiradas retas no fundo do buraco.
func test_a_slit_by_a_river_stops_above_the_water() -> void:
	var ground: WildsScarGround = _ground(null)
	var blade: Impact = _downward_blade()
	var crossing: Vector3 = blade.origin + blade.direction * (blade.origin.y / -blade.direction.y)
	var water: float = -0.6

	ground.water_level = func(_x: float, _z: float) -> float: return water
	ground.cut_trench(blade, blade)

	assert_lt(ground.height_at(crossing), 0.0, "the slit still opens")
	assert_gte(
		ground.height_at(crossing), water + WildsScarGround.WATER_CLEARANCE - 0.001, "not below"
	)


## Riscado para baixo num morro, o corte levava tudo o que ficava acima do plano da lâmina até o fim
## dela: um cânion de paredes a pino, dezenas de metros mais fundo que a vala.
func test_a_cut_aimed_down_into_a_slope_opens_a_slit_and_not_a_canyon() -> void:
	var ground: WildsScarGround = _ground(_slope())
	var blade: Impact = _downward_blade()
	var spots: Array[Vector3] = []
	var before: Array[float] = []
	var deepest: float = 0.0

	blade.origin.y += 6.0

	for index in 30:
		spots.append(blade.origin + blade.direction * index)
		before.append(ground.height_at(spots[index]))

	ground.cut_trench(blade, blade)

	for index in spots.size():
		deepest = maxf(deepest, before[index] - ground.height_at(spots[index]))

	assert_true(ground.is_damaged(), "the slope is cut where the blade crosses it")
	assert_lt(deepest, CutTrench.CENTER_DEPTH + 0.05, "no deeper than the slit")


## Num zigue-zague riscado no morro, o trecho um pouco mais inclinado que os outros abria só a vala
## enquanto os vizinhos talhavam a encosta: o talho saía com um buraco no meio da forma.
func test_a_zigzag_on_a_slope_carves_every_part_alike() -> void:
	var ground: WildsScarGround = _ground(_slope())
	var level: Impact = _level_blade()
	var pitched: Impact = _blade_toward(Vector3(0.0, -0.14, 1.0), BLADE_HEIGHT)
	var segment: Impact = _blade_toward(Vector3(0.0, -0.14, 1.0), BLADE_HEIGHT)
	var spots: Array[Vector3] = []
	var before: Array[float] = []
	var deepest: float = 0.0

	segment.whole = pitched
	segment.parts = [level, level, pitched, level, level]

	for index in 30:
		spots.append(pitched.origin + pitched.direction * index)
		before.append(ground.height_at(spots[index]))

	ground.cut_trench(segment, pitched)

	for index in spots.size():
		deepest = maxf(deepest, before[index] - ground.height_at(spots[index]))

	assert_gt(deepest, CutTrench.CENTER_DEPTH + 1.0, "the slope above the edge goes, as beside it")


## A planta acima de uma lâmina que desce para o morro ia embora "com a terra", mas a terra ali
## fica (só a vala abre): a lâmina parte o tronco.
func test_a_plant_above_a_downward_cut_is_sliced_not_dug_out() -> void:
	var hit: WildsFloraHit = WildsFloraHit.of_spell(_downward_blade(), null)
	var on_slope: Vector3 = Vector3(1.0, BLADE_HEIGHT + 3.0, -10.0)

	assert_false(hit.undermines(on_slope), "the ground under it stays")
	assert_true(hit.slices(on_slope))


## Lâmina quase deitada cruza o chão de raspão: a grossura dela virava uma vala de dezenas de metros
## em volta da linha riscada.
func test_a_grazing_cut_opens_a_narrow_slit() -> void:
	var ground: WildsScarGround = _ground(null)
	var blade: Impact = _blade_toward(Vector3(0.0, -0.05, 1.0), 1.0)
	var crossing: Vector3 = blade.origin + blade.direction * (blade.origin.y / -blade.direction.y)
	var aside: Vector3 = crossing + Vector3.BACK * (CutTrench.SLIT_REACH + 2.0)

	ground.cut_trench(blade, blade)

	assert_lt(ground.height_at(crossing), -CutTrench.CENTER_DEPTH * 0.6, "a deep slit on the line")
	assert_almost_eq(ground.height_at(Vector3(aside.x, 0.0, aside.z)), 0.0, 0.001, "narrow")


func test_a_blade_that_dips_into_level_ground_bites_it() -> void:
	var flat: Callable = func(_point: Vector3) -> float: return 0.0
	var tilted: Impact = _level_blade()

	tilted.origin.y = 1.0
	tilted.roll = deg_to_rad(30.0)

	assert_true(CutTrench.bites(_downward_blade(), flat), "aimed down into it")
	assert_true(CutTrench.bites(tilted, flat), "only its low side reaches it")


func test_the_trench_closes_when_the_world_is_restored() -> void:
	var ground: WildsScarGround = _ground(_slope())
	var blade: Impact = _level_blade()
	var before: float = ground.height_at(Vector3.ZERO)

	ground.cut_trench(blade, blade)
	ground.restore()

	assert_almost_eq(ground.height_at(Vector3.ZERO), before, 0.001)


func test_only_a_stroke_into_rising_ground_bites() -> void:
	var blade: Impact = _level_blade()
	var slope: Callable = func(point: Vector3) -> float: return (point.z + 24.0) / SIZE * SLOPE_RISE
	var flat: Callable = func(_point: Vector3) -> float: return 0.0

	assert_true(CutTrench.bites(blade, slope))
	assert_false(CutTrench.bites(blade, flat))


func test_a_cut_into_the_generated_hillside_opens_a_trench_and_one_on_level_ground_does_not(
) -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var scars: WildsScars = WildsScars.new()
	var spawn: Vector3
	var uphill: Vector3
	var downhill: Vector3
	var probe: Vector3
	var before: float

	streamer.open_world(WORLD_SEED)
	scars.streamer = streamer
	add_child_autoqfree(scars)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)
	spawn.y = streamer.height_at(spawn.x, spawn.z)
	uphill = _steepest(streamer, spawn, 1.0)
	downhill = _steepest(streamer, spawn, -1.0)

	scars._marks.take_world_impact(_cut_from(spawn, downhill), scars)
	assert_eq(scars.scars().size(), 0, "descendo, a lâmina passa por cima do chão")

	probe = spawn + uphill * PROBE_DISTANCE
	before = scars.height_at(probe)
	assert_gt(before, spawn.y + CleaveSpell.CUT_HEIGHT + 0.5, "a semente tem encosta perto")
	scars._marks.take_world_impact(_cut_from(spawn, uphill), scars)
	scars.flush_jobs()
	await wait_process_frames(2)
	scars.flush_jobs()

	assert_eq(scars.scars().size(), 1, "um chão de cratera para o corte")
	assert_lt(scars.height_at(probe), before - 0.5, "a encosta ganha o talho")
	Destruction.restore_world(get_tree())
	scars.flush_jobs()
	await wait_process_frames(2)
	assert_almost_eq(scars.height_at(probe), before, 0.05, "e ele volta com o resto")


## As plantas depois do talho são conferidas só na pegada dele (com folga): um acerto do chão
## inteiro logo depois não acha nenhuma fora do lugar.
func test_settling_plants_around_the_trench_leaves_none_behind() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var scars: WildsScars = WildsScars.new()
	var spawn: Vector3
	var scar: WildsScar
	var floras: Array[WildsScarFlora] = []

	streamer.open_world(WORLD_SEED)
	scars.streamer = streamer
	add_child_autoqfree(scars)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)
	spawn.y = streamer.height_at(spawn.x, spawn.z)
	scars._marks.take_world_impact(_cut_from(spawn, _steepest(streamer, spawn, 1.0)), scars)

	for _round in 4:
		scars.flush_jobs()
		await wait_process_frames(2)

	scar = scars.scars()[0]
	floras.assign(scar._flora_by_chunk.values())
	assert_gt(floras.size(), 0, "o chão do talho leva plantas")
	assert_lt(scar.dirty_flora_area().get_area(), 100.0 * 100.0, "só a pegada foi conferida")

	for flora in floras:
		flora.conform(scar.ground)

	assert_true(
		floras.all(
			func(flora: WildsScarFlora) -> bool: return flora._content._dirty_groups.is_empty()
		),
		"nenhuma planta ficou fora do lugar"
	)


func _cut_from(spawn: Vector3, direction: Vector3) -> Impact:
	var origin: Vector3 = spawn + Vector3.UP * CleaveSpell.CUT_HEIGHT
	var blade: Impact = Impact.new(origin, direction, CleaveSpell.CUT_RADIUS, 3000.0, BLADE_LENGTH)

	blade.half_width = HALF_WIDTH

	return blade


## Rumo deitado (de oito) em que o chão mais sobe (sign 1) ou mais desce (sign -1) a partir de spot.
func _steepest(streamer: WildsStreamer, spot: Vector3, sign: float) -> Vector3:
	var best: Vector3 = Vector3.FORWARD
	var best_rise: float = -INF

	for step in 8:
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, step * TAU / 8.0)
		var probe: Vector3 = spot + direction * PROBE_DISTANCE
		var rise: float = (streamer.height_at(probe.x, probe.z) - spot.y) * sign

		if rise > best_rise:
			best_rise = rise
			best = direction

	return best


## Pedido do dono: a bola de fogo pesada deixa um U afundado na terra; trechos encavalados não
## cavam duas vezes, e ao lado nada muda.
func test_the_fireball_groove_is_a_u_dug_once() -> void:
	var ground: WildsScarGround = _ground(
		GroundRelief.new(PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), SIZE, 2)
	)
	var middle: Vector3 = Vector3(0.0, 0.0, 0.0)
	var wall: Vector3 = Vector3(1.0, 0.0, 0.0)
	var beside: Vector3 = Vector3(3.0, 0.0, 0.0)
	var flat: float = ground.height_at(middle)

	ground.dig_groove(Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.0, 1.0), 2.0, 0.4)
	ground.dig_groove(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 4.0), 2.0, 0.4)
	ground.settle_groove()

	assert_almost_eq(ground.height_at(middle), flat - 0.4, 0.05, "deepest in the middle, once")
	assert_between(ground.height_at(wall), flat - 0.4, flat, "the wall climbs")
	assert_almost_eq(ground.height_at(beside), flat, 0.001, "beside, untouched")
	assert_true(ground.is_damaged(), "it heals with the rest")


## Lâmina que sai a BLADE_HEIGHT do chão reto e desce para ele, como o risco puxado para o chão.
func _downward_blade() -> Impact:
	var blade: Impact = Impact.new(
		Vector3(0.0, BLADE_HEIGHT, -20.0), Vector3(0.0, -0.3, 1.0), 0.7, 3000.0, BLADE_LENGTH
	)

	blade.half_width = HALF_WIDTH

	return blade


func _level_blade() -> Impact:
	var blade: Impact = Impact.new(
		Vector3(0.0, BLADE_HEIGHT, -23.0), Vector3.BACK, 0.7, 3000.0, BLADE_LENGTH
	)

	blade.half_width = HALF_WIDTH

	return blade


func _blade_toward(direction: Vector3, height: float) -> Impact:
	var blade: Impact = Impact.new(
		Vector3(0.0, height, -23.0), direction, 0.7, 3000.0, BLADE_LENGTH
	)

	blade.half_width = HALF_WIDTH

	return blade


func _slope() -> GroundRelief:
	return GroundRelief.new(PackedFloat32Array([0.0, 0.0, SLOPE_RISE, SLOPE_RISE]), SIZE, 2)


func _ground(relief: GroundRelief) -> WildsScarGround:
	var ground: WildsScarGround = WildsScarGround.new()

	ground.size = SIZE
	ground.vertices_per_meter = 2.0
	ground.has_grass = false
	ground.relief = relief

	return add_child_autofree(ground)
