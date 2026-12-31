extends GutTest
## A Tower Roc e as elo-torres: sobe-se a escada a pé; ela avisa e não fere; carne crua três vezes e
## leva o herói à torre seguinte; quem mexe no ovo briga com ela, e a briga acaba.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_roc_progress.cfg"
const SPEED: float = 4.0
const STEP: float = 1.0 / 60.0
## Da escada, na peça: o raio do meio, quanto de volta ela dá e a altura.
const STAIR: Vector3 = Vector3(5.0, 0.95, RocTower.HEIGHT)

var _country: RocCountry
var _hero: PlayerController


func before_all() -> void:
	BossLedger.path = LEDGER


func before_each() -> void:
	DirAccess.remove_absolute(LEDGER)
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_country = RocCountry.new(null, _hero)
	add_child_autofree(_country)
	_hero.global_position = _country.towers[1].drop_spot() + Vector3.UP * 0.2
	await wait_physics_frames(3)


func after_all() -> void:
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = "user://progress.cfg"


func test_the_stair_goes_up_to_the_nest_on_foot() -> void:
	var tower: RocTower = _country.towers[0]
	var stuck: String = ""

	_hero.set_physics_process(false)
	_hero.global_position = tower.global_position + _on_stair(0.02) + Vector3.UP * 0.4

	for index in range(2, 53):
		var target: Vector3 = tower.global_position + _on_stair(index / 50.0)
		var steps: int = 0

		while _flat(target - _hero.global_position).length() > 0.35 and steps < 200:
			_step(_flat(target - _hero.global_position).normalized())
			steps += 1

		if steps >= 200 and stuck.is_empty():
			stuck = "%d at %s" % [index, _hero.global_position - tower.global_position]

	assert_eq(stuck, "")
	assert_true(tower.has_on_top(_hero), str(_hero.global_position - tower.global_position))


func test_she_warns_and_does_not_hurt() -> void:
	var before: float = _health()

	await wait_seconds(0.3)
	assert_eq(_country.roc.state, TowerRoc.State.WARN)
	await wait_seconds(6.0)
	assert_eq(_health(), before)
	assert_ne(_country.roc.state, TowerRoc.State.QUARREL)


func test_three_meals_and_she_carries_him_to_the_next_tower() -> void:
	var bag: Inventory = _hero.get_node(^"Inventory")

	bag.add_item(&"boar_meat", 2)
	bag.add_item(&"raw_beef", 1)

	for meal in RocTrust.ENOUGH:
		_country._on_meal_used()
		assert_eq(RocTrust.meals(), meal + 1)
		await wait_seconds(TowerRoc.EAT_SECONDS + 0.3)

	assert_eq(bag.count_of(&"boar_meat") + bag.count_of(&"raw_beef"), 0)
	assert_eq(_country.roc.state, TowerRoc.State.BOW)
	_country._on_meal_used()
	assert_false(_hero.is_physics_processing())
	await wait_seconds(8.0)
	assert_gt(_hero.global_position.distance_to(_country.towers[1].nest()), 60.0, "on their way")
	await wait_for_signal(_country.roc.landed, 90.0)
	assert_eq(_country.roc.home, 2)
	assert_true(_hero.is_physics_processing())
	assert_true(_country.towers[2].has_on_top(_hero), "he stands on the next tower")


func test_she_comes_for_a_friend_on_another_tower() -> void:
	for meal in RocTrust.ENOUGH:
		RocTrust.feed()

	_hero.global_position = _country.towers[0].drop_spot() + Vector3.UP * 0.2
	await wait_for_signal(_country.roc.landed, 100.0)
	assert_eq(_country.roc.home, 0)


func test_every_other_round_she_brings_prey_home_and_eats_it() -> void:
	_hero.global_position = _country.towers[2].global_position + Vector3(30.0, 0.0, 0.0)
	_country.roc.fly_to(1)
	await wait_for_signal(_country.roc.landed, 120.0)
	assert_eq(_country.roc.state, TowerRoc.State.ROOST)
	_country.roc.fly_to(1)
	await wait_for_signal(_country.roc.landed, 120.0)
	assert_eq(_country.roc.state, TowerRoc.State.EAT)
	assert_not_null(_country.roc._prey)
	await wait_seconds(TowerRoc.EAT_SECONDS + 0.5)
	assert_null(_country.roc._prey)


func test_the_egg_starts_a_quarrel_and_her_blows_can_be_seen_coming() -> void:
	var before: float = _health()

	_country._on_egg_used()
	assert_eq(_country.roc.state, TowerRoc.State.QUARREL)
	assert_true(RocTrust.took_prize())
	await wait_seconds(2.0)
	assert_eq(_health(), before, "she cries before she strikes")
	await wait_seconds(7.0)
	assert_lt(_health(), before, "who stands still is hit")


func test_she_gives_up_and_forgets() -> void:
	_country.roc.quarrel.start()
	_country.roc.quarrel.hurt(RocQuarrel.HEALTH * 0.8)
	await wait_for_signal(_country.roc.landed, 90.0)
	assert_eq(_country.roc.home, 2, "she leaves for the next tower")
	_country.roc.quarrel.start()
	await wait_seconds(0.2)
	assert_ne(_country.roc.state, TowerRoc.State.QUARREL, "he is too far to bother")


func _health() -> float:
	return (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals.value(Vitals.Pool.HEALTH)


func _on_stair(share: float) -> Vector3:
	var angle: float = -TAU * STAIR.y * share

	return Vector3(cos(angle) * STAIR.x, minf(share, 1.0) * STAIR.z, sin(angle) * STAIR.x)


func _flat(way: Vector3) -> Vector3:
	return way * Vector3(1, 0, 1)


func _step(direction: Vector3) -> void:
	var fall: float = 0.0 if _hero.is_on_floor() else _hero.velocity.y - 22.0 * STEP

	_hero.climb_step(direction * SPEED * STEP)
	_hero.velocity = direction * SPEED + Vector3.UP * fall
	_hero.move_and_slide()


func test_roc_banks_inside_the_turn_and_levels_out_before_landing() -> void:
	var route := RocRoute.new([Vector3.ZERO, Vector3(0, 0, 30), Vector3(32, 0, 46)])
	var roll := 0.0
	for tick in 121:
		route.travelled = route.length() * tick / 120.0
		var frame := route.frame()
		assert_true(frame.basis.is_finite())
		assert_true(frame.origin.is_equal_approx(route.spot()))
		roll = maxf(roll, frame.basis.y.x)
		if tick == 0 or tick == 120:
			assert_almost_eq(frame.basis.y.y, 1.0, 0.001)
	assert_gt(roll, 0.2)


func test_short_final_approach_and_vertical_lift_keep_an_orthonormal_frame() -> void:
	for way: Vector3 in [Vector3.BACK * 0.005, Vector3.UP * 20, Vector3.DOWN * 20]:
		var route := RocRoute.new([Vector3.ZERO, way])
		for at in [0.0, 0.5, 1.0]:
			route.travelled = route.length() * at
			var basis := route.frame().basis
			assert_true(basis.is_finite())
			assert_almost_eq(basis.determinant(), 1.0, 0.001)
			assert_true(basis.z.is_equal_approx(way.normalized()))
