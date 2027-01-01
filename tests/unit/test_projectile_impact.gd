extends GutTest
## Real physics layer, shot and receivers. Advance the projectile in one long step
## to catch tunnelling, and inspect the same tick, before the timers advance.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const BALL: PackedScene = preload("res://features/combat/fireball.tscn")

var world: Node3D
var hero: PlayerController
var enemy: Creature
var combat: PlayerCombat
var front: Vector3
var hits: Array[float] = []


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	hero = PLAYER.instantiate()
	world.add_child(hero)
	hero.set_physics_process(false)
	combat = hero.get_node("PlayerCombat")
	hits.clear()
	combat.hurt.connect(func(damage: float, _at: Vector3) -> void: hits.append(damage))
	front = combat.model.global_basis.z.normalized()
	enemy = Creature.new()
	enemy.species = Creature.Species.GOBLIN
	enemy.prey = hero
	enemy.position = front * 6.0
	enemy.group = [enemy]
	enemy.ground = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(enemy)
	enemy.set_physics_process(false)
	await wait_physics_frames(2)


func _arrow(energy: float = 20.0) -> CreatureArrow:
	CreatureArrow.loose(enemy, enemy.position + Vector3.UP, Vector3.UP, energy)
	var shot: CreatureArrow = world.get_child(-1)
	shot._physics_process(0.25)
	return shot


func _floor() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(60.0, 1.0, 60.0)
	ground.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)


func _pair(source: Node, target: Node, first: int, second: int) -> void:
	for who: Node in [source, target]:
		assert_true(HitFreeze.is_held(who))
		if HitFreeze.is_held(who):
			var timer: SceneTreeTimer = who.get_meta(HitFreeze.HOLD)
			assert_eq(roundi(timer.time_left * 1000), first if who == source else second)
	assert_false(HitFreeze.is_held(world))
	assert_eq(Engine.time_scale, 1.0)


func _flashed() -> bool:
	for mesh: MeshInstance3D in combat.model.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay == ShotContact.white():
			return true
	return false


func test_arrow_stops_tip_first_and_flashes_in_contact_tick() -> void:
	var arrow: CreatureArrow = _arrow()
	assert_eq(hits.size(), 1)
	assert_true(_flashed())
	assert_true(combat.camera.impulse.is_running())
	assert_true(combat.stagger._direction.is_equal_approx(-front))
	_pair(enemy, hero, 65, 85)
	assert_gt(arrow.global_position.dot(front), ArcheryKit.ARROW_LENGTH * CreatureArrow.SIZE * 0.5)
	assert_false(arrow.is_queued_for_deletion())
	await wait_seconds(0.18)
	assert_false(_flashed())
	assert_eq(hits.size(), 1)


func test_shield_rebounds_outwards() -> void:
	(hero.get_node("WeaponHands") as WeaponHands).set_armed(true)
	combat.fighter.set_blocking(true)
	var arrow: CreatureArrow = _arrow()
	_pair(enemy, hero, 80, 90)
	assert_true(combat.stagger._is_guard_slide)
	var at: Vector3 = arrow.position
	arrow._physics_process(0.045)
	assert_gt((arrow.position - at).dot(front), 0.0)
	assert_eq(hits.size(), 1)


func test_no_splash_from_a_missed_arrow() -> void:
	hero.position = front.cross(Vector3.UP) * 0.65
	await wait_physics_frames(2)
	_arrow()
	assert_true(hits.is_empty())
	assert_false(HitFreeze.is_held(hero))


func test_a_dodged_arrow_goes_on_and_no_longer_hurts() -> void:
	combat.dodge.start(front)
	var arrow: CreatureArrow = _arrow()
	assert_true(hits.is_empty())
	assert_false(arrow.is_queued_for_deletion())
	assert_lt(arrow.global_position.dot(front), 0.0, "it went by")
	assert_true(arrow._is_spent)
	assert_false(_flashed())
	assert_false(HitFreeze.is_held(enemy))


func test_a_missed_arrow_stands_in_the_ground() -> void:
	hero.position = front.cross(Vector3.UP) * 3.0
	_floor()
	await wait_physics_frames(2)
	CreatureArrow.loose(enemy, enemy.position + Vector3.UP, Vector3.UP, 20.0)
	var arrow: CreatureArrow = world.get_child(-1)
	for step in 90:
		if arrow.is_physics_processing():
			arrow._physics_process(1.0 / 60.0)
	assert_false(arrow.is_physics_processing(), "it stopped")
	assert_almost_eq(arrow.to_global(Vector3.BACK * CreatureArrow.HALF).y, -0.1, 0.12)
	assert_true(hits.is_empty())
	assert_false(arrow.is_queued_for_deletion())


func test_the_arrow_goes_with_the_body() -> void:
	var arrow: CreatureArrow = _arrow()
	var at: Vector3 = arrow.global_position
	assert_true(arrow.get_parent() is BoneAttachment3D)
	hero.position += front.cross(Vector3.UP) * 2.0
	assert_almost_eq(arrow.global_position.distance_to(at), 2.0, 0.1)


func test_light_orb_and_heavy_shard() -> void:
	var orb: ArmorSpells = ArmorSpells.loose(enemy, 5.0)
	orb._physics_process(2.0)
	_pair(enemy, hero, 35, 50)
	assert_true(_flashed())
	CreatureArrow.loose(enemy, enemy.position + Vector3.UP, Vector3.UP, 65.0, SphereMesh.new())
	var shard: CreatureArrow = world.get_child(-1)
	shard._physics_process(0.25)
	_pair(enemy, hero, 110, 140)
	assert_true(shard.is_queued_for_deletion())
	assert_eq(hits.size(), 2)


