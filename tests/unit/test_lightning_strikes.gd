extends GutTest
## Raios da tempestade que caem no mundo gerado (features/wilds/lightning_strikes.gd): acertam a
## árvore mais alta, abrem buraco, põem fogo e respeitam quem joga, a água, a vila e as crateras.

const WORLD_SEED: int = 4242

var _streamer: WildsStreamer
var _scars: WildsScars
var _strikes: LightningStrikes
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_strikes = LightningStrikes.new()
	_strikes.streamer = _streamer
	_strikes.scars = _scars
	add_child_autoqfree(_strikes)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)


## As crateras saem antes do mundo, como no jogo: elas esperam as threads que ainda leem as plantas.
func after_each() -> void:
	_scars.free()


func test_a_bolt_breaks_the_tallest_tree_and_sets_the_ground_on_fire() -> void:
	var foot: Vector3 = _tree_spot()
	var before: float = _streamer.height_at(foot.x, foot.z)

	assert_true(_streamer.breakables.tallest_tree_near(foot, 0.1).is_finite(), "tem árvore")

	_strikes.land(foot)
	_streamer.breakables.flush_jobs()
	_scars.flush_jobs()

	assert_false(_streamer.breakables.tallest_tree_near(foot, 0.1).is_finite(), "quebrou")
	assert_lt(_scars.height_at(foot), before - 0.2, "abriu buraco")
	assert_gt(_scars.burning_cell_count(), 0, "a relva em volta pega fogo")


## Montar a cena da bola de fogo no quadro do raio pesava junto com o estrago dele: o estouro já
## espera montado, é ele que cai, e o do próximo raio fica pronto no quadro seguinte.
func test_the_bolt_lands_with_a_burst_built_before_it() -> void:
	var waiting: Fireball = _strikes.get("_next_burst")

	assert_not_null(waiting, "o estouro do raio já espera montado")
	assert_false(waiting.is_inside_tree(), "fora da cena até o raio")

	_strikes.land(_tree_spot())

	assert_true(waiting.is_inside_tree(), "é ele que estoura")
	assert_eq(waiting.get_parent(), _strikes)
	await wait_process_frames(2)
	assert_not_null(_strikes.get("_next_burst"), "o do próximo raio fica pronto")
	assert_ne(_strikes.get("_next_burst"), waiting)


## Regressão do dono: o raio caía e estourava como a bola de fogo cheia (bola de poder e estouro).
func test_a_bolt_hits_without_the_fireball_burst_nor_its_boom() -> void:
	var bursts: Array[Node]
	var booms: Array[Node]
	## Tocadores que outros testes deixaram na raiz não contam: só os que nascem com o raio.
	var before: Array[Node] = get_tree().root.get_children()

	_strikes.land(_tree_spot())
	bursts = _strikes.get_children().filter(func(node: Node) -> bool: return node is Fireball)
	booms = get_tree().root.get_children().filter(
		func(node: Node) -> bool:
			return (
				node is AudioStreamPlayer3D
				and not before.has(node)
				and FireballSounds.BURST_BY_TIER.values().has(node.stream)
			)
	)

	assert_eq(booms.size(), 0, "the thunder is the storm's")
	assert_false(bursts[0].get_node("Burst/Sphere").visible, "no ball of fire")
	assert_false(bursts[0].get_node("Burst/Shock").visible)


func test_no_bolt_on_the_player_nor_outside_the_loaded_world() -> void:
	var nowhere: Vector3 = Vector3(1.0e6, 0.0, 0.0)

	assert_false(_strikes.aim_near(_spawn, _spawn).is_finite(), "longe de quem joga")
	assert_false(_strikes.aim_near(nowhere, _spawn).is_finite())


