extends GutTest
## O castelo das armaduras vivas no mundo (SealedKeep): fechado em toda a volta, sem a escada de
## cerco, e do lado de fora só o pátio (KeepYard). O herói escolhe entrar pelo portão das treze
## espadas (KeepDoor); os salões só nascem aí, e sair o devolve ao mesmo degrau.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOSS: StringName = &"boss_2"
const WORLD: int = 1
## O tempo da tela escura, com folga (s).
const CROSSING: float = 6.0
## Até onde vão as espadas fincadas diante do portão (m), e quantas são.
const SWORDS: float = 5.6
const THIRTEEN: int = 13
## O braço da câmera atrás do herói (player.tscn).
const CAMERA_ARM: float = 4.2
## Até onde a quina do muro do castelo avança entre as jambas do portão (m).
const WALL_CORNER: float = 0.57

var _castle: SealedKeep
var _hero: PlayerController
var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)

	var places: Array[WildsPlace] = _terrain.clearing.pads.places
	var index: int = places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == BOSS)

	_castle = Dungeon.make(places[index]) as SealedKeep
	add_child(_castle)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = _front(12.0)
	assert_null(_castle.station_boss(_hero), "the fight is inside")
	await wait_physics_frames(3)


func after_all() -> void:
	_castle.free()
	_hero.free()


## Quem guarda os salões está lá dentro; aqui fora, só as do pátio (test_keep_yard.gd).
func test_only_the_yard_is_guarded_outside() -> void:
	var fallen: Array = _castle.find_children("*", "LivingArmorModel", true, false)

	assert_eq(_castle.guard_pens(), [_castle.yard.pen] as Array[CreaturePen])
	assert_eq(_castle.find_children("*", "Creature", true, false), [])
	assert_eq(fallen.size(), ArmorKeepPlan.FALLEN.size())
	assert_true(fallen.all(func(one: LivingArmorModel) -> bool: return one.is_statue))
	assert_null(_castle.door.halls, "and the halls are not there yet")


## Nenhuma divisa aberta dá para o campo: a escada que pulava o muro sumiu, e o muro fechou.
func test_the_castle_is_shut_all_round() -> void:
	var plan: KeepPlan = _castle.keep.plan
	var ways_in: Array = []

	assert_true(plan.room_named("Siege stair").is_empty())
	assert_false(plan.room_named("Gate wall").is_empty())

	for room in plan.rooms:
		var exits: Dictionary[Vector3i, Vector3i] = plan.exits_of(room)

		ways_in.append_array(exits.keys().filter(_opens_outside.bind(exits)))

	assert_eq(ways_in, [])
	assert_false(_hit(_front(3.0) + Vector3.UP, _front(-3.0) + Vector3.UP).is_empty(), "the gate")


func test_the_choice_is_offered_only_before_the_gate() -> void:
	await _put_hero(_front(SealedKeep.DOORSTEP))
	assert_false(_castle.door.give.is_in_reach(), "who comes out is not asked in again")
	await _put_hero(_front(SWORDS))
	assert_true(_castle.door.give.is_in_reach())
	assert_string_contains(_castle.door.give._prompt.text, KeepDoor.ENTER)
	assert_true(
		_hit(_front(KeepVisit.ARRIVAL) + Vector3.UP, _front(1.6) + Vector3.UP).is_empty(),
		"a free way to the gate"
	)


## O cristal do carma do herói tapava o meio do convite.
func test_the_choice_is_read_over_the_crystal_of_the_hero() -> void:
	var prompt: Label3D = _castle.door.give._prompt
	var letters: float = prompt.font_size * prompt.pixel_size

	assert_gt(
		_castle.door.to_local(prompt.global_position).y - letters, PlayerCombat.CRYSTAL_HEIGHT + 0.5
	)
	assert_gt(letters, 0.2)


## Na luta diante do portão a câmera passava entre ele e o herói, e a letra tomava a tela.
func test_the_choice_is_read_from_behind_him_and_not_from_up_close() -> void:
	var prompt: Label3D = _castle.door.give._prompt
	var lens: Vector3 = _front(1.6 + CAMERA_ARM) + Vector3.UP * 2.0

	assert_gt(prompt.visibility_range_begin, 2.0)
	assert_lt(prompt.visibility_range_begin, prompt.global_position.distance_to(lens))


## O portão antigo era de caixas, com a quina do muro do castelo atravessada no meio das folhas. Só
## o sólido dele ficou, e as folhas de hoje passam inteiras à frente da quina.
func test_the_leaves_stand_clear_of_the_corner_of_the_wall() -> void:
	var leaves: AABB = _piece("gate_doors").mesh.get_aabb()

	assert_null(_castle.keep.find_child("OathGate*", true, false), "the old one is not drawn")
	assert_gt(leaves.end.z, WALL_CORNER + 0.1)
	assert_gt(leaves.size.x, 7.0, "jamb to jamb")
	assert_almost_eq(leaves.end.y, 6.5, 1.0)


