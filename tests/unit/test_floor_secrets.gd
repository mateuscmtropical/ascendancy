extends GutTest
## Os segredos pequenos do andar 1: a rima das quatro paradas e a porta no casco da Old Barrow, o
## espantalho a mais de Westfold e os cavaleiros de costas para o castelo.

const LEDGER: String = "user://test_floor_secrets.cfg"
const CASTLE: Vector2 = Vector2(-4000.0, 4200.0)

static var _terrain: WildsTerrain

var _kept_path: String


func before_all() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = LEDGER
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func after_all() -> void:
	BossLedger.path = _kept_path


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LEDGER))


func _rhyme() -> BarrowRhyme:
	var rhyme: BarrowRhyme = autofree(BarrowRhyme.new())

	for halt in BarrowRhyme.LINES.size():
		rhyme.add_to(autofree(Node3D.new()), halt)

	return rhyme


func test_once_a_week_goblins_come_to_glasshavens_gate_and_stop_at_the_stakes() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var dry: Callable = func(_x: float, _z: float) -> bool: return false
	var flat: Callable = func(_x: float, _z: float) -> float: return 0.0
	var siege: HavenSiege = add_child_autofree(HavenSiege.new(Vector3.ZERO, flat, dry, null, hero))
	var night: int = HavenSiege.WEEK + HavenSiege.DAY_OF_WEEK

	siege.follow(night + 1, 0.6)
	assert_false(siege.is_barred, "any other night the gate is open")
	siege.follow(night, 0.3)
	assert_false(siege.is_barred, "not by day")
	siege.follow(night, 0.5)
	assert_true(siege.is_barred, "at dusk they bar it")
	assert_false(siege.is_fighting)
	siege.follow(night, 0.6)
	assert_eq(siege.foes.size(), HavenSiege.WAVES[0].size())

	for foe in siege.foes:
		assert_gt(foe.pen.position.y, 7.9, "outside the stakes")

	await wait_physics_frames(480)

	for foe in siege.foes:
		assert_lt(foe.global_position.z, HavenSiege.GATHERS_AT + 12.0, "they came to the gate")

	watch_signals(siege)

	for _round in 40:
		for foe: Creature in siege.foes.duplicate():
			siege.foes.erase(foe)
			foe.queue_free()

		siege.follow(night, 0.6)

	assert_signal_emit_count(siege, "won", 1)
	assert_true(siege.is_barred, "the stakes stay till morning")
	siege.follow(night + 1, 0.05)
	assert_false(siege.is_barred)


func test_the_goblin_spared_on_three_nights_works_for_the_peddler() -> void:
	var goblin: BarrowStowaway = add_child_autofree(BarrowStowaway.new())

	goblin.follow(false, 0)
	assert_false(goblin.is_here, "by day there is nobody behind the barrel")

	for night in BarrowStowaway.SPARES:
		goblin.follow(true, night)
		assert_true(goblin.is_here, "night %d" % night)
		goblin.spare()
		goblin.spare()
		assert_eq(goblin.times, night + 1, "once a night")
		goblin.follow(false, night + 1)

	goblin.follow(false, BarrowStowaway.SPARES)
	assert_true(goblin.is_helper)
	assert_true(goblin.is_here, "by day too")
	assert_almost_eq(goblin.position, BarrowStowaway.WORKS_AT, Vector3.ONE * 0.01)

	var later: BarrowStowaway = add_child_autofree(BarrowStowaway.new())

	assert_true(later.is_helper, "he still works there when the game opens again")


func test_the_goblin_that_is_struck_runs_and_forgets_the_kindness() -> void:
	var goblin: BarrowStowaway = add_child_autofree(BarrowStowaway.new())

	goblin.follow(true, 0)
	goblin.spare()
	goblin.follow(false, 1)
	goblin.follow(true, 1)
	watch_signals(goblin)
	goblin.take_world_impact(Impact.new(goblin.global_position, Vector3.FORWARD, 40.0, 2.0), goblin)
	assert_signal_emitted(goblin, "bolted")
	assert_eq(goblin.times, 0)
	await wait_seconds(BarrowStowaway.FLEE_SECONDS + 0.4)
	goblin.follow(true, 1)
	assert_false(goblin.is_here, "not again tonight")
	goblin.follow(true, 2)
	assert_true(goblin.is_here, "hunger brings him back")


