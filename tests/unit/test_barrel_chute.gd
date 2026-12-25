extends CavePlaceCase
## A rampa dos barris da torre (BarrelChute, RollingBarrel): com o herói na subida um bandido chuta
## barris que descem por ela; desvia-se de lado, pulando, ou quebrando o barril.

const HALFWAY: Vector2 = Vector2(23.4, 60.0)
const TOP: Vector2 = Vector2(-2.4, 56.4)

var _chute: BarrelChute


func before_all() -> void:
	build_place(&"mini_east")


func before_each() -> void:
	await add_hero(HALFWAY)
	_chute = _cave.chutes[0]
	_chute.prey = _hero
	_chute.restore()


func after_each() -> void:
	_chute.prey = null
	_chute.restore()


func after_all() -> void:
	_cave.free()


func test_every_lane_runs_over_the_ramp_without_steps() -> void:
	for lane in BarrelChute.LANES:
		var barrel: RollingBarrel = _barrel(lane)
		var length: float = _chute.line.get_baked_length()
		var last: float = barrel.global_position.y

		barrel.set_physics_process(false)
		barrel._gone = 0.0
		barrel._roll(0.0)
		last = barrel.global_position.y

		while barrel._gone < length:
			var before: float = barrel._gone

			barrel._roll(1.0 / 60.0)

			var height: float = barrel.global_position.y
			var spot: Vector3 = barrel.global_position

			assert_false(is_nan(_chute.ground.call(spot.x, spot.z)), "%s %s" % [lane, spot])
			assert_lt(absf(height - last), 0.2, "%s at %.1f m" % [lane, before])
			last = height

		assert_almost_eq(last, 0.3, 0.6, "at the foot of the shaft")
		barrel.free()


func test_a_bandit_rolls_barrels_while_the_hero_climbs() -> void:
	var bandit: Creature = _bandit()
	var lanes: Array[float] = []

	assert_true(bandit._body._animation_player.has_animation(BarrelChute.GESTURE))
	_chute.sent.connect(func(barrel: RollingBarrel) -> void: lanes.append(barrel.lane))
	# Fora do caminho deles, mas ainda na rampa.
	put(HALFWAY + Vector2(2.3, 1.6))
	await wait_seconds(8.0)

	assert_eq(bandit.mood(), Creature.Mood.ERRAND)
	assert_between(lanes.size(), 4, 6)

	for index in range(1, lanes.size()):
		assert_ne(lanes[index], lanes[index - 1])

	put(Vector2(12.0, 50.0))
	await wait_seconds(0.2)
	assert_eq(bandit.mood(), Creature.Mood.HUNT, "off the ramp, he stops")


func test_reaching_or_hurting_him_ends_it() -> void:
	var bandit: Creature = _bandit()

	await wait_for_signal(_chute.sent, 5.0)
	assert_eq(bandit.mood(), Creature.Mood.ERRAND)
	put(TOP + Vector2(3.0, -0.8))
	await wait_seconds(0.2)
	assert_eq(bandit.mood(), Creature.Mood.HUNT)

	put(HALFWAY)
	_chute.restore()
	await wait_for_signal(_chute.sent, 5.0)
	bandit.vitals.take_damage(5.0)
	await wait_seconds(0.2)
	assert_null(_chute.worker)
	assert_gt(_chute._hush, 0.0)


func test_a_barrel_hurts_who_stands_in_its_lane_only() -> void:
	var combat: PlayerCombat = _hero.get_node("PlayerCombat")
	var full: float = combat.vitals.value(Vitals.Pool.HEALTH)
	var beside: RollingBarrel = _barrel(1.4)

	_hero.global_position = beside.global_position + _ahead(beside, 2.0, -2.2)
	await wait_seconds(0.8)
	assert_true(is_instance_valid(beside), "it goes on down")
	assert_eq(combat.vitals.value(Vitals.Pool.HEALTH), full)
	beside.free()

	var over: RollingBarrel = _barrel(0.0)

	_hero.global_position = over.global_position + _ahead(over, 2.0, 0.0) + Vector3.UP * 1.2
	await wait_seconds(0.8)
	assert_true(is_instance_valid(over), "jumped over")
	assert_eq(combat.vitals.value(Vitals.Pool.HEALTH), full)
	over.free()

	var through: RollingBarrel = _barrel(0.0)

	_hero.global_position = through.global_position + _ahead(through, 2.0, 0.0)
	await wait_seconds(0.8)
	assert_false(is_instance_valid(through), "it breaks on him")
	assert_lt(combat.vitals.value(Vitals.Pool.HEALTH), full)
	assert_gt(combat.vitals.value(Vitals.Pool.HEALTH), full * 0.6)


func test_a_blow_breaks_it() -> void:
	var barrel: RollingBarrel = _barrel(0.0)

	Destruction.strike(Impact.new(barrel.global_position, Vector3.UP, 0.5, 20.0), _chute)
	assert_false(barrel.is_broken(), "only the hero's blows count")
	Destruction.strike(Impact.new(barrel.global_position, Vector3.UP, 0.5, 20.0), _hero)
	assert_true(barrel.is_broken())


## Um barril a caminho, já na faixa dele.
func _barrel(lane: float) -> RollingBarrel:
	var barrel: RollingBarrel = RollingBarrel.new()

	barrel.line = _chute.line
	barrel.lane = lane
	barrel.ground = _chute.ground
	barrel.prey = _hero
	barrel.mesh = _cave._kit.mesh_of(BarrelChute.PIECE)
	barrel.stave = _cave._kit.mesh_of(BarrelChute.STAVE)
	add_child(barrel)
	barrel._gone = 20.0
	barrel._roll(0.0)

	return barrel


func _ahead(barrel: RollingBarrel, meters: float, side: float) -> Vector3:
	var spot: Vector3 = (
		barrel.global_position + barrel._way * meters + barrel._way.cross(Vector3.UP) * side
	)

	spot.y = _chute.ground.call(spot.x, spot.z)

	return spot - barrel.global_position


func _bandit() -> Creature:
	var bandit: Creature = Creature.new()

	bandit.species = Creature.Species.BANDIT
	bandit.prey = _hero
	bandit.ground = _chute.ground
	bandit.pen = _chute.area
	add_child_autofree(bandit)
	bandit.global_position = _chute._on_floor(TOP)
	bandit.home = bandit.global_position

	return bandit