## Treze espadas, todas com sólido, em duas alas: quem vai até a porta não esbarra em nenhuma, e a
## câmera atrás dele não vê o convite por trás de um elmo.
func test_thirteen_swords_line_the_way_and_none_stands_in_it() -> void:
	var kit: DungeonKit = DungeonKit.of_all(SealedKeep.KITS)
	var feet: Array = kit.shapes_of("gate_vigil").map(
		func(solid: Array) -> Vector3:
			return solid[1] * (solid[0] as Shape3D).get_debug_mesh().get_aabb().get_center()
	)

	assert_eq(feet.size(), THIRTEEN)

	for foot: Vector3 in feet:
		assert_gt(absf(foot.x), 1.6, str(foot))
		assert_between(foot.z, 1.5, SWORDS)


func _piece(piece: String) -> MeshInstance3D:
	var kit: DungeonKit = DungeonKit.of_all(SealedKeep.KITS)
	var shown: Array = _castle.get_children().filter(
		func(one: Node) -> bool:
			return (
				one is MeshInstance3D
				and one.mesh.get_aabb().is_equal_approx(kit.mesh_of(piece).get_aabb())
			)
	)

	assert_eq(shown.size(), 1, piece)

	return shown[0]


## Na saída a câmera ficava entre as espadas, e via o mundo por trás dos elmos.
## O sólido da torre estava girado em relação à pedra dela: a quina passava 43 cm dele, mais que a
## esfera da câmera (camera_probe), e quem lutava junto do portão via a torre por dentro.
func test_the_stone_of_the_gate_tower_stays_inside_its_solid() -> void:
	var kit: DungeonKit = DungeonKit.of_all(SealedKeep.KITS)
	var stone: Array = Array(kit.mesh_of("gate_tower").get_faces()).filter(
		func(spot: Vector3) -> bool: return spot.y > 0.29 and spot.y < 4.0
	)
	var solid: Array = kit.shapes_of("gate_tower").reduce(
		func(so_far: Array, listed: Array) -> Array:
			return so_far + Array((listed[0] as ConvexPolygonShape3D).points),
		[]
	)

	assert_gt(stone.size(), 100)

	for index in 16:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * index / 16.0)

		assert_lte(_farthest(stone, way), _farthest(solid, way) + 0.05, str(way))


func _farthest(spots: Array, way: Vector3) -> float:
	return spots.map(func(spot: Vector3) -> float: return spot.dot(way)).max()


func test_who_comes_out_has_the_swords_behind_the_camera() -> void:
	assert_gt(SealedKeep.DOORSTEP - PlayerCamera.ARM_LENGTH, SWORDS)
	assert_true(
		_hit(_front(SealedKeep.DOORSTEP) + Vector3.UP, _front(SWORDS) + Vector3.UP).is_empty()
	)


## A demo pedia a altura do chão antes de o pedaço de lá carregar: o herói nascia em lugar nenhum.
func test_the_visit_starts_on_the_ground_and_walks_level_to_the_gate() -> void:
	var start: Vector3 = KeepVisit.arrival(_castle, _terrain)
	var rises: Array = range(roundi(KeepVisit.ARRIVAL)).map(_rise_at)

	assert_true(start.is_finite(), str(start))
	assert_almost_eq(start.y, _castle.door.global_position.y, 0.4)
	assert_lt(rises.max(), 0.4)
	assert_gt(rises.min(), -0.4)


func _rise_at(metres: int) -> float:
	var spot: Vector3 = _front(metres)

	return _terrain.height_at(spot.x, spot.z) - _castle.door.global_position.y


func test_every_piece_of_the_front_is_in_a_kit() -> void:
	var kit: DungeonKit = DungeonKit.of_all(SealedKeep.KITS)

	assert_eq(
		SealedKeep.FRONT.filter(func(one: Array) -> bool: return not kit.has_piece(one[0])), []
	)


## O braseiro e o estandarte da direita nasceram dentro da torre redonda, que avança ali.
func test_nothing_of_the_front_is_buried_in_a_wall() -> void:
	var standing: Array = SealedKeep.FRONT.filter(
		func(one: Array) -> bool: return one[0] in ["hall_brazier", "keep_standard"]
	)

	assert_eq(standing.size(), 6)
	assert_eq(standing.filter(_is_buried), [])


func _is_buried(listed: Array) -> bool:
	var spot: Vector3 = _castle.door.to_global(listed[1] + Vector3.UP)
	var hit: Dictionary = _hit(_front(40.0) + Vector3.UP, spot)

	return not hit.is_empty() and hit["position"].distance_to(spot) > 1.2


