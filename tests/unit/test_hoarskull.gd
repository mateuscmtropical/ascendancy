extends GutTest
## A Hoarskull: os cacos viram a arma do golpe, voam no herói, saem do chão em fila, e o estilhaço
## avisa no chão e a deixa nua, quando o golpe dói mais.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)


func test_it_opens_from_afar_and_strings_its_blows() -> void:
	var cold: Creature = _spawn(Vector3(0.0, 0.0, 7.0), 3)
	var seen: Dictionary[StringName, bool] = {}
	var longest: int = 0

	cold.alert()

	for _index in 60 * 50:
		_life().refill()
		_tick(cold)
		seen[cold._artist.current()] = true
		longest = maxi(longest, cold._artist.chain())

	assert_gte(seen.size(), 7, "%s" % seen)
	assert_gte(longest, 3)


func test_its_shards_line_up_into_a_sword_that_reaches_the_hero() -> void:
	var cold: Creature = _spawn(Vector3(0.0, 0.0, 2.2), 4)
	var furthest: float = 0.0

	cold.alert()
	cold._face(Vector3.FORWARD, 1.0)
	cold._artist._begin(&"cleave")

	while cold._artist._done == 0:
		_tick(cold)

	for _index in 6:
		_tick(cold)

		for shard in _model(cold)._shards:
			furthest = maxf(furthest, Vector2(shard.position.x, shard.position.z).length())

	assert_gt(furthest, 1.9)


func test_its_volley_throws_shards_and_not_arrows() -> void:
	var cold: Creature = _spawn(Vector3(0.0, 0.0, 8.0), 5)
	var thrown: int = 0

	cold.alert()
	cold._artist._begin(&"volley")

	while cold._artist.is_striking():
		_tick(cold)

	for one in get_children():
		if one is CreatureArrow and one.shooter == cold:
			thrown += 1
			assert_eq(one.shape, _model(cold).missile())

	assert_eq(thrown, 3)


func test_a_row_of_spikes_runs_to_the_hero() -> void:
	var cold: Creature = _spawn(Vector3(0.0, 0.0, 6.0), 6)
	var spikes: Array

	cold.alert()
	cold._artist._begin(&"thorns")

	while cold._artist.is_striking():
		_tick(cold)

	spikes = get_children().filter(
		func(one: Node) -> bool: return one is IceSpike and one.author == cold
	)
	assert_eq(spikes.size(), 5)
	assert_lt(spikes[0].energy, IceSpike.ENERGY, "each weaker than the Frostmane's")


func test_after_the_burst_it_is_bare_and_the_blow_hurts_more() -> void:
	var cold: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 7)
	var rings: int = _rings()

	cold.alert()
	_life().refill()
	cold._artist._begin(&"shatter")
	_tick(cold)
	assert_gt(_rings(), rings, "the ring shows how far")
	assert_eq(cold.tactics.wound_scale(), 1.0)

	while cold._artist.is_striking():
		_tick(cold)

	for _index in 12:
		_tick(cold)

	assert_lt(_life().share(Vitals.Pool.HEALTH), 1.0)
	assert_eq(cold.tactics.wound_scale(), HoarTactics.BARE_WOUND)

	for shard in _model(cold)._shards:
		assert_gt(Vector2(shard.position.x, shard.position.z).length(), 1.2)


func test_it_falls_to_pieces_when_it_dies() -> void:
	var cold: Creature = _spawn(Vector3(0.0, 0.0, 3.0), 8)

	cold.vitals.take_damage(10000.0)

	for _index in 90:
		_model(cold).pose(STEP)

	assert_lt(_model(cold)._body.position.y, 0.4)

	for shard in _model(cold)._shards:
		assert_lt(_model(cold)._body.position.y + shard.position.y, 0.4)


func _rings() -> int:
	return get_children().filter(func(one: Node) -> bool: return one is WarnRing).size()


func _model(cold: Creature) -> HoarskullModel:
	return cold._body._model as HoarskullModel


func _tick(cold: Creature) -> void:
	cold._physics_process(STEP)
	_model(cold).pose(STEP)


func _life() -> Vitals:
	return (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals


func _spawn(spot: Vector3, seed_value: int) -> Creature:
	var cold: Creature = Creature.new()

	cold.species = Creature.Species.HOARSKULL
	cold.tactics = ArmorTactics.of_role(HoarTactics.ROLE)
	cold.prey = _hero
	cold.position = spot
	cold.seed_random(seed_value)
	cold.group = [cold] as Array[Creature]
	add_child_autofree(cold)
	cold.set_physics_process(false)
	_model(cold).set_process(false)

	return cold
