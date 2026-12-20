extends GutTest
## A magia do dragão como quem joga a usa: toque, mira, desistir, um por vez, e o golpe.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")


## Um chão que só anota onde pediram para abrir.
class PreparedGround:
	extends Node3D

	var targets: Array[Vector3] = []

	func prepare_blast(target: Vector3, _blast_radius: float) -> void:
		targets.append(target)


var _player: PlayerController
var _spell: DragonSpell
var _wheel: SpellWheel
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var combat: PlayerCombat

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_spell = _player.get_node("DragonSpell")
	_wheel = _player.get_node("SpellWheel")
	_vitals = _player.get_node("Vitals")
	combat = _player.get_node("PlayerCombat")
	combat.attributes.set_level(
		HeroAttributes.Stat.INTELLIGENCE, HeroAttributes.MAX_LEVEL, combat.vitals
	)
	await wait_physics_frames(2)


func after_each() -> void:
	if is_instance_valid(_spell._effect):
		_spell._effect.free()


## Dono, 19/12: "tem que demorar mais pra conseguir fazer o casting dela".
func test_letting_go_before_the_cast_is_done_sends_nothing_and_is_free() -> void:
	watch_signals(_spell)
	_wheel.call(&"_charge", _spell)
	_spell.charge_seconds = DragonSpell.CAST_SECONDS - 0.2
	_wheel.release_cast()

	assert_signal_emitted(_spell, "fizzled")
	assert_signal_not_emitted(_spell, "released")
	assert_false(_spell.is_dragon_out())
	assert_eq(_vitals.value(Vitals.Pool.MANA), _vitals.maximum(Vitals.Pool.MANA))
	assert_gt(DragonSpell.CAST_SECONDS, 5.0)


## A mira anda com a vista de cima, trava, e o resto da conjuração se vê do ombro, para o céu.
func test_the_mouse_moves_the_area_until_the_aim_locks() -> void:
	var caster: SpellCaster = _player.get_node("SpellCaster")
	var drone: AimDrone = _player.get_node("AimDrone")
	var before: Vector3

	_spell.begin_charge()
	await wait_seconds(0.2)
	before = _spell.target_now()

	assert_true(drone.current)
	assert_eq(caster.take_mouse(Vector2(60.0, 0.0)), Vector2.ZERO)
	assert_gt(_spell.target_now().distance_to(before), 5.0)

	_spell.charge_seconds = DragonSpell.LOCK_SECONDS
	await wait_physics_frames(2)
	before = _spell.target_now()
	assert_eq(caster.take_mouse(Vector2(60.0, 0.0)), Vector2(60.0, 0.0), "the camera's again")
	assert_eq(_spell.target_now(), before)

	await wait_seconds(AimDrone.LOCKED_BACK_SECONDS + 0.2)
	assert_false(drone.current)
	assert_gt(_spell.aim_camera.pitch(), 0.3, "looking up at the circles")
	_spell.cancel()


func test_the_area_stays_within_reach() -> void:
	_spell.begin_charge()
	_spell.move_aim(Vector2(1.0e5, 0.0))
	assert_almost_eq(
		Vector2(_spell.target_now().x, _spell.target_now().z).length(),
		DragonSpell.FARTHEST_CAST,
		0.5
	)
	_spell.aim_offset = Vector2(5.0, 0.0)
	assert_almost_eq(
		Vector2(_spell.target_now().x, _spell.target_now().z).length(),
		DragonSpell.NEAREST_CAST,
		0.5
	)
	_spell.cancel()


func test_giving_up_costs_nothing_and_sends_nothing() -> void:
	watch_signals(_spell)
	_wheel.call(&"_charge", _spell)
	_wheel.cancel_cast()

	assert_signal_emitted(_spell, "fizzled")
	assert_signal_not_emitted(_spell, "released")
	assert_false(_spell.is_dragon_out())
	assert_eq(_vitals.value(Vitals.Pool.MANA), _vitals.maximum(Vitals.Pool.MANA))


func test_only_one_dragon_at_a_time_and_the_refused_one_is_free() -> void:
	_wheel.call(&"_charge", _spell)
	_spell.charge_seconds = DragonSpell.CAST_SECONDS
	_spell._gather()
	_wheel.release_cast()
	assert_almost_eq(
		_vitals.value(Vitals.Pool.MANA),
		_vitals.maximum(Vitals.Pool.MANA) - SpellWheel.MANA_BY_SPELL[&"DragonSpell"],
		0.01
	)

	_vitals.refill()
	_wheel.call(&"_charge", _spell)

	assert_null(_wheel.charging_spell, "the first dragon is still in the sky")
	assert_eq(_vitals.value(Vitals.Pool.MANA), _vitals.maximum(Vitals.Pool.MANA))


func test_it_lands_once_at_its_time_and_spares_the_caster() -> void:
	var blasts: Array[Impact] = []
	var clock: float = 0.0

	_spell.blasted.connect(func(impact: Impact) -> void: blasts.append(impact))
	_cast()

	while blasts.is_empty() and clock < DragonClock.GONE_AT:
		await get_tree().process_frame
		clock = _spell._effect.seconds

	assert_almost_eq(clock, DragonClock.IMPACT_AT, 0.1)
	assert_almost_eq(
		_spell._effect.snout_point(), _spell.target_now(), Vector3.ONE * 2.0, "face on the ground"
	)
	assert_eq(blasts[0].energy, DragonSpell.ENERGY)
	assert_eq(blasts[0].blast_radius, DragonSpell.BLAST_RADIUS)

	await wait_seconds(0.4)
	assert_eq(blasts.size(), 1, "a single blow")
	assert_eq(_vitals.value(Vitals.Pool.HEALTH), _vitals.maximum(Vitals.Pool.HEALTH))