## A árvore partida ficava atravessada na pista e o herói parava nela (a volta a pé na chuva).
func test_no_bolt_by_the_road() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var strikes: LightningStrikes = add_child_autoqfree(LightningStrikes.new())
	var spots: Array[Vector3] = []

	streamer.open_world(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	strikes.streamer = streamer

	for line in RoadLine.all_of(streamer.terrain.clearing.trails):
		var middle: Vector2 = line.point_at(line.length * 0.5)
		var beside: Vector2 = line.beside(
			line.length * 0.5, line.half + LightningStrikes.ROAD_ROOM - 3.0
		)

		spots.append(Vector3(middle.x, 0.0, middle.y))
		spots.append(Vector3(beside.x, 0.0, beside.y))

	for spot in spots:
		assert_true(strikes._is_by_the_road(spot), str(spot))

	assert_false(
		strikes._is_by_the_road(Vector3(-3000.0, 0.0, 3400.0)), "o mato segue levando raio"
	)


func test_bolts_leave_room_for_the_craters_of_the_spells() -> void:
	for index in LightningStrikes.MAX_HOLES + 2:
		_strikes.land(_ground(_spawn + Vector3(index * 30.0 - 60.0, 0.0, 0.0)))
		_scars.flush_jobs()

	assert_eq(_scars.scars().size(), LightningStrikes.MAX_HOLES)
	assert_lt(LightningStrikes.MAX_HOLES, WildsScars.MAX_SCARS - 1)


## Um em cada cinco estouros cheios tinha um raio entre soltar e estourar (0,4 s): o buraco dele
## jogava fora a cratera pronta e o pior segundo caía de 50 para 35 fps.
func test_a_bolt_just_before_the_blast_keeps_the_crater_that_is_ready() -> void:
	var fireball: float = 42.0
	var caster: Node3D = add_child_autofree(Node3D.new())
	var scar: WildsScar

	caster.global_position = _spawn + Vector3.RIGHT * fireball
	_scars.foresee_blast(_spawn, fireball, caster)
	_scars.flush_jobs()
	_scars.prepare_blast(_spawn, fireball)
	_scars.flush_jobs()
	scar = _scars.scars()[-1]
	assert_not_null(scar.draft, "a cratera está pronta")

	_strikes.land(_ground(_spawn + Vector3(6.0, 0.0, 4.0)))
	_scars.flush_jobs()
	assert_not_null(scar.draft, "e continua pronta depois do raio")
	assert_gt(get_tree().root.find_children("*", "ScorchMark", true, false).size(), 0, "chamuscou")


## Na beira de uma cratera grande, abrir outra refaria o chão inteiro dela (raio e bola de fogo).
func test_a_bolt_beside_a_big_crater_does_not_rebuild_it() -> void:
	var crater: WildsScar

	_scars.prepare_blast(_spawn, 42.0)
	_scars.flush_jobs()
	crater = _scars.scars()[0]
	_strikes.land(_ground(Vector3(crater.rect.end.x + 2.0, 0.0, _spawn.z)))
	_scars.flush_jobs()

	assert_eq(_scars.scars().size(), 1)
	assert_same(_scars.scars()[0], crater)


func test_the_open_world_gives_its_storm_the_strikes() -> void:
	var code: String = FileAccess.get_file_as_string("res://features/wilds/open_world.gd")

	assert_true("storm.strikes = strikes" in code)


func _ground(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _streamer.height_at(spot.x, spot.z), spot.z)


## Um lugar de raio com árvore, para quem está em _spawn.
func _tree_spot() -> Vector3:
	for index in 60:
		var turn: Vector2 = Vector2.from_angle(index * 2.4) * (40.0 + index % 4 * 8.0)
		var spot: Vector3 = _spawn + Vector3(turn.x, 0.0, turn.y)
		var tree: Vector3 = _streamer.breakables.tallest_tree_near(spot, 16.0)

		if tree.is_finite() and _strikes.aim_near(spot, _spawn).is_finite():
			return _strikes.aim_near(spot, _spawn)

	fail_test("nenhuma árvore em volta")

	return _spawn
