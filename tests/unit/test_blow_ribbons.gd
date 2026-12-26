extends GutTest
## O risco no ar dos golpes (BlowRibbons): cada bicho e chefe tem os fios do que usa para bater, e
## eles correm só em volta do acerto.

const STEP: float = 1.0 / 60.0

## Espécie, golpe e quantas fitas.
const CASES: Array = [
	[Creature.Species.WOLF, &"rake", 6],
	[Creature.Species.WOLF, &"tail_whirl", 1],
	[Creature.Species.WOLF, &"throat_bite", 0],
	[Creature.Species.BOAR, &"tusk_toss", 2],
	[Creature.Species.GOBLIN, &"slash_pair", 1],
	[Creature.Species.GOBLIN, &"shield_bash", 0],
	[Creature.Species.SLIME_BRUTE, &"clap", 2],
	[Creature.Species.BANDIT, &"windup_cut", 1],
	[Creature.Species.BANDIT, &"kick", 2],
	[Creature.Species.THRESHER, &"reap", 0],
]
const BOSSES: Dictionary[StringName, StringName] = {
	&"floor_boss": &"cleaver_combo",
	&"boss_3": &"clap",
	&"mini_island": &"haft_turn",
	&"mini_east": &"quick_cuts",
	&"mini_north": &"rake",
	&"mini_southwest": &"side_swipe",
	&"mini_south": &"pick_swing",
}


func test_every_blow_draws_what_it_strikes_with() -> void:
	for case: Array in CASES:
		var body: CreatureBody = CreatureBody.new()
		var ribbons: BlowRibbons = BlowRibbons.new(body)

		add_child_autofree(body)
		body.build(case[0], false)
		ribbons.cut(true, case[1])

		assert_eq(_running(body), case[2], "%s %s" % [case[0], case[1]])

		ribbons.cut(false, case[1])
		assert_eq(_running(body), 0)


func test_every_boss_draws_its_blows_in_its_own_color() -> void:
	for id in BOSSES:
		var boss: Boss = Boss.new(id)
		var trails: Array[Node]

		add_child_autofree(boss)
		boss.set_physics_process(false)
		boss._boss_body().perform(BOSSES[id], 0.8)
		boss._boss_body().cut(true)
		trails = boss.find_children("*", "BladeTrail", true, false)

		assert_gt(trails.size(), 0, id)

		for trail: BladeTrail in trails:
			var length: float = trail._base.global_position.distance_to(trail._tip.global_position)

			assert_true(trail.color.is_equal_approx(Color(_tint(id), trail.color.a)), id)
			assert_between(length, 0.01, 3.2, id)

		boss._boss_body().cut(false)


func test_the_ribbon_runs_only_around_the_strike() -> void:
	var goblin: Creature = Creature.new()

	goblin.species = Creature.Species.GOBLIN
	goblin.prey = autofree(Node3D.new())
	add_child_autofree(goblin.prey)
	goblin.ground = func(_x: float, _z: float) -> float: return 0.0
	goblin.position = Vector3(0.0, 0.0, -9.0)
	add_child_autofree(goblin)
	goblin.set_physics_process(false)
	goblin._mood = Creature.Mood.HUNT
	goblin._artist._begin(&"rip_up")
	goblin._artist._pace = 1.0
	goblin._artist._hold_at = INF

	for tick in 60:
		var clock: float = goblin._artist._clock

		if goblin._artist.current() != &"rip_up" or clock > 0.6:
			break

		assert_eq(_running(goblin) > 0, clock >= 0.26 and clock <= 0.5, "at %.2f s" % clock)
		goblin._artist.act(STEP)

	goblin._artist.drop()
	assert_eq(_running(goblin), 0)


func _tint(id: StringName) -> Color:
	return BossCatalog.of(id)["ribbon"]


func _running(root: Node) -> int:
	return (
		root
		. find_children("*", "BladeTrail", true, false)
		. filter(func(trail: BladeTrail) -> bool: return trail.is_cutting_now())
		. size()
	)
