extends GutTest
## A masmorra fechada das armaduras vivas (KeepHalls, HallsPlan): peças que existem, salões sem
## buraco, o caminho inteiro andável da porta ao trono e de volta pelo atalho, as grades que só
## sobem quando as armaduras caem, Aldric sentado até a porta dele, e quem cai lá dentro acordando
## no degrau de fora.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_keep_halls_progress.cfg"
const WORLD: int = 1
const EYES: float = 1.6
## O caminho do herói, em (x, z) da planta: da porta de fora aos quatro salões, ao trono e de volta
## pela grade da entrada.
const WAY: Array[Vector2] = [
	Vector2(0.0, 13.6),
	Vector2(0.0, 12.0),
	Vector2(24.0, 12.0),
	Vector2(48.0, 14.0),
	Vector2(52.0, 20.0),
	Vector2(57.0, 20.5),
	Vector2(60.0, 23.0),
	Vector2(60.0, 60.0),
	Vector2(66.0, 68.0),
	Vector2(83.0, 67.0),
	Vector2(83.0, 48.0),
	Vector2(83.5, 41.5),
	Vector2(91.5, 42.0),
	Vector2(92.0, 28.0),
	Vector2(92.0, -10.0),
	Vector2(82.0, -11.0),
	Vector2(66.0, -12.0),
	Vector2(60.0, -20.0),
	Vector2(16.0, -20.0),
	Vector2(4.5, -12.5),
	Vector2(3.2, -8.6),
	Vector2(0.2, -7.6),
	Vector2(0.0, -4.0),
	Vector2(0.0, 9.0),
]
const STRIDE: float = 0.5
## Para quantos lados se olha de dentro de cada cômodo.
const LOOKS: int = 400
## Fora da emenda entre duas lajes, onde um raio sem grossura passa.
const OFF_THE_SEAM: Vector2 = Vector2(0.013, 0.017)
## Quanto para dentro da parede se olha o piso das portas.
const IN_THE_WALL: float = 0.3
## O encosto e os braços do trono ficam a menos disto (m) de quem senta nele.
const THRONE_WIDE: float = 2.2

var _halls: KeepHalls
var _hero: PlayerController
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = Vector3(300.0, -400.0, -120.0)
	_halls.doorstep = Vector3(300, 0.05, -117.4)
	_halls.take_in(_hero, null)
	await wait_physics_frames(2)


func after_all() -> void:
	_halls.free()
	_hero.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_every_piece_is_in_a_kit() -> void:
	var kit: DungeonKit = DungeonKit.of_all(KeepHalls.KITS)
	var unknown: Array = []

	for title in HallsPlan.ROOMS:
		var pieces: Array = HallsPlan.pieces_of(title) + HallsDressing.pieces_of(title)

		unknown.append_array(
			pieces.filter(func(one: Array) -> bool: return not kit.has_piece(one[0]))
		)

	assert_eq(unknown, [])


## Vidro, pedra da abóbada e o resto têm material: o que falta sai magenta.
func test_every_surface_of_the_kit_has_a_material() -> void:
	var kit: DungeonKit = DungeonKit.of(HallsPlan.KIT)
	var glass: Mesh = kit.mesh_of("halls_side_window_24")
	var shaders: Array = range(glass.get_surface_count()).map(_shader_of.bind(glass))

	assert_has(shaders, DungeonSurfaces.GLASS_SHADER)
	assert_true(DungeonSurfaces.STONES.has("vault"))


## De dentro de cada cômodo, para onde se olhe há pedra: ninguém cai nem vê o vazio.
func test_no_room_has_a_hole() -> void:
	var leaks: Array = []

	for title in HallsPlan.ROOMS:
		var area: Rect2 = HallsPlan.ROOMS[title]["area"]
		# Longe do que estiver no meio (a esfera, o pilar).
		var eye: Vector3 = _spot(area.get_center() + Vector2(2.4, 1.4), EYES)
		var open: Array = range(LOOKS).map(_spread_way).filter(_is_open.bind(eye))

		leaks.append_array(open.map(func(way: Vector3) -> Array: return [title, way]))

	assert_eq(leaks, [])


