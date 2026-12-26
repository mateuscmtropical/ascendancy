extends GutTest
## O trigo que pega fogo: o talhão arde inteiro e a passagem de terra segura o fogo; na grama ele
## continua a morrer sozinho; o espantalho apanhado corre em chamas, de dia também, e cai.

const FIELD: Rect2 = Rect2(-16.0, -10.0, 32.0, 20.0)
const BURN_SECONDS: int = 70

var _town: WildsClearing


func before_all() -> void:
	_town = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default()).clearing


func test_ripe_wheat_burns_to_the_paths_and_stops_there() -> void:
	var ground: BlastGround = _ground()
	var fire: FireGrid = _fire_on(ground)
	var inside: Vector2i
	var outside: Vector2i

	fire.tinder_at = func(at: Vector3) -> float:
		return 1.0 if FIELD.has_point(Vector2(at.x, at.z)) else 0.0
	fire.ignite(Vector3(-12.0, 0.0, -6.0), 1.5)
	_pass_time(fire)
	inside = _burnt(ground, FIELD, true)
	outside = _burnt(ground, FIELD.grow(4.0), false)
	assert_gt(inside.x, inside.y * 0.95, "%s of the wheat" % inside)
	assert_lt(outside.x, outside.y * 0.4, "%s of the grass around it" % outside)
	assert_eq(fire.burning_cell_count(), 0, "and it goes out by itself")


func test_grass_alone_still_lets_the_fire_die() -> void:
	var ground: BlastGround = _ground()
	var fire: FireGrid = _fire_on(ground)
	var burnt: Vector2i

	fire.ignite(Vector3(-12.0, 0.0, -6.0), 1.5)
	_pass_time(fire)
	burnt = _burnt(ground, FIELD, true)
	assert_lt(burnt.x, burnt.y * 0.4, "%s" % burnt)


func test_a_blast_in_the_wheat_opens_ground_for_the_whole_plot() -> void:
	var post: Vector2 = ThresherField.posts()[0]
	var center: Vector3 = Vector3(post.x, 0.0, post.y)
	var none: Array[WildsScar] = []
	var on_wheat: Rect2 = WildsScarArea.to_open(none, center, 2.0, _town)
	var on_grass: Rect2 = WildsScarArea.to_open(none, Vector3(0.0, 0.0, 700.0), 2.0, _town)

	assert_eq(on_wheat.size.x, WildsScar.FINE_SIDE)
	assert_true(on_wheat.has_point(post))
	assert_eq(fposmod(on_wheat.position.x, WildsChunk.CELL), 0.0, "on the chunks' grid")
	assert_lt(on_grass.size.x, 40.0)
	assert_eq(WheatFire.straw_at(center, on_wheat, _town), 1.0)
	assert_eq(
		WheatFire.straw_at(Vector3(on_wheat.position.x + 2.0, 0.0, post.y), on_wheat, _town), 0.0
	)


func test_a_scarecrow_in_the_flames_runs_and_falls() -> void:
	var miller: Node3D = add_child_autofree(Node3D.new())
	var fire: WheatFire = add_child_autofree(WheatFire.new(miller, miller))
	var beast: Creature = Creature.new()
	var post: Vector2 = ThresherField.posts()[0]

	beast.species = Creature.Species.THRESHER
	beast.tactics = ArmorTactics.of_role(ThresherTactics.ROLE)
	beast.is_varied = false
	add_child_autofree(beast)
	beast.set_physics_process(false)
	beast.global_position = Vector3(post.x, 0.0, post.y)
	fire.run_through(PackedVector3Array([beast.global_position + Vector3.RIGHT * 5.0]))
	assert_eq(fire.burning.size(), 0, "the flames are still away")
	assert_eq(miller.get_child_count(), 1, "but the miller has seen them")

	fire.run_through(PackedVector3Array([beast.global_position + Vector3.RIGHT]))
	assert_eq(fire.burning, [beast] as Array[Creature])
	assert_eq(miller.get_child_count(), 1, "he shouts once")
	assert_true((beast.tactics as ThresherTactics).is_fighting(), "it runs even by day")
	assert_eq(beast.mood(), Creature.Mood.HUNT)
	beast.home = beast.global_position
	beast.prey = miller
	miller.global_position = beast.global_position + Vector3(0.0, 0.0, 12.0)

	for _step in 60:
		beast._physics_process(1.0 / 60.0)

	assert_lt(beast.global_position.distance_to(miller.global_position), 10.0, "after who lit it")

	for _step in 14:
		fire._process(WheatFire.TICK)

		if not beast.vitals.is_dead():
			beast.vitals.refill()

	assert_true(beast.vitals.is_dead(), "straw does not last, not even back home")


## Defeito achado filmando o trailer (25/12): o bicho em chamas que saía da cena dava erro a cada
## conta, e os outros paravam de queimar.
func test_a_burning_beast_that_leaves_the_world_is_forgotten() -> void:
	var fire: WheatFire = add_child_autofree(WheatFire.new(Node3D.new(), null))
	var gone: Creature = Creature.new()

	autofree(fire._miller)
	fire.burning.append(gone)
	gone.free()
	fire._process(WheatFire.TICK)
	assert_eq(fire.burning.size(), 0)
	assert_engine_error_count(0, "sem erro na conta")


func _ground() -> BlastGround:
	var ground: BlastGround = BlastGround.new()

	ground.size = 48.0
	ground.vertices_per_meter = 2
	ground.has_grass = false

	return add_child_autofree(ground)


func _fire_on(ground: BlastGround) -> FireGrid:
	var fire: FireGrid = FireGrid.new()

	fire.ground = ground
	fire.random_seed = 7

	return add_child_autofree(fire)


func _pass_time(fire: FireGrid) -> void:
	for _tick in roundi(BURN_SECONDS / FireGrid.TICK_SECONDS):
		fire.advance(FireGrid.TICK_SECONDS)


## Quantos pontos (de quantos) queimaram: os de dentro do talhão, ou os da faixa area em volta dele.
func _burnt(ground: BlastGround, area: Rect2, is_inside: bool) -> Vector2i:
	var count: Vector2i = Vector2i.ZERO

	for column in int(area.size.x):
		for row in int(area.size.y):
			var spot: Vector2 = area.position + Vector2(column + 0.5, row + 0.5)

			if FIELD.has_point(spot) != is_inside:
				continue

			count.y += 1
			count.x += int(ground.burn_at(Vector3(spot.x, 0.0, spot.y)) > FireGrid.FUEL_BURN_LIMIT)

	return count