func test_the_sleeper_wakes_for_good_once_the_floor_boss_falls() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var sleeper: LakeSleeper = add_child_autofree(LakeSleeper.new(hero))

	hero.position = Vector3(0.0, 0.0, 300.0)
	sleeper._process(5.0)
	assert_false(sleeper.is_awake, "the anchor still holds")
	assert_almost_eq(sleeper.head.position, Vector3.ZERO, Vector3.ONE * 0.01)
	BossLedger.record(LakeSleeper.JAILER)
	watch_signals(sleeper)
	sleeper._process(5.0)
	assert_signal_emitted(sleeper, "rose")

	var later: LakeSleeper = add_child_autofree(LakeSleeper.new(hero))

	assert_true(later.is_awake)
	assert_almost_eq(later.head.position.y, LakeSleeper.RISEN.y, 0.1)
	_check_neck(later)
	BossLedger.forget(LakeSleeper.JAILER)
	assert_false((autofree(LakeSleeper.new(hero)) as LakeSleeper).is_awake, "the boss is back")


## Erguida, os anéis do pescoço vão da nuca à ilha sem se soltar um do outro.
func _check_neck(sleeper: LakeSleeper) -> void:
	var band: MeshInstance3D = sleeper.rings[0].find_children("*", "MeshInstance3D", true, false)[0]
	var long: float = band.get_aabb().size.z
	var last: Vector3 = sleeper.head.position

	for ring in sleeper.rings:
		assert_lt(ring.position.distance_to(last), long, "band length %.2f" % long)
		last = ring.position


func test_the_rhyme_is_learnt_only_in_order() -> void:
	var rhyme: BarrowRhyme = _rhyme()

	for halt: int in [0, 1, 3]:
		rhyme.stones[halt].read.emit()

	assert_eq(rhyme.read_so_far(), 0, "pulou uma: recomeça")
	assert_false(rhyme.is_learnt)

	for halt in 4:
		rhyme.stones[halt].read.emit()

	assert_true(rhyme.is_learnt)
	assert_true(BarrowRhyme.was_learnt(), "fica no arquivo")


func test_the_door_opens_to_who_knows_and_only_while_she_sleeps() -> void:
	var rhyme: BarrowRhyme = _rhyme()
	var door: BarrowDoor = BarrowDoor.new(rhyme)

	add_child_autofree(door)
	door.is_asleep = true
	door.knock()
	assert_false(door.is_open, "sem a rima, não")
	rhyme.is_learnt = true
	door.is_asleep = false
	door.knock()
	assert_false(door.is_open, "acordada, não")
	door.is_asleep = true
	door.give.used.emit()
	assert_true(door.is_open)
	assert_eq(door.chest.process_mode, Node.PROCESS_MODE_INHERIT)
	door.is_asleep = false
	assert_false(door.is_open, "ela acorda e a laje volta")
	assert_false(door.give.is_used, "dá para bater de novo")


## Em duas voltas ela passa pelo menos uma noite deitada em parada.
func test_she_does_sleep_at_a_halt_at_night() -> void:
	var trails: WildsTrails = _terrain.clearing.trails
	var barrow: OldBarrow = autofree(OldBarrow.new(trails, 1440.0))
	var asleep: int = 0

	for second in int(barrow.timetable.lap_seconds):
		var moment: BarrowTimetable.Moment = barrow.timetable.moment_at(second)
		var is_night: bool = not SkyClock.is_daytime(fposmod(second / 1440.0 + 0.2, 1.0))

		asleep += int(moment.halt >= 0 and moment.sit >= 1.0 and is_night)

	assert_gt(asleep, 40, "segundos de porta aberta por volta")