## A porta de fora não tem corredor atrás: faltava laje no vão dela, e por baixo via-se o céu.
func test_every_doorway_has_a_floor() -> void:
	var doorways: Array = []
	var tiles: Array = []

	for title in HallsPlan.ROOMS:
		tiles.append_array(HallsPlan.pieces_of(title).filter(_is_tile))

		if not HallsPlan.ROOMS[title].has("walls"):
			doorways.append_array(_doorways(title))

	assert_gt(doorways.size(), 10)
	assert_eq(
		doorways.filter(func(at: Vector3) -> bool: return not tiles.any(_covers.bind(at))), []
	)


func test_the_sum_of_the_floor_is_the_stone_underfoot() -> void:
	var wrong: Array = []
	var bars: Array = _halls.gates.values().map(
		func(gate: HallGate) -> RID: return gate.find_child("Bars", true, false).get_rid()
	)

	for spot in _steps():
		var from: Vector3 = _spot(spot, 1.2)
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * 3.0, WORLD, bars
		)
		var hit: Dictionary = _space().intersect_ray(ray)

		if hit.is_empty() or absf(hit["position"].y - _spot(spot, 0.0).y) > 0.3:
			wrong.append(spot)

	assert_eq(wrong, [])


func test_the_whole_way_is_open_once_the_gates_are_up() -> void:
	var blocked: Array = []
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

	capsule.radius = 0.42
	capsule.height = 1.5
	query.shape = capsule
	query.collision_mask = WORLD
	_halls.gates.values().map(func(gate: HallGate) -> void: gate.open())
	_halls.short_cut.open()
	await wait_physics_frames(
		ceili((HallGate.RISE_SECONDS + 1.0) * Engine.physics_ticks_per_second)
	)

	for spot in _steps():
		query.transform = Transform3D(Basis(), _spot(spot, 0.5 + capsule.height * 0.5))

		if not _space().intersect_shape(query, 1).is_empty():
			blocked.append(spot)

	assert_eq(blocked, [])
	_halls.restore()
	await wait_physics_frames(2)
	assert_true(
		_halls.gates.values().all(func(gate: HallGate) -> bool: return gate.height() < 0.01),
		"shut again"
	)


## Cada grade fecha o vão dela, e pela da entrada se vê o trono.
func test_every_gate_shuts_its_door_and_the_throne_shows_through_the_short_one() -> void:
	_halls.restore()
	await wait_physics_frames(2)

	for listed in HallsDressing.GATES:
		var gate: HallGate = _halls.gates[listed[0]]
		var across: Vector3 = gate.global_basis.z * 1.5
		var middle: Vector3 = gate.global_position + Vector3.UP * EYES

		assert_false(_hit(middle - across, middle + across).is_empty(), listed[0])

	var stone: Vector3 = _halls.to_global(HallsDressing.WORDS[0][1] + Vector3(0.0, 1.6, 0.9))
	var seat: Vector3 = _halls.to_global(HallsDressing.THRONE + Vector3(0.6, 1.6, 0.0))
	var bars: Vector3 = _halls.to_global(HallsDressing.SHORT_CUT)
	var way: Vector3 = seat - stone
	var at_the_bars: Vector3 = stone + way * (bars.z + 0.3 - stone.z) / way.z
	var past_them: Vector3 = stone + way * (bars.z - 0.3 - stone.z) / way.z
	var seen: Dictionary = _hit(past_them, seat)

	assert_eq(_hit(stone, at_the_bars), {}, "nothing but the bars between them")
	assert_lt((seen.get("position", seat) as Vector3).distance_to(seat), THRONE_WIDE, "the throne")


