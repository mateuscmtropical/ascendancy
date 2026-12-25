extends GutTest
## A rua de Glasshaven: o chão do mundo fica sempre por baixo do que foi construído, o gerador de
## quarteirão não entra no trecho, sobe-se do portão ao largo sem degrau que trave, o caminho de
## cima liga a escada da casa-torre ao quarto, o baú dá o prêmio uma vez, as lanternas acendem em
## fila, as pombas levantam e a gente está de pé no chão dela.

const PLAYER_MASK: int = 1
const STEP: float = 0.5
## O herói sobe degrau até isto (PlayerController) e ladeira até 45 graus.
const MAX_STEP: float = 0.45
const BODY: Vector2 = Vector2(0.35, 1.7)
const MUSTER_SECONDS: float = 15.0
## Meia largura da rua que fica livre de gente parada e de coisa, em metros.
const CLEAR_HALF: float = 2.0
## O que fica preso à parede, sem chão embaixo.
const HUNG: Array[String] = ["res://art/props/Banner_2.gltf"]
const SEATS: Array[String] = ["res://art/town/park_bench.gltf", "res://art/props/Stool.gltf"]

static var _terrain: WildsTerrain
static var _place: WildsPlace

var _street: Glasshaven
var _hero: Node3D


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_place = GlasshavenSite.place_among(_terrain.clearing.pads.places)
	_hero = Node3D.new()
	add_child(_hero)
	_hero.global_position = Vector3(GlasshavenSite.GATE.x, 14.0, GlasshavenSite.GATE.y)
	_street = Glasshaven.new(_place, null, _hero)
	add_child(_street)
	await wait_physics_frames(40)


func after_all() -> void:
	_street.free()
	_hero.free()


func test_the_city_keeps_its_levels_and_gets_the_streets_hill() -> void:
	var gate: Vector2 = GlasshavenSite.GATE
	var beside: Vector2 = gate + Vector2(-30.0, -75.0)

	assert_true(_place.layout is WildsHavenLayout)
	assert_gt(_place.levels.size(), 1, "os patamares da cidade continuam")
	assert_almost_eq(_terrain.height_at(gate.x, gate.y), _street.position.y, 0.01)
	assert_gt(_terrain.height_at(beside.x, beside.y), _street.position.y + 4.0, "o morro do largo")
	assert_eq(_place.layout.relief(gate + Vector2(200.0, -200.0)), 0.0)


func test_stalls_and_crates_of_the_street_are_solid() -> void:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	var open: Array[Array] = []

	for item: Array in GlasshavenProps.GOODS:
		if not BuiltPiece.is_solid(item[0]):
			continue

		query.position = _street.to_global(
			Glasshaven.spot(item[1], item[2], item[3]) + Vector3.UP * 0.12
		)

		if _street.get_world_3d().direct_space_state.intersect_point(query).is_empty():
			open.append(item)

	assert_eq(str(open), "[]")


func test_doves_never_land_on_a_hero_running_among_them() -> void:
	var doves: SquareDoves = _street.find_children("Doves", "", true, false)[0]
	var before: Vector3 = _hero.global_position

	doves.listener = _hero
	doves.scare()

	for step in 900:
		_hero.global_position = doves.to_global(doves._spots[step % 2])
		doves._process(1.0 / 60.0)

	assert_true(doves.is_flying(), "15 s depois, ainda no ar")
	_hero.global_position = before
	doves.listener = _hero


func test_the_worlds_ground_never_shows_through_the_paving() -> void:
	var worst: float = -INF

	for point in GlasshavenSite.street():
		var spot: Vector3 = _street.to_global(point)

		worst = maxf(worst, _terrain.height_at(spot.x, spot.z) - spot.y)

	for spot: Vector3 in [Glasshaven.spot(-5, 76, 14), Glasshaven.spot(38.5, 42, 8)]:
		var here: Vector3 = _street.to_global(spot)

		worst = maxf(worst, _terrain.height_at(here.x, here.z) - here.y)

	assert_lt(worst, 0.03, "o ponto fora do portão fica no nível do campo; o resto, por baixo")


func test_the_block_generator_leaves_the_handmade_stretch_alone() -> void:
	var region: Rect2 = GlasshavenSite.region()
	var inside: int = 0
	var coords: Vector2i = WildsChunk.coords_of(region.get_center().x, region.get_center().y)

	for index in 9:
		@warning_ignore("integer_division")
		var chunk: WildsChunk = WildsChunkBuilder.build(
			_terrain, coords + Vector2i(index % 3 - 1, index / 3 - 1)
		)

		inside += _pieces_inside(chunk, region.grow(-6.0))

	assert_eq(inside, 0)


