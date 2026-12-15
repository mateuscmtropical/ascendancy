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


func test_the_xp_numbers_show_what_the_level_asks_for() -> void:
	var combat: PlayerCombat = _hud.combat

	assert_eq(_hud.xp_text(), "0 / 100 XP")

	combat.earn_xp(130.0)

	assert_eq(_hud.xp_text(), "30 / 200 XP", "the rest carries into level 2")
