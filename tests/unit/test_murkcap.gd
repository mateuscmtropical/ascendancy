extends GutTest
## A Murkcap: anda nas raízes, liga os golpes, fecha o chapéu (a espada resvala) e solta a nuvem que
## morde quem fica nela; fogo estoura a nuvem.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)


func test_it_opens_from_afar_and_strings_its_blows() -> void:
	var cap: Creature = _spawn(Vector3(0.0, 0.0, 7.0), 3)
	var seen: Dictionary[StringName, bool] = {}
	var longest: int = 0

	cap.alert()

	for _index in 60 * 50:
		_life().refill()
		_tick(cap)
		seen[cap._artist.current()] = true
		longest = maxi(longest, cap._artist.chain())

	assert_gte(seen.size(), 7, "%s" % seen)
	assert_gte(longest, 3)


func test_shut_it_turns_the_blade_and_then_leaves_its_cloud() -> void:
	var cap: Creature = _spawn(Vector3(0.0, 0.0, 1.8), 4)
	var cloud: SporeCloud

	cap.alert()
	cap._artist._begin(&"puff")
	_tick(cap)
	assert_eq(cap.tactics.wound_scale(), CapTactics.SHUT_WOUND)

	while cap._artist.is_striking():
		_tick(cap)

	assert_eq(cap.tactics.wound_scale(), 1.0)
	cloud = _newest_cloud()
	assert_not_null(cloud)
	assert_almost_eq(cloud.global_position.distance_to(cap.global_position), 0.0, 0.1)


func test_the_cloud_gnaws_who_stands_in_it_and_never_kills() -> void:
	var cap: Creature = _spawn(Vector3(0.0, 0.0, 4.0), 5)
	var cloud: SporeCloud = SporeCloud.lay(cap, Vector3.ZERO)
	var life: Vitals = _life()

	cloud.set_physics_process(false)
	life.refill()

	for _index in 66:
		cloud._physics_process(STEP)

	assert_almost_eq(life.share(Vitals.Pool.HEALTH), 1.0 - SporeCloud.BITE * 2.0, 0.005)
	life.take_damage(life.maximum(Vitals.Pool.HEALTH) * 0.9)
	_hero.global_position = Vector3(0.0, 0.0, -3.0)

	var kept: float = life.share(Vitals.Pool.HEALTH)

	for _index in 60:
		cloud._physics_process(STEP)

	assert_eq(life.share(Vitals.Pool.HEALTH), kept, "outside it nobody is bitten")
	assert_false(life.is_dead())


func test_a_fire_blast_sets_the_cloud_off() -> void:
	var cap: Creature = _spawn(Vector3(0.0, 0.0, 1.0), 6)
	var cloud: SporeCloud = SporeCloud.lay(cap, cap.global_position)
	var whole: float = cap.vitals.share(Vitals.Pool.HEALTH)
	var cut: Impact = Impact.new(Vector3(0.0, 1.0, 1.0), Vector3.UP, 1.0, 30.0)
	var fire: Impact = Impact.new(Vector3(0.0, 1.0, 1.0), Vector3.UP, 1.0, 30.0)

	fire.blast_radius = 2.0
	cloud.take_world_impact(cut, self_context())
	assert_false(cloud.is_lit, "a sword goes through it")
	cloud.take_world_impact(fire, self_context())
	assert_true(cloud.is_lit)
	await wait_physics_frames(2)
	assert_lt(cap.vitals.share(Vitals.Pool.HEALTH), whole, "its own cloud burns it")


func test_it_walks_on_its_roots() -> void:
	var cap: Creature = _spawn(Vector3(0.0, 0.0, 9.0), 7)
	var model: MurkcapModel = _model(cap)
	var tip: int = model._bones.find_bone("root0_2")
	var low: float = INF
	var high: float = -INF

	for index in 60:
		cap.global_position.z -= 2.5 * STEP
		model.pose(STEP)

		if index > 15:
			low = minf(low, model._bones.get_bone_global_pose(tip).origin.y)
			high = maxf(high, model._bones.get_bone_global_pose(tip).origin.y)

	assert_gt(high - low, 0.04, "the root lifts and falls")


func self_context() -> Node3D:
	return _hero


func _newest_cloud() -> SporeCloud:
	var newest: SporeCloud

	for one in get_children():
		if one is SporeCloud and not one.is_queued_for_deletion():
			newest = one

	return newest


func _model(cap: Creature) -> MurkcapModel:
	return cap._body._model as MurkcapModel


func _tick(cap: Creature) -> void:
	cap._physics_process(STEP)
	_model(cap).pose(STEP)


func _life() -> Vitals:
	return (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals


func _spawn(spot: Vector3, seed_value: int) -> Creature:
	var cap: Creature = Creature.new()

	cap.species = Creature.Species.MURKCAP
	cap.tactics = ArmorTactics.of_role(CapTactics.ROLE)
	cap.prey = _hero
	cap.position = spot
	cap.seed_random(seed_value)
	cap.group = [cap] as Array[Creature]
	add_child_autofree(cap)
	cap.set_physics_process(false)
	_model(cap).set_process(false)

	return cap