func test_each_hall_has_its_guards_and_the_gate_rises_when_they_fall() -> void:
	var title: String = "Hall of oaths"
	var band: HallGuards = _halls.guards[title]
	var posted: int = HallsDressing.guards_of(title).size()

	_halls.let_in()
	await wait_process_frames(8)
	assert_eq(band.left(), posted)

	_go_to(Vector2(30.0, 12.0))
	await wait_process_frames(8)
	assert_eq(band.band().size(), posted)
	assert_false(_halls.gates[title].is_open)

	for guard: Creature in band.band().duplicate():
		assert_eq(guard.tactics.role, ArmorTactics.WARRIOR)
		guard.vitals.take_damage(9999.0)

	await wait_physics_frames(2)
	assert_eq(band.left(), 0)
	_hero.global_position = Vector3.ZERO
	_halls._physics_process(0.0)
	_halls.let_in()
	assert_eq(band.left(), 0)
	assert_eq(_halls._combat().keep_fallen.size(), posted)
	assert_true(_halls.gates[title].is_open)
	_halls._muster()
	assert_eq(band.left(), 0)
	assert_true(_halls.gates[title].is_open)
	assert_false(_halls.gates["Crypt"].is_open)

	_halls.restore()
	assert_eq(band.left(), posted, "back at their posts")
	assert_false(_halls.gates[title].is_open)


func test_the_four_classes_are_on_the_way() -> void:
	var roles: Array = HallsDressing.GUARDS.map(func(one: Array) -> String: return one[1])

	for role in LivingArmorModel.MAIN_BY_ROLE:
		assert_gt(roles.count(role), 1, role)

	for listed in HallsDressing.GUARDS:
		var spot: Vector2 = listed[3]

		assert_true(HallsDressing.post_of(listed[0], listed[1]).has_point(spot), str(listed))
		assert_eq(HallsPlan.room_at(Vector3(spot.x, 0.0, spot.y)), listed[0])


## As joias do castelo aberto ficaram sem baú quando ele fechou: estão nos daqui, e se chega a eles.
func test_the_chests_hold_the_jewels_of_the_keep_and_can_be_reached() -> void:
	var held: Array = _halls.chests.map(func(one: DungeonChest) -> Array: return one.loot.keys())
	var feet: CapsuleShape3D = CapsuleShape3D.new()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

	feet.radius = 0.42
	feet.height = 1.5
	query.shape = feet
	query.collision_mask = WORLD
	assert_eq(held.size(), 1)
	for weapon: StringName in [&"clava", &"adaga"]:
		assert_has(held[0], weapon)
		assert_between(int(ItemCatalog.info(weapon)["rarity"]), 1, 2)

	for jewel: StringName in DungeonKeep.JEWEL_BY_ROOM.values():
		assert_true(held.any(func(loot: Array) -> bool: return jewel in loot), jewel)

	for chest in _halls.chests:
		var before: Vector3 = chest.to_global(Vector3(0.0, 1.3, 1.5))

		query.transform = Transform3D(Basis(), before)
		assert_eq(_space().intersect_shape(query, 1), [], chest.key)
		assert_false(_hit(before, before + Vector3.DOWN * 1.6).is_empty(), "floor before it")
		assert_lt(before.distance_to(chest.switch.global_position), DungeonChest.REACH + 1.3)


func test_only_what_the_hero_can_see_is_drawn() -> void:
	_halls.let_in()
	assert_eq(_halls.here(), "Threshold")
	assert_true(_halls.rooms["Throne hall"].visible, "through the bars")
	assert_false(_halls.rooms["Star chamber"].visible)
	assert_true(_halls.fight.visible)

	_go_to(Vector2(60.0, 60.0))
	assert_eq(_halls.here(), "Crypt")
	assert_false(_halls.rooms["Throne hall"].visible)
	assert_false(_halls.fight.visible)

	_hero.global_position = Vector3.ZERO
	_halls._physics_process(0.0)
	assert_eq(_halls.here(), "")
	assert_false(_halls.rooms["Crypt"].visible)


