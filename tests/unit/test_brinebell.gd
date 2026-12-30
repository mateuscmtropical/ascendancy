extends GutTest
## A Brinebell: boia ao alcance da espada, abre de longe com a salmoura e o jato, liga os golpes,
## o choque avisa no chão e só pega quem fica no anel, e ela se espalha no chão quando morre.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)


func test_a_sword_reaches_it_in_the_air() -> void:
	var jelly: Creature = _spawn(Vector3(0.0, 0.0, 1.5), 1)
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var slash: Impact

	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	slash = fighter.impact_of(fighter.current_move(), Vector3.ZERO, Vector3.BACK)
	fighter.free()
	jelly.take_world_impact(slash, _hero)
	assert_lt(jelly.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_true(jelly.is_stunned())


func test_it_opens_from_afar_and_strings_its_blows() -> void:
	var jelly: Creature = _spawn(Vector3(0.0, 0.0, 7.0), 3)
	var seen: Dictionary[StringName, bool] = {}
	var longest: int = 0

	jelly.alert()

	for _tick in 60 * 50:
		_life().refill()
		jelly._physics_process(STEP)
		seen[jelly._artist.current()] = true
		longest = maxi(longest, jelly._artist.chain())

	assert_gte(seen.size(), 7, "%s" % seen)
	assert_true(seen.has(&"spit") or seen.has(&"ram"))
	assert_gte(longest, 3)


func test_three_bubbles_fall_where_the_hero_stood() -> void:
	var jelly: Creature = _spawn(Vector3(0.0, 0.0, 6.0), 4)
	var globs: Array

	jelly.alert()
	jelly._artist._begin(&"spit")

	while jelly._artist.is_striking():
		jelly._artist.act(STEP)

	globs = jelly.get_parent().get_children().filter(
		func(one: Node) -> bool: return one is BogGlob and one.author == jelly
	)
	assert_eq(globs.size(), 3)

	for glob: BogGlob in globs:
		assert_almost_eq(glob._to.distance_to(_hero.global_position), 0.0, 0.1)


func test_the_shock_warns_on_the_ground_and_spares_who_left_the_ring() -> void:
	var jelly: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 5)
	var model: BrinebellModel = jelly._body._model as BrinebellModel
	var rings: int = _count(jelly, WarnRing)
	var fans: int = _count(jelly, SparkFan)

	jelly.alert()
	model.set_process(false)
	_life().refill()

	_shock(jelly, model)
	assert_lt(_life().share(Vitals.Pool.HEALTH), 1.0, "inside the ring it hurts")
	assert_gt(_count(jelly, WarnRing), rings)
	assert_gt(_count(jelly, SparkFan), fans)

	_life().refill()
	jelly._artist.drop()
	model.pose(STEP)
	_hero.global_position = Vector3(0.0, 0.0, -2.2)
	_shock(jelly, model)
	assert_eq(_life().share(Vitals.Pool.HEALTH), 1.0, "outside it does not")


func test_its_lantern_burns_brighter_before_a_blow() -> void:
	var jelly: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 6)
	var model: BrinebellModel = jelly._body._model as BrinebellModel
	var dim: float

	jelly.alert()
	model.set_process(false)
	model.pose(STEP)
	dim = model._shine.emission_energy_multiplier
	jelly._artist._begin(&"lash")

	while jelly._artist.seconds_to_strike() > 0.05:
		jelly._artist.act(STEP)
		model.pose(STEP)

	assert_gt(model._shine.emission_energy_multiplier, dim * 3.0)


func test_its_stings_whip_forward_at_the_blow_and_splay_when_it_dies() -> void:
	var jelly: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 7)
	var model: BrinebellModel = jelly._body._model as BrinebellModel

	jelly.alert()
	model.set_process(false)

	for _tick in 90:
		model.pose(STEP)

	assert_lt(_tip(model).y, -0.8, "they hang at rest")
	jelly._artist._begin(&"lash")

	while jelly._artist._done == 0:
		jelly._artist.act(STEP)
		model.pose(STEP)

	for _tick in 8:
		jelly._artist.act(STEP)
		model.pose(STEP)

	assert_gt(_tip(model).z, 0.8, "and reach ahead in the blow")
	jelly.vitals.take_damage(10000.0)

	for _tick in 90:
		model.pose(STEP)

	assert_lt(model._body.position.y, 0.35)
	assert_gt(_tip(model).y, -0.4, "flat on the ground, not through it")


## A ponta do primeiro tentáculo (o da frente), no corpo dela.
func _tip(model: BrinebellModel) -> Vector3:
	return model._bones.get_bone_global_pose(model._bones.find_bone("sting0_3")).origin


func _shock(jelly: Creature, model: BrinebellModel) -> void:
	jelly._artist._begin(&"shock")

	while jelly._artist.is_striking():
		jelly._artist.act(STEP)
		model.pose(STEP)


func _count(jelly: Creature, type: Variant) -> int:
	return (
		jelly
		. get_parent()
		. get_children()
		. filter(func(one: Node) -> bool: return is_instance_of(one, type))
		. size()
	)


func _life() -> Vitals:
	return (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals


func _spawn(spot: Vector3, seed_value: int) -> Creature:
	var jelly: Creature = Creature.new()

	jelly.species = Creature.Species.BRINEBELL
	jelly.prey = _hero
	jelly.position = spot
	jelly.seed_random(seed_value)
	jelly.group = [jelly] as Array[Creature]
	add_child_autofree(jelly)
	jelly.set_physics_process(false)

	return jelly