func test_the_hero_climbs_from_the_gate_to_the_square() -> void:
	var line: Array[Vector3] = GlasshavenSite.street()

	assert_lt(_worst_rise(line), MAX_STEP, "sem degrau alto no meio da rua")
	assert_eq(_blocked_spots(line), [], "nada no caminho da rua")


func test_the_bakers_steps_reach_the_square() -> void:
	var line: Array[Vector3] = _line_between(
		Glasshaven.spot(-11.6, 29.0, 1.7), Glasshaven.spot(-11.6, 64.0, 14.0)
	)

	assert_lt(_worst_rise(line), MAX_STEP)
	assert_eq(_blocked_spots(line), [])


func test_the_high_road_leads_from_the_tower_stair_to_the_keepers_room() -> void:
	var corner: float = 3.92
	var base: Vector3 = Vector3(16.6, 35.4, 5.0)
	var turns: Array[Vector2] = [
		Vector2(corner, -corner),
		Vector2(-corner, -corner),
		Vector2(-corner, corner),
		Vector2(corner, corner),
		Vector2(corner, -corner)
	]
	var line: Array[Vector3] = []

	for flight in 4:
		var low: Vector3 = Glasshaven.spot(
			base.x + turns[flight].x, base.y + turns[flight].y, base.z + 14.5 * flight / 4.0
		)
		var high: Vector3 = Glasshaven.spot(
			base.x + turns[flight + 1].x,
			base.y + turns[flight + 1].y,
			base.z + 14.5 * (flight + 1) / 4.0
		)

		line.append_array(_line_between(low, high))

	line.append_array(_line_between(line[-1], Glasshaven.spot(27.1, 34.2, 19.5)))
	line.append_array(_line_between(line[-1], Glasshaven.spot(9.1, 79.2, 19.5)))
	line.append_array(_line_between(line[-1], Glasshaven.spot(8.0, 81.0, 19.5)))

	assert_eq(_holes(line), [], "chão em todo o caminho")
	assert_lt(_worst_rise(line), MAX_STEP, "da escada ao quarto sem pulo")
	assert_eq(str(_blocked_spots(line)), "[]", "a ponte e o canal estão livres")


func test_the_way_out_drops_on_the_hay() -> void:
	var out: Vector3 = Glasshaven.spot(4.9, 78.1, 20.0)
	var landing: float = _ground_at(out)

	assert_between(landing, 15.0, 16.2, "a carroça de feno, não a pedra do largo")


func test_the_chest_pays_once() -> void:
	var bag: Inventory = Inventory.new()

	add_child_autofree(bag)

	var coins: int = bag.coins

	_street.chest._give_to(bag)

	assert_eq(bag.count_of(&"mana_crystal"), Glasshaven.CHEST_LOOT[&"mana_crystal"])
	assert_eq(bag.coins, coins + Glasshaven.CHEST_COINS)
	_street.chest.switch.use()
	assert_true(_street.chest.is_open())
	assert_false(_street.chest.switch.is_in_reach(), "aberto, cala")


func test_the_lamps_light_up_the_street_one_by_one() -> void:
	assert_eq(LampRow.share_of(0, 10, 0.0), 0.0)
	assert_gt(LampRow.share_of(0, 10, 0.1), 0.5, "a primeira logo")
	assert_eq(LampRow.share_of(9, 10, 0.5), 0.0, "a do largo espera")
	assert_eq(LampRow.share_of(9, 10, 1.0), 1.0, "de noite, todas")


func test_the_doves_fly_from_who_runs_not_from_who_walks() -> void:
	var doves: SquareDoves = _street.doves
	var among: Vector3 = SquareDoves.CENTER + Vector3(5.0, 0.0, 0.0)

	assert_false(doves.is_scared_by(among, 1.4))
	assert_true(doves.is_scared_by(among, 5.2))
	assert_false(doves.is_scared_by(among + Vector3(40.0, 0.0, 0.0), 5.2))
	doves.scare()
	doves._flight = 4.0
	assert_gt(doves._stand_of(0, 4.0).origin.y, SquareDoves.CENTER.y + 8.0)
	doves._flight = -1.0