func test_the_hero_goes_in_falls_inside_and_comes_out_where_he_was() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")
	var door: KeepDoor = _castle.door

	await _put_hero(_front(SealedKeep.DOORSTEP))
	door.give.use()
	await wait_until(_is_inside, CROSSING)
	assert_true(_is_inside())
	assert_eq(door.halls.here(), KeepHalls.FIRE_ROOM)
	assert_eq(combat.waking_place().origin, door.to_global(door._doorstep))
	assert_false(door.halls.is_inside(combat.waking_place().origin))

	door.halls.wants_out.emit()
	assert_false(door.passage.is_running(), "pela porta de carvalho não há magia")
	assert_eq(door.titles._shade.color, Color.BLACK)
	await wait_until(func() -> bool: return not _is_inside(), CROSSING)
	assert_almost_eq(_hero.global_position, _front(SealedKeep.DOORSTEP), Vector3.ONE * 0.2)
	assert_eq(combat.waking_place(), combat.home, "outside, home")
	assert_true(door.give.is_used == false, "and he may go in again")
	Screenless.forgive(get_errors())


## O dono, 01/01: pela porta de luz "parece que ele só deu spawn, e não que teve uma magia que levou
## ele ali". A tela se enche de luz, e ele é refeito no degrau.
func test_the_door_of_light_takes_him_to_the_gate_by_magic() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")
	var door: KeepDoor = _castle.door
	var middle: Vector3

	# Aqui o castelo está sem o terreno do mundo, e ele cai de pé no degrau.
	add_child_autofree(_ground_at(_front(SealedKeep.DOORSTEP)))
	await _put_hero(_front(SealedKeep.DOORSTEP))
	door.give.use()
	await wait_until(_is_inside, CROSSING)
	middle = door.halls.portal_position()
	door.halls.portal.open(middle, false)
	door.halls.portal_open = true
	_hero.global_position = middle + Vector3.RIGHT * 4.0
	await wait_physics_frames(3)
	_hero.global_position = middle + Vector3.RIGHT
	await wait_physics_frames(3)
	assert_true(door.passage.is_running())
	assert_eq(door.titles._shade.color, LightPassage.GLARE)
	await wait_until(func() -> bool: return not _is_inside(), CROSSING)
	assert_eq(door.passage.step, LightPassage.Step.COMING)
	assert_false(combat.model.skeleton().visible, "ele não aparece de uma vez")
	await wait_until(func() -> bool: return not door.passage.is_running(), CROSSING)
	assert_false(door.passage.is_running())
	assert_true(combat.model.skeleton().visible)
	assert_true(_hero.is_input_enabled)
	assert_almost_eq(_hero.global_position, _front(SealedKeep.DOORSTEP), Vector3.ONE * 0.25)
	_hero.set_physics_process(false)
	door.halls.portal_open = false
	door.halls.portal.close()
	Screenless.forgive(get_errors())


## exits: a divisa e o quadrado do cômodo dela (KeepPlan.exits_of). Do outro lado não há cômodo, nem
## embaixo: de uma beira aberta se cai para outro pátio do castelo.
func _opens_outside(edge: Vector3i, exits: Dictionary[Vector3i, Vector3i]) -> bool:
	var plan: KeepPlan = _castle.keep.plan
	var cell: Vector3i = exits[edge]
	var column: Array = range(cell.y + 1).map(
		func(level: int) -> int:
			return plan.room_at(Vector3i(edge.x - cell.x, level, edge.z - cell.z))
	)

	return plan.open_edges.has(edge) and column.count(KeepPlan.NOBODY) == column.size()


## O ponto a metres do portão, do lado de fora.
func _front(metres: float) -> Vector3:
	return _castle.door.to_global(Vector3(0.0, 0.1, metres))


## Um piso com o topo na altura do pé de quem está em spot.
func _ground_at(spot: Vector3) -> StaticBody3D:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(8.0, 1.0, 8.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position = spot + Vector3.DOWN * 0.6

	return ground


func _is_inside() -> bool:
	return _castle.door.halls != null and _castle.door.halls.is_inside(_hero.global_position)


func _put_hero(at: Vector3) -> void:
	_hero.global_position = at
	await wait_physics_frames(4)


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _castle.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, WORLD)
	)


func test_death_on_a_second_visit_resets_the_fallen_and_wakes_on_the_real_step() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")
	var door := _castle.door
	var home := combat.home
	door._go_in()
	var band: HallGuards = door.halls.guards["Hall of oaths"]
	await wait_process_frames(8)
	var count := band.left()
	assert_gt(count, 0)
	band.band()[0].vitals.take_damage(9999.0)
	await wait_physics_frames(2)
	door._go_out()
	await wait_physics_frames(2)
	door._go_in()
	assert_eq(band.left(), count - 1)
	combat.vitals.take_damage(9999.0)
	await wait_seconds(PlayerCombat.RESPAWN_SECONDS + 0.4)
	assert_almost_eq(_hero.global_position, door.to_global(door._doorstep), Vector3.ONE * 0.2)
	assert_eq(combat.home, home)
	assert_eq(combat.keep_fallen.size(), 0)
	await wait_until(func() -> bool: return not PlayerCombat.is_fallen(_hero), 6.0)
	door._go_in()
	assert_eq(band.left(), count)
	door._go_out()
	Screenless.forgive(get_errors())