func test_aldric_waits_on_the_throne_and_the_fight_starts_at_his_door() -> void:
	var fight: BossFight = _halls.fight
	var throne: Vector3 = _halls.to_global(HallsDressing.THRONE)

	_halls.let_in()
	await wait_physics_frames(6)
	assert_almost_eq(
		fight.boss.global_position.distance_to(throne),
		KeepDungeon.SEAT.length(),
		0.1,
		"on the throne"
	)
	assert_gt(fight.boss.global_basis.z.x, 0.99, "facing the door")
	assert_eq(fight.room.doors.size(), 2)
	assert_false(fight.is_fighting())
	assert_false(_halls.short_cut.is_open)

	_go_to(Vector2(40.5, -20.0))
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())
	assert_true(_halls.short_cut.is_open, "the way back from the fire is short now")

	_halls.let_in()
	await wait_physics_frames(6)
	assert_false(fight.is_fighting())


func test_a_fall_inside_wakes_outside_the_door_and_outside_at_home() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")

	_go_to(Vector2(60.0, 60.0))
	assert_eq(combat.waking_place().origin, _halls.doorstep)
	assert_string_contains(combat.woke_line(), PlayerCombat.WOKE_AT_KEEP)

	_hero.global_position = Vector3.ZERO
	assert_eq(combat.waking_place(), combat.home)
	assert_does_not_have([combat.woke_line()], PlayerCombat.WOKE_AT_KEEP)


## Com a espada na bainha, o primeiro toque no ataque seria um soco.
func test_the_hero_steps_in_with_his_weapon_in_hand() -> void:
	var hands: WeaponHands = _hero.get_node(^"WeaponHands")
	var bag: Inventory = _hero.get_node(^"Inventory")

	bag.add_item(KeepVisit.WEAPON, 1)
	bag.equip(KeepVisit.WEAPON)
	hands.set_armed(false)
	_halls.let_in()
	assert_true(hands.is_armed())


## A explosão procurava o chão do alto e a câmera de mira ia parar em cima do telhado: em cada
## salão o alvo fica no piso dele e a vista, debaixo da abóbada, sem nada entre os dois.
func test_the_explosion_and_its_aiming_view_fit_in_every_hall() -> void:
	var spell: ExplosionSpell = _hero.get_node(^"ExplosionSpell")
	var fireball: FireballSpell = _hero.get_node(^"FireballSpell")
	var drone: AimDrone = _hero.get_node(^"AimDrone")

	for title: String in KeepHalls.NAME_BY_ROOM.keys() + [KeepHalls.ARENA_ROOM]:
		var middle: Vector2 = (HallsPlan.ROOMS[title]["area"] as Rect2).get_center()
		var target: Vector3
		var eye: Vector3

		_go_to(middle + Vector2(3.0, 5.0))
		await wait_physics_frames(2)
		spell.begin_charge()
		target = spell.target_now()
		eye = drone.view_of(target).origin
		spell.cancel()

		assert_eq(HallsPlan.room_at(_halls.to_local(target)), title)
		assert_almost_eq(target.y, _halls.ground_at(target.x, target.z), 0.2, title)
		assert_true(spell.room.has_point(eye), "%s: the view stays in" % title)
		assert_gt(eye.y - target.y, 6.0, "%s: and looks from above" % title)
		assert_true(_sees(eye, target + Vector3.UP), "%s: and nothing hides the spot" % title)
		assert_true(fireball.is_indoors, "%s: its smoke is that of a hall" % title)

	_hero.global_position = Vector3.ZERO
	await wait_physics_frames(2)
	assert_false(spell.is_indoors(), "out of the keep the whole sky is back")
	assert_false(fireball.is_indoors)


func _sees(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, WORLD)

	return _halls.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


