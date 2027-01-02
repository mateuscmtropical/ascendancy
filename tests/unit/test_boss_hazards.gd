extends GutTest
## Boss attacks keep their windup and hazards without the filling circles under the hero.

const STEP: float = 1.0 / 60.0

var _arena: Node3D
var _boss: Boss
var _hazards: BossHazards


func before_each() -> void:
	_arena = Node3D.new()
	add_child_autofree(_arena)
	_hazards = BossHazards.new()
	_arena.add_child(_hazards)
	_hazards.set_physics_process(false)


func test_the_blow_releases_its_hazards_without_drawing_the_target(
	attack: Array = use_parameters(
		[
			[&"mini_south", &"keg_toss", 1.1, "PowderKeg", 1],
			[&"mini_east", &"powder_throw", 1.1, "PowderKeg", 1],
			[&"mini_south", &"cave_in", 1.3, "RockFall", 6],
			[&"mini_north", &"rime_breath", 1.1, "IceSpike", 7],
		]
	)
) -> void:
	_prepare(attack[0])
	_boss._start_move(attack[1])
	assert_gt(_boss.seconds_to_strike(), 0.0)
	assert_eq(_boss._boss_body()._performed, _boss._clip)
	_advance(attack[2])
	var thrown: Array = _hazards.find_children("*", attack[3], false, false)

	assert_eq(thrown.size(), attack[4])
	assert_eq(_rings(), 0)
	if attack[3] == "PowderKeg":
		var keg: PowderKeg = thrown[0]

		assert_null(keg._solid, "a thrown keg needs no detached collision body")
		assert_eq(keg.state, PowderKeg.State.FLYING)
		assert_true(keg._spark.visible)
		keg._physics_process(PowderKeg.FLIGHT_SECONDS + STEP)
		assert_eq(keg.state, PowderKeg.State.LIT)
		keg.light(PowderKeg.CHAIN_FUSE_SECONDS)
		assert_eq(_rings(), 0)


func test_mire_spits_once_per_heave_before_he_can_chain(
	phase: int = use_parameters([1, 2])
) -> void:
	var heaves: Array[float] = [1.05, 1.21, 1.37]
	var fired: int = 0

	_prepare(&"boss_3")
	_boss.phase = phase
	_boss.seed_random(7)
	_boss._start_move(&"bog_spit")
	assert_eq(_boss._boss_body()._performed, &"bog_spit")
	assert_gt(_boss.seconds_to_strike(), 0.0)
	for tick in 120:
		_boss._physics_process(STEP)
		_hazards._physics_process(STEP)
		if _boss.current_move() != &"bog_spit":
			break
		var count: int = _hazards.find_children("*", "BogGlob", false, false).size()

		if count > fired:
			assert_eq(count, fired + 1)
			if fired < heaves.size():
				var at: float = heaves[fired]

				assert_between(_boss.move_seconds(), at, at + _boss._tempo.step)
			fired = count

	assert_ne(_boss.current_move(), &"bog_spit")
	assert_eq(_rings(), 0)
	assert_eq(fired, heaves.size())


func test_stopping_mire_after_the_first_glob_cancels_the_rest() -> void:
	_prepare(&"boss_3")
	_boss._start_move(&"bog_spit")
	_advance(1.1)
	_boss.stand_down()
	_advance(0.6)
	assert_eq(_hazards.find_children("*", "BogGlob", false, false).size(), 1)
	assert_eq(_rings(), 0)


func test_mire_stays_submerged_until_the_bite() -> void:
	_prepare(&"boss_3")
	watch_signals(_boss)
	_boss._start_move(&"sink")
	_advance(1.8)
	assert_true(_boss.is_sunk)
	assert_eq(_rings(), 0)
	assert_signal_not_emitted(_boss, "landed")
	_advance(0.7)
	assert_false(_boss.is_sunk)
	assert_signal_emitted_with_parameters(_boss, "landed", [MireMoves.MOVES[&"sink"]["strikes"][0]])


func test_the_phase_blast_still_follows_the_vow(
	id: StringName = use_parameters(BossCatalog.BOSSES.keys())
) -> void:
	_prepare(id)
	_boss.phase = BossCatalog.of(id)["phases"] - 1
	watch_signals(_boss)
	BossVow.start(_boss)
	assert_eq(_boss._boss_body()._performed, Boss.VOW_CLIP)
	assert_eq(_rings(), 0)
	_advance(Boss.VOW_BLAST.x - STEP * 2)
	assert_signal_not_emitted(_boss, "landed")
	_advance(STEP * 4)
	assert_signal_emitted_with_parameters(_boss, "landed", [Boss.VOW_BLAST])


func test_ordinary_creatures_and_standing_kegs_keep_their_warnings() -> void:
	var mob: Creature = Creature.new()
	var keg: PowderKeg = PowderKeg.make(DungeonKit.of(BossHazards.KIT))

	_arena.add_child(mob)
	mob.prey = _arena
	_arena.add_child(keg)
	assert_eq(keg._solid.get_parent(), keg)
	assert_gt(keg._solid.get_shape_owners().size(), 0)
	keg.light()
	assert_eq(_rings(), 1)
	BogGlob.fling(mob, Vector3.UP, Vector3.ZERO, Vector2(1.0, 20.0))
	assert_eq(_rings(), 2)
	IceSpike.line(_arena, BoxMesh.new(), Vector4(0.0, 1.0, 0.6, 0.0), mob)
	assert_eq(_rings(), 3)


func _prepare(id: StringName) -> void:
	_boss = Boss.new(id)
	_boss.prey = Node3D.new()
	_arena.add_child(_boss.prey)
	_boss.prey.position.z = 7.0
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_arena.add_child(_boss)
	_boss.set_physics_process(false)
	_hazards.watch(_boss)
	_boss.phase = 2


func _advance(seconds: float) -> void:
	_boss._tempo.rest()
	for tick in roundi(seconds / STEP):
		_boss._physics_process(STEP)
		_hazards._physics_process(STEP)


func _rings() -> int:
	return _arena.find_children("*", "WarnRing", true, false).size()
