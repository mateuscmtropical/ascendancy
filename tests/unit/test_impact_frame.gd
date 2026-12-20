extends GutTest
## Quadro de impacto da explosão cheia (ImpactFrame) e o raio branco-quente plantado antes dele: a
## ordem e os tempos medidos na referência (A no estouro, B 4 quadros depois, mundo de volta em
## ~0,36 s), só na carga cheia, no tempo real durante a parada do estrondo, abaixo do HUD, nada no
## cancelamento, e o creme suave de reduzir clarões.

## Quadro de 30 fps: A e B duram 4 quadros cada na referência.
const FRAME_30_FPS: float = 1.0 / 30.0
const WHEEL_LAYER: int = 5

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	Engine.time_scale = 1.0
	GameSettings.choose(GameSettings.Setting.REDUCE_FLASHES, 0)


func test_a_starts_on_the_blast_b_four_frames_later_and_the_world_returns_after() -> void:
	assert_eq(ImpactFrame.phase_at(0.0), 0.0, "A starts on the blast")
	assert_almost_eq(ImpactFrame.A_SECONDS, 4.0 * FRAME_30_FPS, 0.001, "A lasts 4 frames")
	assert_almost_eq(ImpactFrame.B_SECONDS, 4.0 * FRAME_30_FPS, 0.001, "B lasts 4 frames")
	assert_lt(ImpactFrame.phase_at(0.13), 1.0, "still A at +0.13 s")
	assert_between(ImpactFrame.phase_at(0.14), 1.0, 2.0, "B at +0.14 s")
	assert_between(ImpactFrame.phase_at(0.25), 1.0, 2.0, "still B at +0.25 s")
	assert_between(ImpactFrame.phase_at(0.3), 2.0, 3.0, "the cream fades at +0.3 s")
	assert_between(ImpactFrame.total_seconds(), 0.26, 0.36, "the world is back by +0.36 s")
	assert_eq(ImpactFrame.phase_at(0.37), ImpactFrame.NO_PHASE, "gone after")
	assert_eq(ImpactFrame.phase_at(-0.01), ImpactFrame.NO_PHASE, "nothing before the blast")


## O do dragão pula o creme: o corpo dele ainda está entrando no chão.
func test_the_dragon_frame_is_brief() -> void:
	assert_between(ImpactFrame.brief_phase_at(0.0), 0.4, 0.6, "half way into A")
	assert_between(ImpactFrame.brief_phase_at(0.07), 2.0, 3.0, "A goes straight to the fade")
	assert_eq(ImpactFrame.brief_phase_at(0.17), ImpactFrame.NO_PHASE, "gone")
	assert_eq(ImpactFrame.brief_phase_at(-0.01), ImpactFrame.NO_PHASE)


func test_only_the_full_charge_stops_the_world() -> void:
	assert_true(ImpactFrame.shows_for(ExplosionSpell.MAX_ENERGY), "full charge")
	assert_true(ImpactFrame.shows_for(ExplosionSpell.MAX_BOOM_ENERGY), "from the giant boom up")
	assert_false(ImpactFrame.shows_for(ExplosionSpell.MAX_BOOM_ENERGY - 1.0), "just below")
	assert_false(
		ImpactFrame.shows_for(ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS / 2.0)),
		"half charge"
	)
	assert_false(ImpactFrame.shows_for(ExplosionSpell.MIN_ENERGY), "short tap")


func test_a_full_blast_shows_a_then_hides_and_stops_processing() -> void:
	var frame: ImpactFrame = _frame(_spell())

	frame.explosion_spell.blasted.emit(_impact(ExplosionSpell.MAX_ENERGY))

	assert_true(frame.is_showing(), "shows on the blast")
	assert_lt(frame.current_phase(), 1.0, "quadro A first")

	await wait_seconds(ImpactFrame.total_seconds() + 0.15)

	assert_false(frame.is_showing(), "hidden after")
	assert_false(frame.is_running(), "nothing runs outside the frame")


func test_weaker_blasts_show_nothing() -> void:
	var frame: ImpactFrame = _frame(_spell())

	frame.explosion_spell.blasted.emit(
		_impact(ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS / 2.0))
	)
	await wait_process_frames(2)

	assert_false(frame.is_showing())


func test_the_frame_runs_on_real_time_during_the_hit_stop() -> void:
	var frame: ImpactFrame = _frame(_spell())
	var started: int

	await wait_process_frames(1)
	frame.explosion_spell.blasted.emit(_impact(ExplosionSpell.MAX_ENERGY))
	Engine.time_scale = 0.05
	started = Time.get_ticks_usec()

	# Em 0,2 s reais o jogo andou só 0,01 s: o quadro tem de estar no B, não ainda no A.
	while Time.get_ticks_usec() - started < 200000:
		await get_tree().process_frame

	assert_true(frame.is_showing(), "still on screen")
	assert_gt(frame.current_phase(), 1.0, "past quadro A on real time")

	while Time.get_ticks_usec() - started < 600000:
		await get_tree().process_frame

	assert_false(frame.is_showing(), "gone on real time, not stretched by the stop")


