extends GutTest
## A âncora do rei goblin e a corrente dela: ele cai e ela sobe; quem volta com ele já vencido a
## acha solta; o puxão avisa a faixa, pega quem fica nela e erra quem sai ou pula.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const KIT: String = "res://art/dungeons/citadel_kit.glb"

var _hero: PlayerController
var _combat: PlayerCombat
var _boss: Boss


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_combat = _hero.get_node(^"PlayerCombat")
	_boss = Boss.new(&"floor_boss")
	_boss.prey = _hero
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.position = Vector3(0.0, 0.0, -8.0)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)


func test_it_rises_when_he_falls_and_goes_back_when_the_world_is_restored() -> void:
	var anchor: KingAnchor = _anchor()

	watch_signals(anchor)
	anchor.groan()
	assert_false(anchor.is_loose, "a segunda fase só a sacode")
	anchor.release()
	assert_true(anchor.is_loose)
	assert_eq(anchor.get_node(^"Anchor").position.y, 0.0, "só depois de ele acabar de cair")
	await wait_seconds(KingAnchor.AFTER_FALL + 3.4)
	assert_signal_emitted(anchor, "released")
	assert_almost_eq(anchor.get_node(^"Anchor").position.y, KingAnchor.JERKS[-1].x, 0.05)
	anchor.hold()
	assert_eq(anchor.get_node(^"Anchor").position.y, 0.0)


func test_who_comes_back_later_finds_it_loose() -> void:
	var anchor: KingAnchor = _anchor()

	anchor.show_loose()
	assert_gt(anchor.get_node(^"Anchor").position.y, 1.0)


func test_the_chain_bites_who_stays_on_the_line() -> void:
	var lash: ChainLash = ChainLash.draw(self, Vector3(0.0, 0.0, -14.0), 0.4, _boss)
	var full: float = _combat.vitals.value(Vitals.Pool.HEALTH)

	autofree(lash)
	assert_almost_eq(lash.seconds_to_hit(_hero.global_position), 0.4, 0.02)
	await wait_seconds(0.3)
	assert_eq(_combat.vitals.value(Vitals.Pool.HEALTH), full, "antes da hora ela só avisa")
	await wait_seconds(0.3)
	assert_lt(_combat.vitals.value(Vitals.Pool.HEALTH), full)


func test_a_step_aside_or_a_jump_is_enough() -> void:
	for spot: Vector3 in [Vector3(1.4, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)]:
		var full: float = _combat.vitals.value(Vitals.Pool.HEALTH)

		_hero.global_position = Vector3.ZERO
		autofree(ChainLash.draw(self, Vector3(0.0, 0.0, -14.0), 0.3, _boss))
		_hero.global_position = spot
		await wait_seconds(0.5)
		assert_eq(_combat.vitals.value(Vitals.Pool.HEALTH), full, "%s" % spot)


func _anchor() -> KingAnchor:
	var anchor: KingAnchor = KingAnchor.make(DungeonKit.of(KIT))

	add_child_autofree(anchor)

	return anchor
