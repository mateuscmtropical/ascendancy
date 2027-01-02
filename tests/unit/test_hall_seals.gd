extends GutTest
## O pedido do dono de 02/01 para a masmorra fechada: no primeiro salão as armaduras acordam de
## duas em duas, e a grade por onde o herói entrou cai atrás dele e só sobe com o salão limpo, sem
## nunca deixá-lo preso (queda, volta à partida salva, armadura que some).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_hall_seals_progress.cfg"
const WORLD: int = 1
const FIRST: String = "Hall of oaths"
const AT_ONCE: int = 2
const DEADLY: float = 9999.0
## Salão -> no corredor diante dele e já lá dentro, em (x, z) da planta.
const INTO: Dictionary[String, Array] = {
	"Hall of oaths": [Vector2(21.0, 12.0), Vector2(27.4, 12.0)],
	"Crypt": [Vector2(60.0, 37.0), Vector2(60.0, 43.4)],
	"Long gallery": [Vector2(77.0, 68.0), Vector2(83.4, 68.0)],
	"Star chamber": [Vector2(92.0, -1.0), Vector2(92.0, -7.4)],
}

var _halls: KeepHalls
var _hero: PlayerController
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = Vector3(300.0, -400.0, -120.0)
	_halls.doorstep = Vector3(300.0, 0.05, -117.4)
	_halls.take_in(_hero, null)
	_halls.let_in()
	await wait_physics_frames(2)


func after_each() -> void:
	_halls.free()
	_hero.free()


func after_all() -> void:
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_the_first_hall_wakes_two_by_two() -> void:
	var band: HallGuards = _halls.guards[FIRST]
	var posted: int = HallsDressing.guards_of(FIRST).size()

	assert_eq(posted, 6, "the same number of them")

	for round_index in ceili(float(posted) / AT_ONCE):
		# No meio do salão, diante de todas: quem espera a vez nem assim acorda.
		await _go_to(Vector2(46.0, 12.0))
		await wait_seconds(HallGuards.BREATH_SECONDS + Creature.NOTICE_SECONDS + 0.6)
		_wake_by_sight(band)
		assert_eq(_up(band).size(), AT_ONCE, "round %d" % round_index)
		assert_eq(band.left(), posted - AT_ONCE * round_index)
		_up(band).map(_fell_one)
		await wait_physics_frames(2)
		assert_eq(_up(band), [], "a breath before the next ones")

	assert_eq(band.left(), 0)
	Screenless.forgive(get_errors())


func test_only_one_of_a_pair_down_wakes_nobody() -> void:
	var band: HallGuards = _halls.guards[FIRST]

	await _go_to(Vector2(33.0, 12.0))
	await wait_physics_frames(10)
	_wake_by_sight(band)
	_fell_one(_up(band)[0])
	await wait_seconds(HallGuards.BREATH_SECONDS + 1.0)
	assert_eq(_up(band).size(), 1)
	Screenless.forgive(get_errors())


## Golpeada antes da hora, ela entra na luta, e só ela; e o golpe bateu no aço, mesmo pelas costas:
## ninguém bate primeiro de graça (itens 34, 36 e 37).
func test_the_one_he_strikes_does_not_wait() -> void:
	var band: HallGuards = _halls.guards[FIRST]

	await _go_to(Vector2(50.0, 12.0))
	await wait_physics_frames(10)

	var struck: Creature = band.band()[-1]
	var blow: Impact = Impact.new(
		struck.global_position + Vector3.UP * 0.9, struck.global_basis.z, 1.0, 60.0
	)

	assert_true(struck.tactics.is_waiting)
	assert_eq(struck.tactics.guard.hold_of(blow), ArmorGuard.Hold.STEEL)
	struck.take_world_impact(blow, _hero)
	await wait_physics_frames(4)
	assert_eq(struck.mood(), Creature.Mood.HUNT)
	assert_gt(struck.vitals.share(Vitals.Pool.HEALTH), 0.9, "the steel took it")
	assert_false(struck.tactics.is_waiting)
	assert_eq(band.band().filter(HallGuards._is_waiting).size(), 3)
	Screenless.forgive(get_errors())


func test_in_the_other_halls_nobody_waits() -> void:
	for title: String in INTO:
		if title == FIRST:
			continue

		await _go_to(INTO[title][0])
		await wait_process_frames(10)
		assert_gt(_halls.guards[title].band().size(), 0, title)
		assert_false(_halls.guards[title].band().any(HallGuards._is_waiting), title)
	Screenless.forgive(get_errors())


func test_every_hall_shuts_behind_him_and_opens_when_it_is_clear() -> void:
	for title: String in INTO:
		var gate: HallGate = _halls.seals.gates[title]
		var band: HallGuards = _halls.guards[title]
		var outside: Vector3 = _spot(INTO[title][0])
		var inside: Vector3 = _spot(INTO[title][1])

		await _go_to(INTO[title][0])
		assert_true(gate.is_open, "%s: open to who comes" % title)
		assert_true(_hit(outside, inside).is_empty(), "%s: nothing in the doorway" % title)

		# Um passo para dentro, ainda debaixo da grade: ela espera.
		await _go_to(INTO[title][0].lerp(INTO[title][1], 0.62))
		assert_eq(_halls.here(), title)
		assert_true(gate.is_open, "%s: never on top of him" % title)

		await _go_to(INTO[title][1])
		assert_false(gate.is_open, "%s: shut" % title)
		assert_false(_hit(outside, inside).is_empty(), "%s: and there is no way back" % title)
		assert_false(_is_touching(INTO[title][1]), "%s: and he is clear of it" % title)

		await wait_process_frames(10)
		_fell_all(band)
		await wait_seconds(HallGate.RISE_SECONDS + 0.8)
		assert_true(gate.is_open, "%s: clear" % title)
		assert_true(_halls.gates[title].is_open, "%s: and the way on" % title)
		assert_true(_hit(outside, inside).is_empty(), "%s: he can go back" % title)
	Screenless.forgive(get_errors())