func test_the_blow_is_full_in_the_middle_and_nothing_outside() -> void:
	var impact: Impact = GroundBlast.impact_at(
		Vector3.ZERO, DragonSpell.BLAST_RADIUS, DragonSpell.ENERGY
	)

	assert_almost_eq(
		impact.energy_at(impact.origin), DragonSpell.ENERGY, 0.01, "all of it in the middle"
	)
	assert_gt(impact.energy_at(Vector3(DragonSpell.BLAST_RADIUS, 0.0, 0.0)), 0.0)
	assert_eq(impact.energy_at(Vector3(impact.radius + 1.0, 0.0, 0.0)), 0.0)


func test_leaving_halfway_takes_the_dragon_along() -> void:
	var effect: DragonEffect

	_cast()
	effect = _spell._effect
	await wait_seconds(0.3)
	_player.remove_child(_spell)
	await wait_process_frames(2)

	assert_false(is_instance_valid(effect))
	_player.add_child(_spell)


## No vídeo v2 a chuva tocava tão alta quanto o estouro do dragão, e ele sumia nela. Chamado de
## volta no ar, o som volta também, em vez de calar esperando um golpe que não vem.
func test_the_rain_steps_back_while_it_flies_and_returns_if_called_off() -> void:
	var hearing: ExplosionHearing = add_child_autofree(ExplosionHearing.new())

	hearing.listen_to(_spell)
	_cast()
	await wait_seconds(0.3)
	assert_almost_eq(hearing.effects_db(), DragonSpell.FLIGHT_DIP_DB, 0.01)

	Destruction.restore_world(get_tree())
	await wait_seconds(ExplosionHearing.FIZZLE_RETURN_SECONDS + 0.2)
	assert_eq(hearing.phase, ExplosionHearing.Phase.IDLE)
	assert_eq(hearing.effects_db(), 0.0)


## Dono, 19/12: "faltou som na hora que ele sai do círculo mágico". O do ataque segue o mais alto.
func test_the_portal_and_the_roar_are_heard_as_it_leaves_the_circle() -> void:
	_cast()
	assert_true(_is_heard(DragonSpell.PORTAL_SOUND), "the portal tears open at once")
	assert_false(_is_heard(DragonSpell.EXIT_ROAR))

	await wait_seconds(DragonClock.EXIT_FROM + 0.1)
	assert_true(_is_heard(DragonSpell.EXIT_ROAR), "as the snout comes out")
	assert_lt(DragonSpell.EXIT_ROAR_DB, DragonSpell.ATTACK_ROAR_DB)


## As duas no ar disputavam a câmera e o silêncio.
func test_no_explosion_starts_while_the_dragon_flies() -> void:
	var explosion: ExplosionSpell = _player.get_node("ExplosionSpell")

	_player.get_node("Vitals").refill()
	assert_true(_wheel.can_use(explosion))
	_cast()
	_player.get_node("Vitals").refill()
	assert_false(_wheel.can_use(explosion))


func test_no_dragon_starts_between_the_release_and_the_blast_of_an_explosion() -> void:
	var explosion: ExplosionSpell = _player.get_node("ExplosionSpell")

	explosion.begin_charge()
	explosion.charge_seconds = ExplosionSpell.MIN_CHARGE_SECONDS
	explosion.release()
	_vitals.refill()
	assert_false(_wheel.can_use(_spell))

	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.2)
	_vitals.refill()
	assert_true(_wheel.can_use(_spell))


## Aberto já ao soltar, o chão vinha sem a conta da cratera, e as plantas iam uma a uma para o
## lugar depois do estouro (trancos de 139 ms).
func test_the_ground_opens_close_to_the_blow_and_never_for_a_called_off_dragon() -> void:
	var ground: PreparedGround = add_child_autofree(PreparedGround.new())

	ground.add_to_group(&"blast_ground")
	_cast()
	assert_eq(ground.targets.size(), 0, "not yet: the crater is still being worked out")
	await wait_seconds(DragonClock.IMPACT_AT - DragonSpell.GROUND_AHEAD_SECONDS + 0.2)
	assert_eq(ground.targets, [_spell.locked_target], "open before the blow")

	_spell._effect.free()
	_vitals.refill()
	_cast()
	await wait_seconds(0.3)
	Destruction.restore_world(get_tree())
	await wait_seconds(DragonClock.IMPACT_AT)
	assert_eq(ground.targets.size(), 1, "nothing opens for a dragon that will not land")


func test_restoring_the_world_calls_off_a_dragon_in_the_air() -> void:
	watch_signals(_spell)
	_cast()
	await wait_seconds(0.5)
	Destruction.restore_world(get_tree())

	assert_false(_spell.is_dragon_out())
	await wait_seconds(DragonClock.IMPACT_AT)
	assert_signal_not_emitted(_spell, "blasted")


func _cast() -> void:
	_spell.begin_charge()
	_finish_cast()


func _finish_cast() -> void:
	_spell.charge_seconds = DragonSpell.CAST_SECONDS
	_spell._gather()
	_spell.release()


func _is_heard(sound: AudioStream) -> bool:
	return get_tree().root.get_children().any(
		func(node: Node) -> bool: return node is AudioStreamPlayer3D and node.stream == sound
	)