func test_everybody_stands_on_the_ground_of_the_street() -> void:
	var expected: int = GlasshavenFolk.STANDING.size() + GlasshavenFolk.WALKERS.size()
	var people: Array[Node]
	var floating: Array = []

	# Entra um por quadro (PlaceCrew): máquina lenta conta 12 dos 18 depois de um tempo fixo.
	await wait_until(
		func() -> bool: return _street.folk.members().size() == expected, MUSTER_SECONDS
	)
	people = _street.folk.members()
	assert_eq(people.size(), expected)

	for person: Node3D in people:
		var here: Vector3 = _street.to_local(person.global_position)
		var is_seated: bool = String((person as BeatWalker).idle_animation).contains("Sitting")

		if (
			not is_seated
			and absf(_ground_at(here + Vector3.UP * 0.8, [person.get_rid()]) - here.y) > 0.2
		):
			floating.append("%s %s" % [person.name, here])

	assert_eq(floating.size(), 0, "\n".join(floating))


func test_nothing_and_nobody_stands_in_the_way_of_the_street() -> void:
	var spots: Array[Vector3] = _spots_of_goods(GlasshavenProps.GOODS)
	var in_the_way: Array[Vector3]

	spots.append_array(_spots_of_people())
	in_the_way = spots.filter(
		func(spot: Vector3) -> bool: return spot.z < 0.0 and _away_from_street(spot) < CLEAR_HALF
	)
	assert_eq(str(in_the_way), "[]")


func test_the_goods_stand_on_the_paving_or_on_one_another() -> void:
	var goods: Array = GlasshavenProps.GOODS.filter(
		func(item: Array) -> bool: return not HUNG.has(String(item[0]))
	)
	var spots: Array[Vector3] = _spots_of_goods(goods)
	var solid: Array[RID] = _bodies_of_goods()
	var loose: Array[Vector3] = spots.filter(
		func(spot: Vector3) -> bool:
			var is_on_paving: bool = (
				absf(_ground_at(spot + Vector3.UP * 0.3, solid) - spot.y) < 0.12
			)

			return not is_on_paving and not _is_on_another(spot, spots)
	)

	assert_eq(str(loose), "[]")


## Caixa e barraca são sólidas: para achar o calçamento embaixo delas, ficam fora da busca.
func _bodies_of_goods() -> Array[RID]:
	var bodies: Array[RID] = []

	for prop: GlasshavenProps in _street.find_children("*", "GlasshavenProps", true, false):
		for body: StaticBody3D in prop.find_children("*", "StaticBody3D", true, false):
			bodies.append(body.get_rid())

	return bodies


func test_nobody_stands_inside_a_wall_a_prop_or_another_person() -> void:
	var people: Array[Vector3] = _spots_of_people()
	var solid: Array[Vector3] = _spots_of_goods(
		GlasshavenProps.GOODS.filter(func(item: Array) -> bool: return not SEATS.has(item[0]))
	)
	var crowded: Array[Vector3] = people.filter(
		func(spot: Vector3) -> bool: return _nearest(spot, people) < 0.7
	)
	var buried: Array[Vector3] = people.filter(
		func(spot: Vector3) -> bool: return _nearest(spot, solid) < 0.6
	)

	assert_eq(str(crowded), "[]", "um em cima do outro")
	assert_eq(str(buried), "[]", "dentro de uma peça")

	for person: Node3D in _street.folk.members():
		var here: Vector3 = _street.to_local(person.global_position)
		var is_seated: bool = String((person as BeatWalker).idle_animation).contains("Sitting")

		assert_true(is_seated or not _is_walled(here), "%s na parede" % person.name)


func test_the_moss_knows_how_high_the_foot_of_the_walls_is() -> void:
	var ends: PackedVector3Array = _street.stretches()
	var shader: Shader = Glasshaven.AGED_MATERIALS[0].shader
	var most: int = shader.code.get_slice("MAX_STRETCHES = ", 1).to_int()

	@warning_ignore("integer_division")
	assert_between(ends.size() / 2, 10, most, "cabe na lista do shader")
	assert_eq(ends[0], _street.position + GlasshavenSite.street()[0])
	assert_eq(ends[-3], _street.position + GlasshavenSite.street()[-1])

	for material in Glasshaven.AGED_MATERIALS:
		assert_eq(material.get_shader_parameter(&"stretches"), ends)


func _spots_of_goods(goods: Array) -> Array[Vector3]:
	var spots: Array[Vector3] = []

	for item: Array in goods:
		spots.append(Glasshaven.spot(item[1], item[2], item[3]))

	return spots


func _spots_of_people() -> Array[Vector3]:
	var spots: Array[Vector3] = []

	for person in GlasshavenFolk.STANDING:
		var at: Vector3 = person["at"]

		spots.append(Glasshaven.spot(at.x, at.y, at.z))

	return spots