func test_a_hall_already_clear_stays_open() -> void:
	var gate: HallGate = _halls.seals.gates[FIRST]

	await _go_to(INTO[FIRST][1])
	await wait_process_frames(10)
	_fell_all(_halls.guards[FIRST])
	await wait_physics_frames(3)
	await _go_to(INTO[FIRST][0])
	await _go_to(INTO[FIRST][1])
	assert_true(gate.is_open)
	Screenless.forgive(get_errors())


## Ele cai trancado com elas, acorda lá fora, e entra de novo até o salão.
func test_a_hero_who_falls_inside_finds_the_gate_open_again() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")
	var gate: HallGate = _halls.seals.gates[FIRST]

	await _go_to(INTO[FIRST][1])
	assert_false(gate.is_open)
	combat.vitals.take_damage(DEADLY)
	await wait_seconds(PlayerCombat.RESPAWN_SECONDS + 0.4)
	assert_false(_halls.is_inside(_hero.global_position), "he wakes outside")
	assert_true(gate.is_open, "and nothing is shut with nobody in it")
	await wait_until(func() -> bool: return not PlayerCombat.is_fallen(_hero), 6.0)

	_halls.let_in()
	await _go_to(INTO[FIRST][0])
	assert_true(_hit(_spot(INTO[FIRST][0]), _spot(INTO[FIRST][1])).is_empty())
	await _go_to(INTO[FIRST][1])
	assert_false(gate.is_open, "and it shuts again")
	assert_eq(_halls.guards[FIRST].left(), HallsDressing.guards_of(FIRST).size())
	Screenless.forgive(get_errors())


## Saiu do jogo no meio da luta: o salvo guarda quem caiu e o põe no degrau de fora.
func test_a_game_loaded_from_the_middle_of_a_fight_is_not_locked() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")
	var listed: Array = HallsDressing.guards_of(FIRST)
	var band: HallGuards = _halls.guards[FIRST]

	await _go_to(INTO[FIRST][1])
	assert_eq(combat.waking_place().origin, _halls.doorstep, "what is saved is the doorstep")
	_halls.free()
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = Vector3(300.0, -400.0, -120.0)
	_halls.doorstep = Vector3(300.0, 0.05, -117.4)
	combat.keep_fallen = {HallGuards._post_key(listed[0]): true}
	_halls.take_in(_hero, null)
	_halls.let_in()
	band = _halls.guards[FIRST]
	await _go_to(INTO[FIRST][0])
	assert_true(_halls.seals.gates[FIRST].is_open)
	assert_eq(band.left(), listed.size() - 1)
	await _go_to(INTO[FIRST][1])
	assert_false(_halls.seals.gates[FIRST].is_open)
	await wait_process_frames(10)
	assert_eq(_up(band).size(), AT_ONCE, "still two at a time")
	_fell_all(band)
	await wait_physics_frames(3)
	assert_true(_halls.seals.gates[FIRST].is_open)
	Screenless.forgive(get_errors())


func test_an_armor_that_vanishes_does_not_keep_him_locked() -> void:
	await _go_to(INTO["Crypt"][1])
	await wait_process_frames(10)
	assert_false(_halls.seals.gates["Crypt"].is_open)

	for guard: Creature in _halls.guards["Crypt"].band().duplicate():
		guard.free()

	await wait_physics_frames(3)
	assert_true(_halls.seals.gates["Crypt"].is_open)
	assert_true(_halls.gates["Crypt"].is_open)
	Screenless.forgive(get_errors())


## As de pé ou que já podem acordar.
func _up(band: HallGuards) -> Array:
	return band.band().filter(HallGuards._is_up)


## O susto de quem vê o herói na frente dela, para quantas puderem vê-lo.
func _wake_by_sight(band: HallGuards) -> void:
	for guard: Creature in band.band():
		if guard.mood() == Creature.Mood.WANDER and guard.tactics.is_waiting:
			_hero.global_position = guard.global_position + guard.global_basis.z * 2.0
			CreatureRoam.wander(0.016, guard)
			assert_eq(guard.mood(), Creature.Mood.WANDER, "it waits with him before its eyes")
			assert_false(CreatureRoam.hears(guard, guard), "and hears no call")


func _fell_one(guard: Creature) -> void:
	guard.vitals.take_damage(DEADLY)


func _fell_all(band: HallGuards) -> void:
	band.band().duplicate().map(_fell_one)


func _go_to(at: Vector2) -> void:
	_hero.global_position = _spot(at) + Vector3.DOWN * 0.95
	(_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals.refill()
	await wait_physics_frames(3)


func _spot(at: Vector2) -> Vector3:
	return _halls.to_global(Vector3(at.x, HallsGround.height_at(at.x, at.y) + 1.0, at.y))


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _halls.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, WORLD, [_hero.get_rid()])
	)


func _is_touching(at: Vector2) -> bool:
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

	body.radius = 0.42
	body.height = 1.5
	query.shape = body
	query.collision_mask = WORLD
	query.exclude = [_hero.get_rid()]
	query.transform = Transform3D(Basis(), _spot(at) + Vector3.UP * 0.3)

	return not _halls.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
