extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## Quantas fatias a roda tem: quatro grandes, quatro iniciais e duas armas.
const SLICES: int = 10
## Meio de cada fatia da roda (topo = 0, em volta do relógio): explosão, corte, bola de fogo,
## dragão, e as iniciais depois delas.
const EXPLOSION_POINT: Vector2 = Vector2.UP * SpellWheel.AIM_REACH

var _cleave_point: Vector2 = EXPLOSION_POINT.rotated(TAU / SLICES)
var _fireball_point: Vector2 = EXPLOSION_POINT.rotated(TAU * 2.0 / SLICES)
var _dragon_point: Vector2 = EXPLOSION_POINT.rotated(TAU * 3.0 / SLICES)

var _player: PlayerController
var _wheel: SpellWheel


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_wheel = _player.get_node("SpellWheel")
	_learn_every_spell()


func test_a_tap_on_the_key_never_opens_the_wheel() -> void:
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS / 2.0)
	_wheel.release_wheel()

	assert_false(_wheel.is_open, "a short tap stays the interact key")


func test_pointing_lights_the_spell_on_that_side() -> void:
	_open_wheel()
	_wheel.point(EXPLOSION_POINT)

	assert_eq(_wheel.selected_index, 0, "up is the first spell")

	_wheel.point(_cleave_point - EXPLOSION_POINT)

	assert_eq(_wheel.selected_index, 1, "the next one round the clock")

	_wheel.point(_fireball_point - _cleave_point)

	assert_eq(_wheel.selected_index, 2, "the third")

	_wheel.point(_dragon_point - _fireball_point)

	assert_eq(_wheel.selected_index, 3, "the fourth")

	_wheel.point(-_dragon_point)

	assert_eq(_wheel.selected_index, -1, "back in the middle lights nothing")


func test_click_picks_and_charges_release_fires() -> void:
	var fireball: FireballSpell = _player.get_node("FireballSpell")

	watch_signals(fireball)
	_open_wheel()
	_wheel.point(_fireball_point)
	_wheel.press_cast()

	assert_false(_wheel.is_open, "the wheel closes on the click")
	assert_true(fireball.is_charging, "a spell that is not drawn charges on the pick")

	_wheel.release_cast()

	assert_signal_emitted(fireball, "charge_started")
	assert_null(_wheel.charging_spell)


## O clique que escolhia o corte já começava o risco: o mouse da escolha virava traço.
func test_picking_the_cut_only_arms_it_and_a_new_click_draws() -> void:
	var cleave: CleaveSpell = _player.get_node("CleaveSpell")

	watch_signals(cleave)
	_open_wheel()
	_wheel.point(_cleave_point)
	_wheel.press_cast()

	assert_false(_wheel.is_open, "the wheel closes on the pick")
	assert_false(cleave.is_charging, "the pick does not start the stroke")
	assert_signal_not_emitted(cleave, "charge_started")
	assert_eq(_wheel.armed_spell, cleave)
	assert_true(cleave.is_armed, "the pick opens the cut scene right away")
	assert_signal_emitted(cleave, "armed")

	_wheel.release_wheel()

	assert_eq(_wheel.armed_spell, cleave, "letting go of Q keeps the cut armed")

	_wheel.press_armed()

	assert_true(cleave.is_charging, "the second click starts the stroke")
	assert_true(_wheel.draws_stroke())

	cleave.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS * 3.0
	await wait_physics_frames(2)

	assert_true(cleave.is_charging, "a full charge held waits for the release")

	_wheel.release_cast()

	assert_false(cleave.is_charging)
	assert_signal_emitted(cleave, "released")
	assert_null(_wheel.armed_spell, "one pick, one cut")


func test_a_right_click_disarms_the_cut() -> void:
	var cleave: CleaveSpell = _player.get_node("CleaveSpell")

	watch_signals(cleave)
	_open_wheel()
	_wheel.point(_cleave_point)
	_wheel.press_cast()
	_wheel.cancel_cast()

	assert_null(_wheel.armed_spell)
	assert_false(cleave.is_armed, "the cut scene closes")
	assert_false(_wheel._crosshair.visible)
	assert_signal_not_emitted(cleave, "fizzled", "nothing was charging")


func test_letting_go_of_the_key_without_a_click_cancels() -> void:
	var explosion: ExplosionSpell = _player.get_node("ExplosionSpell")

	watch_signals(explosion)
	_open_wheel()
	_wheel.point(EXPLOSION_POINT)
	_wheel.release_wheel()

	assert_false(_wheel.is_open)
	assert_null(_wheel.charging_spell)
	assert_signal_not_emitted(explosion, "charge_started")