func test_fireball_holds_hero_and_target_only_on_contact() -> void:
	var ball: Fireball = BALL.instantiate()
	world.add_child(ball)
	ball.caster = hero.get_node("FireballSpell")
	assert_false(HitFreeze.is_held(hero))
	var hit: Impact = Impact.new(
		enemy.position + Vector3.UP * 0.7, front, 2.0, FireballSpell.MIN_ENERGY
	)
	enemy.take_world_impact(hit, ball)
	_pair(hero, enemy, 35, 50)
	assert_true(combat.camera.impulse.is_running())
	assert_false(HitFreeze.is_held(ball))


func _blooms() -> Array[Node]:
	return world.get_children().filter(func(node: Node) -> bool: return node is ShotBloom)


func _lights() -> Array[Node]:
	return world.get_children().filter(func(node: Node) -> bool: return node is OmniLight3D)


func test_the_hit_opens_wider_than_the_hero_and_stays_in_the_air() -> void:
	_arrow()
	assert_eq(_blooms().size(), 1)
	assert_eq(_lights().size(), 1)
	assert_gt(ShotBloom.FLARE_METRES, 2.0, "wider than he is")
	var grains: int = 0
	for emitter: CPUParticles3D in _blooms()[0].find_children("*", "CPUParticles3D", true, false):
		grains += emitter.amount
	assert_gt(grains, 80)
	await wait_seconds(0.6)
	assert_eq(_blooms().size(), 1, "the embers outlive the flash")
	await wait_seconds(ShotBloom.LIFE_SECONDS)
	assert_true(_blooms().is_empty())
	assert_true(_lights().is_empty())


func test_the_orb_lights_its_way_and_opens_once() -> void:
	var orb: ArmorSpells = ArmorSpells.loose(enemy, 5.0)
	assert_eq(orb.find_children("*", "OmniLight3D", true, false).size(), 1)
	assert_gte(orb.find_children("*", "CPUParticles3D", true, false).size(), 2)
	orb._physics_process(2.0)
	assert_eq(_blooms().size(), 1, "the body and the orb do not open twice")


func test_the_shield_and_the_shard_open_too() -> void:
	(hero.get_node("WeaponHands") as WeaponHands).set_armed(true)
	combat.fighter.set_blocking(true)
	_arrow()
	assert_eq(_blooms().size(), 1)
	combat.fighter.set_blocking(false)
	CreatureArrow.loose(enemy, enemy.position + Vector3.UP, Vector3.UP, 20.0, SphereMesh.new())
	(world.get_child(-1) as CreatureArrow)._physics_process(0.25)
	assert_eq(_blooms().size(), 2)


func _stains() -> Array[Node]:
	return world.get_children().filter(func(node: Node) -> bool: return node is SlimeSplat)


func test_a_glob_leaves_the_ground_wet_and_it_dries() -> void:
	_floor()
	await wait_physics_frames(2)
	BogGlob.fling(enemy, enemy.position + Vector3.UP, hero.position, Vector2(0.2, 20.0))
	await wait_seconds(0.4)
	var stains: Array[Node] = _stains()
	assert_eq(stains.size(), SlimeSplat.ROUND + 1)
	for stain: SlimeSplat in stains:
		assert_almost_eq(stain.global_position.y, SlimeSplat.OVER_GROUND, 0.02)
	await wait_seconds(SlimeSplat.SECONDS.y)
	assert_true(_stains().is_empty())


func test_steel_flashes_him_white_and_light_in_its_own_colour() -> void:
	_arrow()
	assert_eq(ShotContact.white().shader, CreatureFlinch.FLASH_SHADER)
	await wait_seconds(0.2)
	ArmorSpells.loose(enemy, 5.0)._physics_process(2.0)
	assert_true(_flashed())
	assert_eq(ShotContact.white().shader, ShotContact.STING_SHADER, "his clothes stay in sight")
	assert_eq(ShotContact.white().get_shader_parameter(&"tint"), ArmorSpells.COLOR)


func test_a_shot_in_the_air_outlives_the_hero() -> void:
	var orb: ArmorSpells = ArmorSpells.loose(enemy, 5.0)
	CreatureArrow.loose(enemy, enemy.position + Vector3.UP, Vector3.UP, 20.0)
	var arrow: CreatureArrow = world.get_child(-1)
	BogGlob.fling(enemy, enemy.position + Vector3.UP, hero.position, Vector2(0.1, 20.0))
	hero.free()
	for step in 12:
		orb._physics_process(1.0 / 60.0)
		arrow._physics_process(1.0 / 60.0)
	await wait_seconds(0.3)
	assert_true(hits.is_empty())


func test_the_goblin_aims_ahead_of_who_walks() -> void:
	var still: Vector3 = CreatureArcher.aim_at(enemy)

	assert_almost_eq(still, hero.global_position + Vector3.UP, Vector3.ONE * 0.01)
	hero.velocity = Vector3(5.0, 9.0, 0.0)

	var ahead: Vector3 = CreatureArcher.aim_at(enemy) - still

	assert_gt(ahead.x, 0.3, "adiante do passo dele")
	assert_lt(ahead.x, 5.0 * 6.1 / CreatureArrow.SPEED, "mas menos que o passo inteiro")
	assert_almost_eq(ahead.y, 0.0, 0.001, "um pulo não o engana")
