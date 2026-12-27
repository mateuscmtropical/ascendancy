extends GutTest
## O jogador na luta: barras do jogador, golpe que chega, escudo de frente, estamina dos golpes e
## da corrida, mana das magias, XP e nível. A morte e a volta ficam em test_player_death.gd.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const STAMINA: Vitals.Pool = Vitals.Pool.STAMINA
const MANA: Vitals.Pool = Vitals.Pool.MANA

var _player: PlayerController
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")


func test_the_player_starts_with_the_sheet_bars() -> void:
	assert_eq(_vitals.value(HEALTH), 200.0)
	assert_eq(_vitals.value(MANA), 100.0)
	assert_eq(_vitals.value(STAMINA), 100.0)


func test_a_creature_blow_hurts_and_the_players_own_does_not() -> void:
	var blow: Impact = _blow_from_front(40.0)

	_combat.take_world_impact(blow, _player)
	assert_eq(_vitals.value(HEALTH), 200.0, "o próprio golpe não fere")

	_combat.take_world_impact(blow, Node3D.new())
	assert_almost_eq(_vitals.value(HEALTH), 160.0, 1.0)


func test_sprinting_tires_only_in_a_fight() -> void:
	await wait_physics_frames(20)
	Input.action_press(&"sprint")
	_player.velocity = Vector3(PlayerCombat.SPRINT_SPEED + 2.0, 0.0, 0.0)
	_combat._physics_process(1.0)

	assert_eq(_vitals.value(STAMINA), 100.0, "passeando a corrida não cansa")

	_combat.feel_fight(_combat)
	_player.velocity = Vector3(PlayerCombat.SPRINT_SPEED + 2.0, 0.0, 0.0)
	_combat._physics_process(1.0)
	Input.action_release(&"sprint")

	assert_lt(_vitals.value(STAMINA), 100.0, "caçado por um bicho, cansa")


func test_rolling_out_of_a_fight_is_free() -> void:
	var dodge: PlayerDodge = _player.get_node("PlayerDodge")

	await wait_physics_frames(20)
	dodge.start(Vector3.RIGHT)

	assert_true(dodge.is_rolling())
	assert_eq(_vitals.value(STAMINA), 100.0, "explorando, rolar não cansa")


func test_the_peaceful_town_is_inside_the_walls_and_the_farm_fields_are_not() -> void:
	var town: Rect2 = WildsClearing.HUB_CITY_CUTOUT

	assert_true(town.has_point(Vector2(8.8, -6.5)), "a praça do guarda")
	assert_true(town.has_point(Vector2(85.5, -34.6)), "a casa da fazenda, dentro do muro")
	assert_false(town.has_point(Vector2(105.0, -57.0)), "do lado de fora do portão leste")
	assert_false(town.has_point(Vector2(130.0, 0.0)), "as lavouras")


func test_inside_the_town_walls_no_blow_hurts() -> void:
	_combat.towns = [TownZone.new(Rect2(-50.0, -50.0, 100.0, 100.0))]
	_combat._physics_process(0.016)
	_combat.take_world_impact(_blow_from_front(40.0), Node3D.new())

	assert_true(PlayerCombat.is_at_peace(_player))
	assert_eq(_vitals.value(HEALTH), 200.0, "na vila ninguém se fere")


func test_a_lawless_town_among_safe_ones_lets_blows_hurt_inside() -> void:
	_combat.towns = [
		TownZone.new(Rect2(400.0, 400.0, 50.0, 50.0)),
		TownZone.new(Rect2(-50.0, -50.0, 100.0, 100.0), false),
	]
	_combat._physics_process(0.016)
	_combat.take_world_impact(_blow_from_front(40.0), Node3D.new())

	assert_false(PlayerCombat.is_at_peace(_player))
	assert_lt(_vitals.value(HEALTH), 200.0, "cidade sem lei: o golpe fere")


func test_a_level_up_refills_health_mana_and_stamina_to_the_new_maximum() -> void:
	_vitals.take_damage(150.0)
	_vitals.spend(MANA, 80.0)
	_vitals.spend(STAMINA, 90.0)
	_combat.earn_xp(PlayerCombat.XP_PER_LEVEL)

	for pool in Vitals.Pool.values():
		assert_eq(_vitals.value(pool), _vitals.maximum(pool), "pool %d" % pool)

	assert_eq(_combat.unspent_points, 1, "the level gives a point to put")
	assert_true(_combat.spend_point(HeroAttributes.Stat.HEALTH))
	assert_eq(_vitals.maximum(HEALTH), 236.0, "the level gave 20 and the point 16")
	assert_eq(_vitals.value(HEALTH), _vitals.maximum(HEALTH), "still full")
	assert_false(_combat.spend_point(HeroAttributes.Stat.MANA), "no point left")


func test_the_dead_are_not_refilled_by_a_level_up() -> void:
	_vitals.take_damage(500.0)
	_combat.earn_xp(PlayerCombat.XP_PER_LEVEL)

	assert_true(_vitals.is_dead())
	assert_eq(_vitals.value(HEALTH), 0.0)