## F15: o toque rápido custava o mesmo que a carga cheia; agora custa pela carga.
func test_a_quick_fireball_costs_less_mana_than_a_full_one() -> void:
	var vitals: Vitals = _player.get_node("Vitals")
	var fireball: FireballSpell = _player.get_node("FireballSpell")

	_wheel.call(&"_charge", fireball)
	_wheel.release_cast()

	assert_almost_eq(vitals.value(Vitals.Pool.MANA), 92.0, 0.01, "toque sem carga: 8")

	_wheel.call(&"_charge", fireball)
	fireball.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS * 0.5
	_wheel.release_cast()

	assert_almost_eq(
		vitals.value(Vitals.Pool.MANA), 92.0 - 16.5, 0.01, "meia carga: 8 + metade de 17"
	)

	vitals.spend(Vitals.Pool.MANA, vitals.value(Vitals.Pool.MANA) - 14.0)
	_wheel.call(&"_charge", fireball)

	assert_null(_wheel.charging_spell, "com 14 não começa: o primeiro nível custa 14,8")


func _open_wheel() -> void:
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)

	assert_true(_wheel.is_open)


func test_keeping_the_key_down_after_the_click_does_not_reopen_the_wheel() -> void:
	_open_wheel()
	_wheel.point(EXPLOSION_POINT)
	_wheel.press_cast()
	await wait_process_frames(3)

	assert_false(_wheel.is_open)
	assert_not_null(_wheel.charging_spell)
	_wheel.release_cast()


func test_the_crosshair_shows_only_while_charging_an_aimed_spell() -> void:
	var crosshair: Control = _wheel._crosshair

	_open_wheel()
	_wheel.point(EXPLOSION_POINT)
	_wheel.press_cast()

	assert_false(crosshair.visible, "the explosion aims by itself: no crosshair")

	_wheel.cancel_cast()
	_open_wheel()
	_wheel.point(_fireball_point)
	_wheel.press_cast()

	assert_true(crosshair.visible, "the fireball goes to the middle of the screen")
	assert_eq(crosshair.size, get_viewport().get_visible_rect().size, "and its cross is there")

	_wheel.release_cast()

	assert_false(crosshair.visible, "gone once the spell is out")


func test_every_spell_in_the_wheel_has_its_own_symbol() -> void:
	assert_eq(_wheel.spell_icons.size(), _wheel.spells.size())

	for icon in _wheel.spell_icons:
		assert_not_null(icon)


## These tests are about the wheel, not intelligence (test_hero_attributes): the hero gets what
## the dragon, the dearest spell, asks for.
func _learn_every_spell() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var asks: int = HeroAttributes.intelligence_for(&"DragonSpell") - HeroAttributes.START_LEVEL

	combat.unspent_points += asks
	combat.spend_points({HeroAttributes.Stat.INTELLIGENCE: asks})


func test_a_tap_during_contact_casts_once_on_release_of_the_pose() -> void:
	var fireball: FireballSpell = _player.get_node("FireballSpell")
	watch_signals(fireball)
	_player._fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_player._fighter.advance(0.28)
	HitFreeze.hold(_player, _player._model._animation_player, 65)
	_open_wheel()
	_wheel.point(_fireball_point)
	_wheel.press_cast()
	_wheel.release_cast()
	_wheel._physics_process(0.05)
	assert_signal_not_emitted(fireball, "charge_started")
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	_wheel._physics_process(0.02)
	_wheel._physics_process(0.02)
	assert_signal_emit_count(fireball, "charge_started", 1)
	assert_false(_player._fighter.is_attacking())
	assert_null(_wheel.charging_spell)


func test_a_tap_older_than_120_ms_cannot_cast_after_hitstop() -> void:
	var fireball: FireballSpell = _player.get_node("FireballSpell")
	var vitals: Vitals = _player.get_node("Vitals")
	var mana := vitals.value(Vitals.Pool.MANA)
	watch_signals(fireball)
	HitFreeze.hold(_player, _player._model._animation_player, 140)
	_open_wheel()
	_wheel.point(_fireball_point)
	_wheel.press_cast()
	_wheel.release_cast()
	_wheel._physics_process(0.119)
	assert_signal_not_emitted(fireball, "charge_started")
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	_wheel._physics_process(0.002)
	assert_signal_not_emitted(fireball, "charge_started")
	assert_almost_eq(vitals.value(Vitals.Pool.MANA), mana, 0.0001)


func test_the_next_fireball_cannot_charge_or_take_mana_during_the_throw() -> void:
	var ball: FireballSpell = _player.get_node("FireballSpell")
	var vitals: Vitals = _player.get_node("Vitals")
	_wheel._charge(ball)
	ball.charge_seconds = ball.top_seconds()
	autofree(ball._held_ball)
	_wheel.release_cast()
	var paid: float = vitals.value(Vitals.Pool.MANA)

	assert_false(_wheel.can_use(ball))
	_wheel._charge(ball)
	assert_null(_wheel.charging_spell)
	assert_eq(vitals.value(Vitals.Pool.MANA), paid)
	await wait_physics_frames(ceili(FireballSpell.THROW_SECONDS * 60.0) + 2)
	assert_true(_wheel.can_use(ball))
	_wheel._charge(ball)
	assert_true(ball.is_charging)
	_wheel.cancel_cast()
