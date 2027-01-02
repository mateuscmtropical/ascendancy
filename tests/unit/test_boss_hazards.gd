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
			# Sample the first glob before the move can chain into another.
			[&"boss_3", &"bog_spit", 1.1, "BogGlob", 1],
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

		# The thrown keg leaves its unused collision body outside the scene tree.
		if keg._solid.get_parent() == null:
			autofree(keg._solid)

		assert_eq(keg.state, PowderKeg.State.FLYING)
		assert_true(keg._spark.visible)
		keg._physics_process(PowderKeg.FLIGHT_SECONDS + STEP)
		assert_eq(keg.state, PowderKeg.State.LIT)
		keg.light(PowderKeg.CHAIN_FUSE_SECONDS)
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