static func _shader_of(surface: int, mesh: Mesh) -> Shader:
	return (mesh.surface_get_material(surface) as ShaderMaterial).shader


## O caminho inteiro, de passo em passo.
func _steps() -> Array:
	var found: Array = []

	for index in WAY.size() - 1:
		var count: int = ceili(WAY[index].distance_to(WAY[index + 1]) / STRIDE)

		found.append_array(range(count).map(_step_at.bind(count, WAY[index], WAY[index + 1])))

	return found


static func _step_at(step: int, count: int, from: Vector2, to: Vector2) -> Vector2:
	return from.lerp(to, float(step) / count) + OFF_THE_SEAM


## Um ponto do piso em cada porta do salão, já dentro da grossura da parede.
func _doorways(title: String) -> Array:
	var room: Dictionary = HallsPlan.ROOMS[title]
	var found: Array = []

	for side in HallsPlan.SIDES:
		found.append_array(
			HallsPlan._door_spots(room, side).map(_inside_wall.bind(side, room["level"]))
		)

	return found


static func _inside_wall(door: Vector2, side: String, level: float) -> Vector3:
	var at: Vector2 = door + HallsPlan.SIDES[side] * IN_THE_WALL
	var height: float = HallsGround.height_at(at.x, at.y)

	return Vector3(at.x, level if is_nan(height) else height, at.y)


static func _is_tile(piece: Array) -> bool:
	return piece[0] in HallsPlan.FLOORS


static func _covers(tile: Array, at: Vector3) -> bool:
	var away: Vector3 = (at - (tile[1] as Transform3D).origin).abs()

	return maxf(away.x, away.z) <= HallsPlan.TILE * 0.5 and away.y < 0.1


func _is_open(way: Vector3, eye: Vector3) -> bool:
	return _hit(eye, eye + way * 130.0).is_empty()


## O ponto da planta no mundo, lift metros acima do piso de lá.
func _spot(at: Vector2, lift: float) -> Vector3:
	return _halls.to_global(Vector3(at.x, HallsGround.height_at(at.x, at.y) + lift, at.y))


func _go_to(at: Vector2) -> void:
	_hero.global_position = _spot(at, 0.05)
	_halls._physics_process(0.0)


## A direção número index de um leque que cobre a esfera inteira.
static func _spread_way(index: int) -> Vector3:
	var rise: float = 1.0 - 2.0 * (index + 0.5) / LOOKS
	var turn: float = index * 2.39996

	return Vector3(cos(turn), 0.0, sin(turn)) * sqrt(1.0 - rise * rise) + Vector3.UP * rise


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD))


func _space() -> PhysicsDirectSpaceState3D:
	return _halls.get_world_3d().direct_space_state


func test_return_portal_waits_for_victory_then_for_a_new_crossing() -> void:
	var at := _halls.portal_position()
	_hero.global_position = at
	watch_signals(_halls)
	_halls._physics_process(0.0)
	assert_signal_not_emitted(_halls, "wants_out")
	_halls.fight.won.emit()
	assert_signal_emitted_with_parameters(_halls, "portal_opened", [at])
	_halls._physics_process(0.0)
	assert_signal_not_emitted(_halls, "wants_out")
	_cross_the_portal(at)
	assert_signal_not_emitted(_halls, "wants_out", "a porta ainda não se abriu: é a festa")
	_halls.portal.open(at, false)
	_cross_the_portal(at)
	_halls._physics_process(0.0)
	assert_signal_emit_count(_halls, "wants_out", 1)
	assert_true(_halls._reset_on_entry)
	_halls.let_in()
	assert_false(_halls._reset_on_entry)


## Sai de cima dele e volta.
func _cross_the_portal(at: Vector3) -> void:
	_hero.global_position = at + Vector3.RIGHT * 3.0
	_halls._physics_process(0.0)
	_hero.global_position = at
	_halls._physics_process(0.0)