## Metros, no plano, do ponto ao meio da rua (só do trecho dela que passa na altura dele).
func _away_from_street(spot: Vector3) -> float:
	var line: Array[Vector3] = GlasshavenSite.street()
	var here: Vector3 = _flattened(spot)
	var away: Array = range(line.size() - 1).map(
		func(index: int) -> float:
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
				here, _flattened(line[index]), _flattened(line[index + 1])
			)

			return here.distance_to(nearest) if absf(line[index].y - spot.y) < 3.0 else INF
	)

	return away.min()


func _flattened(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)


## Metros até o mais perto dos outros pontos.
func _nearest(spot: Vector3, others: Array) -> float:
	var away: Array = (
		others.filter(func(other: Vector3) -> bool: return other != spot).map(spot.distance_to)
	)

	return away.min() if not away.is_empty() else INF


func _is_on_another(spot: Vector3, spots: Array[Vector3]) -> bool:
	return spots.any(
		func(other: Vector3) -> bool:
			var rise: float = spot.y - other.y

			return rise > 0.3 and rise < 1.0 and _flattened(spot - other).length() < 1.1
	)


## Parede no lugar do corpo de quem está em here (os outros corpos não contam).
func _is_walled(here: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var space: PhysicsDirectSpaceState3D = _street.get_world_3d().direct_space_state
	var hits: Array[Dictionary]

	body.radius = 0.2
	body.height = 1.2
	query.shape = body
	query.collision_mask = PLAYER_MASK
	query.transform.origin = _street.to_global(here + Vector3.UP * 1.1)
	hits = space.intersect_shape(query)

	return hits.any(func(hit: Dictionary) -> bool: return hit["collider"] is StaticBody3D)


func _pieces_inside(chunk: WildsChunk, area: Rect2) -> int:
	var count: int = 0

	for part: int in chunk.places:
		var numbers: PackedFloat32Array = chunk.places[part]

		@warning_ignore("integer_division")
		for index in numbers.size() / WildsChunk.TRANSFORM_FLOATS:
			var at: int = index * WildsChunk.TRANSFORM_FLOATS

			count += int(
				area.has_point(chunk.area().position + Vector2(numbers[at + 3], numbers[at + 11]))
			)

	return count


func _line_between(from: Vector3, to: Vector3) -> Array[Vector3]:
	var count: int = maxi(1, ceili(from.distance_to(to) / STEP))
	var line: Array[Vector3] = []

	for index in count + 1:
		line.append(from.lerp(to, float(index) / count))

	return line


## O maior degrau entre dois passos seguidos, pelo chão que o corpo pisa.
func _worst_rise(line: Array[Vector3]) -> float:
	var worst: float = 0.0
	var before: float = _ground_at(line[0] + Vector3.UP)

	for index in line.size() - 1:
		var steps: Array[Vector3] = _line_between(line[index], line[index + 1])

		for spot in steps:
			var here: float = _ground_at(spot + Vector3.UP)

			worst = maxf(worst, absf(here - before))
			before = here

	return worst


## Os pontos da linha sem chão embaixo.
func _holes(line: Array[Vector3]) -> Array[Vector3]:
	return line.filter(
		func(spot: Vector3) -> bool: return _ground_at(spot + Vector3.UP) < spot.y - 1.0
	)


## Onde o corpo do herói não cabe.
func _blocked_spots(line: Array[Vector3]) -> Array[Vector3]:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var space: PhysicsDirectSpaceState3D = _street.get_world_3d().direct_space_state

	body.radius = BODY.x
	body.height = BODY.y - 0.4
	query.shape = body
	query.collision_mask = PLAYER_MASK

	return line.filter(
		func(spot: Vector3) -> bool:
			var floor_here: float = _ground_at(spot + Vector3.UP)

			query.transform.origin = _street.to_global(
				Vector3(spot.x, floor_here + 0.45 + body.height * 0.5, spot.z)
			)

			return not space.intersect_shape(query, 1).is_empty()
	)


func _ground_at(spot: Vector3, but: Array[RID] = []) -> float:
	var from: Vector3 = _street.to_global(spot)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 8.0, PLAYER_MASK, but
	)
	var hit: Dictionary = _street.get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		return _street.to_local(hit["position"]).y

	# Fora do calçamento, o chão do mundo (que aqui não tem colisão).
	return _terrain.height_at(from.x, from.z) - _street.position.y
