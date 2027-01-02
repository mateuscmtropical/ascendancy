extends GutTest
## O HUD do jogador no jeito do Genshin: vida com "atual/máximo" em cima da barra e o anel da
## estamina que só aparece gasta e some depois de encher; as barras ficam no canto de cima à
## esquerda.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hud: VitalsHud
var _vitals: Vitals


func before_each() -> void:
	var player: Node3D = PLAYER_SCENE.instantiate()

	add_child_autofree(player)
	_hud = player.get_node("VitalsHud")
	_vitals = player.get_node("Vitals")
	await wait_physics_frames(2)


func test_the_health_numbers_follow_the_vitals() -> void:
	var maximum: int = roundi(_vitals.maximum(Vitals.Pool.HEALTH))

	assert_eq(_hud.health_text(), "%d/%d" % [maximum, maximum])

	_vitals.take_damage(30.4)

	assert_eq(_hud.health_text(), "%d/%d" % [maximum - 30, maximum], "rounds up what is left")


func test_leveling_up_never_shows_health_over_the_maximum() -> void:
	var combat: PlayerCombat = _hud.combat
	var health: Vitals.Pool = Vitals.Pool.HEALTH

	for level in 6:
		combat.earn_xp(PlayerCombat.XP_PER_LEVEL * combat.level)

		var top: float = _vitals.maximum(health)

		assert_lte(_vitals.value(health), top, "level %d" % combat.level)
		assert_eq(top, roundf(top), "whole maximum at level %d" % combat.level)
		assert_eq(_hud.health_text(), "%d/%d" % [top, top], "level %d" % combat.level)


func test_the_stamina_ring_shows_only_while_spent() -> void:
	assert_eq(_hud.stamina_ring_opacity(), 0.0, "hidden while full")

	# Fora de luta a estamina é de graça (PlayerCombat.feel_fight liga o custo): aqui, em luta.
	_vitals.stamina_is_free = false
	_vitals.spend(Vitals.Pool.STAMINA, 40.0)
	await wait_seconds(0.1)

	assert_eq(_hud.stamina_ring_opacity(), 1.0, "shown when spent")

	_vitals.refill()
	await wait_seconds(VitalsHud.STAMINA_FULL_HOLD_SECONDS + VitalsHud.STAMINA_FADE_SECONDS + 0.2)

	assert_eq(_hud.stamina_ring_opacity(), 0.0, "fades out once full again")


func test_the_bars_sit_in_the_top_left_corner() -> void:
	var screen: Vector2 = Vector2(1920.0, 1080.0)
	var bar: Rect2 = _hud.health_bar_rect(screen)

	assert_lt(bar.position.x, screen.x * 0.1, "à esquerda")
	assert_lt(bar.position.y, screen.y * 0.1, "em cima")
	assert_lt(bar.end.x, screen.x * 0.5, "não passa do meio")


## Dono, 20/12: "eu cresci a de vida e a de mana cresceu junto".
func test_each_bar_grows_only_with_its_own_attribute() -> void:
	var screen: Vector2 = Vector2(1920.0, 1080.0)
	var panel: AdminPanel = _hud.get_parent().get_node("AdminPanel")
	var health: float = _hud.health_bar_rect(screen).size.x
	var mana: float = _hud.mana_bar_rect(screen).size.x

	panel.step("Health", 1)
	assert_gt(_hud.health_bar_rect(screen).size.x, health + 10.0, "one point is seen")
	assert_eq(_hud.mana_bar_rect(screen).size.x, mana)

	health = _hud.health_bar_rect(screen).size.x
	panel.step("Mana", 1)
	assert_gt(_hud.mana_bar_rect(screen).size.x, mana + 10.0)
	assert_eq(_hud.health_bar_rect(screen).size.x, health)


func test_the_bars_start_short_and_never_pass_the_middle_of_the_screen() -> void:
	var panel: AdminPanel = _hud.get_parent().get_node("AdminPanel")

	for screen: Vector2 in [
		Vector2(1920.0, 1080.0), Vector2(1280.0, 720.0), Vector2(1600.0, 1200.0)
	]:
		assert_lt(_hud.health_bar_rect(screen).end.x, screen.x * 0.2)

	panel.set_everything(true)

	for screen: Vector2 in [
		Vector2(1920.0, 1080.0), Vector2(1280.0, 720.0), Vector2(1600.0, 1200.0)
	]:
		assert_almost_eq(_hud.health_bar_rect(screen).end.x, screen.x * 0.5, 0.5)
		assert_almost_eq(_hud.mana_bar_rect(screen).end.x, screen.x * 0.5, 0.5)