func test_the_hud_stays_above_the_frame_and_the_frame_above_the_tint() -> void:
	var frame: ImpactFrame = _frame(_spell())

	assert_lt(frame.layer, WHEEL_LAYER, "the spell wheel and the rest of the HUD stay visible")
	assert_gt(frame.layer, SpellGrade.GRADE_LAYER, "the frame covers the scene tint")


func test_the_player_scene_stacks_tint_frame_and_hud_in_order() -> void:
	var player: Node = load("res://features/player/player.tscn").instantiate()
	var grade: CanvasLayer = player.get_node("SpellGrade")
	var frame: CanvasLayer = player.get_node("ImpactFrame")

	_stage.add_child(player)

	assert_lt(grade.layer, frame.layer)
	assert_lt(frame.layer, (player.get_node("SpellWheel") as CanvasLayer).layer)
	assert_eq((frame as ImpactFrame).explosion_spell, player.get_node("ExplosionSpell"))


func test_cancelling_or_fizzling_the_charge_shows_nothing() -> void:
	var spell: ExplosionSpell = _spell()
	var frame: ImpactFrame = _frame(spell)

	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.cancel()
	await wait_process_frames(2)

	assert_false(frame.is_showing(), "cancel")

	spell.begin_charge()
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.1)

	assert_false(frame.is_showing(), "fizzle")


func test_a_released_full_charge_shows_the_frame_only_at_the_blast() -> void:
	var spell: ExplosionSpell = _spell()
	var frame: ImpactFrame = _frame(spell)

	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	await wait_process_frames(2)
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS * 0.8)

	assert_false(frame.is_showing(), "the planted strike stays on screen during the hush")

	await wait_seconds(ExplosionSpell.HUSH_SECONDS * 0.2 + 0.1)

	assert_true(frame.is_showing(), "the frame comes with the blast")


func test_reduced_flashes_only_fade_a_soft_cream() -> void:
	var frame: ImpactFrame = _frame(_spell())

	GameSettings.choose(GameSettings.Setting.REDUCE_FLASHES, 1)
	frame.explosion_spell.blasted.emit(_impact(ExplosionSpell.MAX_ENERGY))
	await wait_process_frames(1)

	assert_true(frame.is_showing(), "a soft cream instead")
	assert_eq(ImpactFrame.soft_phase_at(0.0), 1.0, "cream, never quadro A")
	assert_lt(ImpactFrame.soft_cover_at(ImpactFrame.SOFT_SECONDS * 0.5), 0.6, "never opaque")
	assert_eq(ImpactFrame.soft_cover_at(ImpactFrame.SOFT_SECONDS), 0.0, "gone in 0.2 s")

	await wait_seconds(ImpactFrame.SOFT_SECONDS + 0.1)

	assert_false(frame.is_showing())


func test_the_full_strike_turns_white_hot_and_lights_a_ring_where_it_lands() -> void:
	var effect: ExplosionEffect = _effect()
	var ring: Decal = effect.get_node("StrikeRing")
	var strike: MeshInstance3D = effect.get_node("Strike")
	var full_width: float = ExplosionEffect.STRIKE_WIDTH
	var fall: float = ExplosionSpell.HUSH_SECONDS * ExplosionEffect.STRIKE_LAND_SHARE

	effect.play_strike(ExplosionSpell.MAX_ENERGY, ExplosionSpell.HUSH_SECONDS, true)

	assert_false(ring.visible, "no ring while it falls")

	await wait_seconds(fall + 0.06)

	assert_true(ring.visible, "a white ring where it landed")
	assert_almost_eq(strike.get_instance_shader_parameter(&"white_hot"), 1.0, 0.01, "white-hot")
	assert_lt(strike.scale.x, full_width * 0.5, "thin")

	effect.play_blast(ExplosionSpell.MAX_ENERGY)
	await wait_seconds(ExplosionEffect.STRIKE_RING_FADE_SECONDS + 0.1)

	assert_false(ring.visible, "the ring goes out with the blast")


func test_a_weaker_strike_stays_lava_without_a_ring() -> void:
	var effect: ExplosionEffect = _effect()
	var fall: float = ExplosionSpell.HUSH_SECONDS * ExplosionEffect.STRIKE_LAND_SHARE

	effect.play_strike(
		ExplosionSpell.energy_for(ExplosionSpell.FULL_CHARGE_SECONDS / 2.0),
		ExplosionSpell.HUSH_SECONDS
	)
	await wait_seconds(fall + 0.06)

	assert_false((effect.get_node("StrikeRing") as Decal).visible)
	assert_eq(
		(effect.get_node("Strike") as MeshInstance3D).get_instance_shader_parameter(&"white_hot"),
		0.0
	)


func _impact(energy: float) -> Impact:
	return Impact.new(Vector3.ZERO, Vector3.DOWN, 1.0, energy)


func _effect() -> ExplosionEffect:
	var effect: ExplosionEffect = ExplosionSpell.EFFECT_SCENE.instantiate()

	_stage.add_child(effect)

	return effect


func _spell() -> ExplosionSpell:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var body: Node3D = Node3D.new()
	var spell: ExplosionSpell = ExplosionSpell.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)
	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


func _frame(spell: ExplosionSpell) -> ImpactFrame:
	var frame: ImpactFrame = ImpactFrame.new()

	frame.explosion_spell = spell
	_stage.add_child(frame)

	return frame
