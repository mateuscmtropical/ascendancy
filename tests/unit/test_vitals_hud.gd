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
	assert_gt(_hud.health_bar_rect(screen).size.x, health + 15.0, "one point is seen")
	assert_eq(_hud.mana_bar_rect(screen).size.x, mana)

	health = _hud.health_bar_rect(screen).size.x
	panel.step("Mana", 1)
	assert_gt(_hud.mana_bar_rect(screen).size.x, mana + 15.0)
	assert_eq(_hud.health_bar_rect(screen).size.x, health)


func test_the_bars_start_short_and_never_pass_the_middle_of_the_screen() -> void:
	var panel: AdminPanel = _hud.get_parent().get_node("AdminPanel")

	for screen: Vector2 in [
		Vector2(1920.0, 1080.0), Vector2(1280.0, 720.0), Vector2(1600.0, 1200.0)
	]:
		assert_lt(_hud.health_bar_rect(screen).end.x, screen.x * 0.2)

	panel.step("Health", HeroAttributes.MAX_LEVEL)
	panel.step("Mana", HeroAttributes.MAX_LEVEL)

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
