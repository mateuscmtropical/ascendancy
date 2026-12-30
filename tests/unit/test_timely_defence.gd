extends GutTest
## Defender na hora: o escudo erguido no último instante segura tudo, desequilibra e abre o
## contragolpe; segurado de antes, vale como sempre; a rolada no último instante devolve estamina; e
## o golpe que pega em volta inteira não se apara.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _combat: PlayerCombat
var _boss: Boss


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_combat = _player.get_node(^"PlayerCombat")
	_boss = Boss.new(&"floor_boss")
	_boss.prey = _player
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_boss.global_position = _facing() * 2.4
	_boss.rotation.y = atan2(-_facing().x, -_facing().z)
	_boss._state = Boss.State.MOVE
	# Parado de escudo erguido, o corpo vira para a câmera; com a mira presa, para o alvo.
	_player.lock_facing = _facing()


func test_a_shield_raised_in_time_holds_it_all_and_unbalances() -> void:
	var poise: float = _boss._poise
	var full: float = _combat.vitals.value(Vitals.Pool.HEALTH)

	await wait_physics_frames(3)
	_combat.fighter.set_blocking(true)
	await wait_physics_frames(3)
	_boss._land(Vector4(0.0, 40.0, 3.5, 150.0), false)
	assert_eq(_combat.vitals.value(Vitals.Pool.HEALTH), full)
	assert_almost_eq(_boss._poise, poise - _boss._full_poise() * TimelyDefence.POISE_BY_GUARD, 0.5)
	assert_eq(TimelyDefence.scale_of(_player), TimelyDefence.COUNTER_SCALE)


func test_a_shield_held_from_before_works_as_ever() -> void:
	var full: float = _combat.vitals.value(Vitals.Pool.HEALTH)

	_combat.fighter.set_blocking(true)
	await wait_seconds(0.6)
	_boss._land(Vector4(0.0, 40.0, 3.5, 150.0), false)
	assert_lt(_combat.vitals.value(Vitals.Pool.HEALTH), full)
	assert_gt(
		_combat.vitals.value(Vitals.Pool.HEALTH), full - 20.0, "o escudo segurou a maior parte"
	)
	assert_eq(TimelyDefence.scale_of(_player), 1.0)


func test_blinking_the_shield_is_not_a_way_in() -> void:
	var full: float = _combat.vitals.value(Vitals.Pool.HEALTH)

	await wait_physics_frames(3)
	_combat.fighter.set_blocking(true)
	await wait_physics_frames(6)
	_combat.fighter.set_blocking(false)
	await wait_physics_frames(6)
	_combat.fighter.set_blocking(true)
	await wait_physics_frames(9)
	_boss._land(Vector4(0.0, 40.0, 3.5, 150.0), false)
	assert_lt(_combat.vitals.value(Vitals.Pool.HEALTH), full)


func test_a_blow_all_around_is_not_deflected() -> void:
	var full: float = _combat.vitals.value(Vitals.Pool.HEALTH)

	await wait_physics_frames(3)
	_combat.fighter.set_blocking(true)
	await wait_physics_frames(3)
	_boss._land(Vector4(0.0, 40.0, 3.5, 360.0), true)
	assert_lt(_combat.vitals.value(Vitals.Pool.HEALTH), full)


func test_a_roll_at_the_last_moment_pays_the_stamina_back() -> void:
	_combat.feel_fight(_boss)
	await wait_physics_frames(3)
	_combat.vitals.spend(Vitals.Pool.STAMINA, 30.0)
	_combat.dodge.start(_player.global_basis.x)
	await wait_physics_frames(3)

	var before: float = _combat.vitals.value(Vitals.Pool.STAMINA)

	_boss._land(Vector4(0.0, 40.0, 6.0, 360.0), true)
	assert_almost_eq(
		_combat.vitals.value(Vitals.Pool.STAMINA), before + TimelyDefence.STAMINA_BACK, 1.0
	)
	assert_true(_combat.timely.is_countering())


func test_a_broken_boss_takes_more() -> void:
	_boss.break_posture()
	assert_eq(_boss.state(), Boss.State.BROKEN)
	_boss.lose_poise(1.0)
	assert_eq(_boss.state(), Boss.State.BROKEN, "não quebra duas vezes seguidas")


func _facing() -> Vector3:
	return _combat.model.global_basis.z