func test_the_players_own_spells_do_not_hurt_them() -> void:
	var blow: Impact = _blow_from_front(80.0)
	var fireball_spell: FireballSpell = _player.get_node("FireballSpell")
	var ball: Fireball = autofree(Fireball.new())

	_combat.take_world_impact(blow, _player.get_node("CleaveSpell"))
	_combat.take_world_impact(blow, _player.get_node("ExplosionSpell"))
	ball.caster = fireball_spell
	_combat.take_world_impact(blow, ball)

	assert_eq(_vitals.value(HEALTH), 200.0)


func test_the_raised_shield_holds_most_of_a_blow_from_the_front_and_costs_stamina() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var attacker: Node3D = Node3D.new()

	fighter.set_blocking(true)
	_combat.take_world_impact(_blow_from_front(50.0), attacker)
	attacker.free()

	assert_almost_eq(_vitals.value(HEALTH), 190.0, 1.0, "corta 80%")
	assert_almost_eq(_vitals.value(STAMINA), 80.0, 1.0, "metade do que segurou")


func test_the_shield_holds_a_bite_from_the_front_that_reaches_past_the_chest() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var attacker: Node3D = Node3D.new()
	var model: Node3D = _player.get_node("CharacterModel")
	var past_chest: Vector3 = _player.global_position - model.global_basis.z * 0.2 + Vector3.UP

	fighter.set_blocking(true)
	_combat.take_world_impact(Impact.new(past_chest, -model.global_basis.z, 1.2, 50.0), attacker)
	attacker.free()

	assert_almost_eq(_vitals.value(HEALTH), 190.0, 1.0, "o bote veio da frente")


func test_the_shield_does_not_cover_the_back() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var attacker: Node3D = Node3D.new()
	var model: Node3D = _player.get_node("CharacterModel")
	var behind: Vector3 = _player.global_position - model.global_basis.z * 0.4 + Vector3.UP

	fighter.set_blocking(true)
	_combat.take_world_impact(Impact.new(behind, model.global_basis.z, 1.2, 50.0), attacker)
	attacker.free()

	assert_almost_eq(_vitals.value(HEALTH), 150.0, 1.0)


func test_blows_spend_stamina_and_a_tired_fighter_cannot_swing() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	assert_lt(_vitals.value(STAMINA), 100.0)

	fighter.cancel()
	_vitals.spend(STAMINA, 200.0)
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)

	assert_false(fighter.is_attacking(), "cansado, o golpe não sai")


func test_spells_need_the_mana() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var cleave: Node3D = _player.get_node("CleaveSpell")

	_vitals.spend(MANA, 80.0)
	wheel.call(&"_charge", cleave)

	assert_null(wheel.charging_spell, "20 de mana não paga o corte (35)")


## Desistir da carga (botão direito) cobrava a mana: a explosão no meio do teste zerava a barra.
func test_mana_leaves_on_release_and_a_cancel_costs_nothing() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var fireball: Node3D = _player.get_node("FireballSpell")

	# A carga cheia de sempre é o nível III, que pede inteligência (test_fireball_levels).
	_combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 17, _vitals)
	_vitals.refill()
	wheel.call(&"_charge", fireball)
	wheel.cancel_cast()

	assert_eq(_vitals.value(MANA), 100.0, "desistir não gasta")

	wheel.call(&"_charge", fireball)
	fireball.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	wheel.release_cast()

	assert_almost_eq(_vitals.value(MANA), 75.0, 0.01, "a bola de fogo cheia custa 25 ao sair")


func test_xp_raises_the_level_and_the_bars() -> void:
	_combat.earn_xp(130.0)

	assert_eq(_combat.level, 2)
	assert_almost_eq(_combat.xp, 30.0, 0.01)
	assert_almost_eq(_vitals.maximum(HEALTH), 220.0, 0.01, "the level grows the bar")
	assert_eq(_combat.unspent_points, PlayerCombat.POINTS_PER_LEVEL)


func test_the_dodge_rolls_three_meters_untouchable_at_first_and_costs_stamina() -> void:
	var dodge: PlayerDodge = _player.get_node("PlayerDodge")
	var start: Vector3 = _player.global_position

	await wait_physics_frames(3)
	_combat.feel_fight(_combat)
	dodge.start(Vector3.RIGHT)
	_combat.take_world_impact(_blow_from_front(50.0), _player.get_node("CharacterModel"))

	assert_eq(_vitals.value(HEALTH), 200.0, "intocável no começo da rolagem")
	assert_eq(
		_model().current_animation(),
		PlayerDodge.ROLL_ANIMATION,
		"a cambalhota, não o passo lateral"
	)
	assert_almost_eq(_vitals.value(STAMINA), 100.0 - PlayerDodge.STAMINA_COST, 0.5)

	await wait_physics_frames(10)

	assert_almost_eq(
		_model().global_basis.z.normalized().dot(Vector3.RIGHT), 1.0, 0.01, "rola de frente"
	)

	await wait_seconds(PlayerDodge.ROLL_SECONDS + 0.2)

	assert_false(dodge.is_rolling())
	assert_almost_eq(_player.global_position.x - start.x, PlayerDodge.ROLL_DISTANCE, 0.6)


func _blow_from_front(energy: float) -> Impact:
	var model: Node3D = _player.get_node("CharacterModel")
	var front: Vector3 = _player.global_position + model.global_basis.z * 0.4 + Vector3.UP

	return Impact.new(front, -model.global_basis.z, 1.2, energy)


func _model() -> CharacterModel:
	return _player.get_node("CharacterModel") as CharacterModel