func test_the_stray_wakes_at_night_and_camps_there_afterwards() -> void:
	var stray: StrayScarecrow = StrayScarecrow.new(_terrain.height_at, null, null)

	add_child_autofree(stray)
	assert_false(ThresherField.posts().has(ThresherField.spare_post()), "não é bicho")
	assert_almost_eq(stray.position.y, _terrain.height_at(stray.position.x, stray.position.z), 0.01)
	assert_not_null(stray.dummy)
	stray.listen()
	assert_true(stray.is_free)
	assert_not_null(stray.traveller)

	for spot: Vector2 in [StrayScarecrow.FIRE_AT, StrayScarecrow.LOG_AT, StrayScarecrow.BED_AT]:
		var there: Vector3 = stray.to_global(Vector3(spot.x, 0.0, spot.y))

		assert_eq(WestfoldSite.wheat_share(there.x, there.z), 0.0, "o fogo não fica no trigo")

	var again: StrayScarecrow = StrayScarecrow.new(_terrain.height_at, null, null)

	add_child_autofree(again)
	assert_true(again.is_free)
	assert_null(again.dummy)
	assert_not_null(again.traveller, "acampado ao lado da cruz")


func test_the_knights_turn_their_backs_to_the_castle_but_one() -> void:
	var trails: WildsTrails = _terrain.clearing.trails
	var row: OathRow = OathRow.new(_terrain.height_at, null, null)
	var backs: int = 0

	add_child_autofree(row)
	assert_eq(row.knights.size(), OathRow.KNIGHTS.size())

	for knight in row.knights:
		var here: Vector2 = Vector2(knight.global_position.x, knight.global_position.z)
		var looks: Vector2 = Vector2(knight.global_basis.z.x, knight.global_basis.z.z)

		backs += int(looks.dot(here.direction_to(CASTLE)) < 0.0)
		assert_false(trails.is_on_trail(here.x, here.y, 1.0), "fora da pista: %s" % here)
		assert_true(OathRow.is_kept(here.x, here.y, 0.0))
		assert_almost_eq(knight.global_position.y, _terrain.height_at(here.x, here.y), 0.01)

	assert_eq(backs, OathRow.KNIGHTS.size() - 1, "só um olha para trás")
	assert_eq(row.stones.size(), OathRow.WORDS.size())


## O carreteiro que pede The Toll fica fora da porta de Eastwater, no chão e fora da pista.
func test_the_carter_waits_outside_the_gate() -> void:
	var place: WildsPlace = EastwaterWell.place_among(_terrain.clearing.pads.places)
	var carter: StuckCarter = StuckCarter.new(place, _terrain.height_at, null)
	var here: Vector3

	add_child_autofree(carter)
	here = carter.person.position
	assert_eq(carter.person.name, &"Carter")
	assert_almost_eq(here.y, _terrain.height_at(here.x, here.z), 0.01)
	assert_gt(Vector2(here.x, here.z).distance_to(place.center), 60.0)


## Chove, a sarjeta de Glasshaven enche; para, e ela seca devagar.
func test_the_gutters_run_with_the_rain() -> void:
	var gutters: RainGutters = RainGutters.new()

	add_child_autofree(gutters)
	gutters.set_process(false)
	assert_false(gutters.visible)
	gutters.run(1.0, RainGutters.FILLS)
	assert_true(gutters.visible)
	assert_almost_eq(gutters.fullness, 1.0, 0.001)
	gutters.run(0.0, RainGutters.DRIES * 0.5)
	assert_almost_eq(gutters.fullness, 0.5, 0.001)
	gutters.run(0.0, RainGutters.DRIES)
	assert_false(gutters.visible)

	for side in RainGutters.SIDES:
		for index in side.size() - 1:
			assert_lte(side[index + 1].y, side[index].y + 0.05, "a água só desce")