func test_the_xp_numbers_show_what_the_level_asks_for() -> void:
	var combat: PlayerCombat = _hud.combat

	assert_eq(_hud.xp_text(), "0 / 100 XP")

	combat.earn_xp(130.0)

	assert_eq(_hud.xp_text(), "30 / 200 XP", "the rest carries into level 2")


func test_idle_hud_does_not_redraw_when_nothing_changes() -> void:
	var bars_before: int = _hud.bars_redraw_requests()
	var ring_before: int = _hud.stamina_redraw_requests()

	for _frame in 30:
		_hud._process(1.0 / 60.0)

	assert_eq(_hud.bars_redraw_requests(), bars_before)
	assert_eq(_hud.stamina_redraw_requests(), ring_before)


func test_spending_stamina_redraws_only_the_ring_and_stops_after_fading() -> void:
	var bars_before: int = _hud.bars_redraw_requests()
	var ring_before: int = _hud.stamina_redraw_requests()
	var ring_after_fade: int

	_vitals.stamina_is_free = false
	_vitals.spend(Vitals.Pool.STAMINA, 40.0)
	_hud._process(1.0 / 60.0)

	assert_eq(_hud.bars_redraw_requests(), bars_before, "barras não redesenham pela estamina")
	assert_gt(_hud.stamina_redraw_requests(), ring_before, "anel aparece na hora")

	_vitals.refill()
	_hud._process(VitalsHud.STAMINA_FULL_HOLD_SECONDS + VitalsHud.STAMINA_FADE_SECONDS + 0.1)
	ring_after_fade = _hud.stamina_redraw_requests()

	for _frame in 20:
		_hud._process(1.0 / 60.0)

	assert_eq(_hud.stamina_redraw_requests(), ring_after_fade, "anel some e para de redesenhar")
	assert_eq(_hud.bars_redraw_requests(), bars_before)


func test_health_damage_and_xp_redraw_bars_until_settled() -> void:
	var bars_before: int
	var bars_after_settle: int

	_vitals.take_damage(40.0)
	bars_before = _hud.bars_redraw_requests()
	_hud._process(0.1)

	assert_gt(_hud.bars_redraw_requests(), bars_before, "dano redesenha a barra")

	_hud._process(VitalsHud.TRAIL_HOLD_SECONDS + 2.0)
	bars_after_settle = _hud.bars_redraw_requests()

	for _frame in 20:
		_hud._process(1.0 / 60.0)

	assert_eq(_hud.bars_redraw_requests(), bars_after_settle, "parado depois do rastro assentar")

	_hud.combat.earn_xp(25.0)
	_hud._process(1.0 / 60.0)

	assert_gt(_hud.bars_redraw_requests(), bars_after_settle, "XP novo redesenha a barra")


## With the bar nearly empty the capsule is narrower than it is high.
func test_a_nearly_empty_bar_is_still_a_shape_the_engine_can_draw() -> void:
	for width: float in [1.0, 2.5, 7.0, 13.9, 14.0, 14.2, 80.0]:
		var outline: PackedVector2Array = _hud._capsule_outline(Rect2(20.0, 30.0, width, 14.0))

		assert_gt(Geometry2D.triangulate_polygon(outline).size(), 0, "%.1f px wide" % width)


func test_xp_bar_at_the_last_level() -> void:
	_hud.combat.set_level(450)
	_hud.combat.earn_xp(44999.0)
	assert_eq(_hud.xp_text(), "44999 / 45000 XP")
	assert_lte(_hud._text_width(_hud.xp_text(), VitalsHud.XP_TEXT_SIZE), VitalsHud.XP_WIDTH)
	_hud.combat.earn_xp(1.0)
	assert_eq(_hud.xp_text(), "Max level")
	assert_eq(_hud.combat.xp_share(), 1.0)


func test_capsule_points_match_the_reference_at_all_aspect_ratios() -> void:
	for width: float in [0.0, 0.5, 16.0, 79.25, 140.0, 500.0]:
		for height: float in [1.0, 12.0, 32.75]:
			var rect := Rect2(-7.5, 89.4, width, height)
			var radius := minf(width * 0.49, height * 0.5)
			var reference := PackedVector2Array()

			for is_left in [false, true]:
				var x: float = rect.position.x + radius if is_left else rect.end.x - radius
				var center := Vector2(x, rect.get_center().y)
				var start: float = PI * 0.5 if is_left else -PI * 0.5
				for index in VitalsHud.CAP_POINTS + 1:
					var angle := start + PI * index / VitalsHud.CAP_POINTS
					reference.append(center + Vector2(cos(angle), sin(angle)) * radius)

			assert_eq(_hud._capsule_outline(rect).to_byte_array(), reference.to_byte_array())
