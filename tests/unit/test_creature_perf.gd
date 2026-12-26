extends GutTest
## Regressões de custo por quadro e por golpe nas criaturas (Creature, CreatureShape, CreatureBody).

const FLAT_GROUND: float = 0.0

var _arena: Node3D
var _prey: Node3D


func before_each() -> void:
	# Os efeitos de impacto e a queda do lobo deixam nós no cenário.
	_arena = add_child_autofree(Node3D.new())
	_prey = Node3D.new()
	_arena.add_child(_prey)


func test_creature_blows_far_hits_and_dead_mobs_skip_capsule_math() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(10.0, 0.0, 0.0))
	var other: Creature = _spawn(Creature.Species.BOAR, Vector3(11.0, 0.0, 0.0))
	var fire: Fireball = autofree(Fireball.new())
	var before: int = CreatureShape.point_toward_calls()
	var health_before: float = wolf.vitals.value(Vitals.Pool.HEALTH)

	wolf.take_world_impact(_blow_at(wolf, 40.0), other)
	assert_eq(CreatureShape.point_toward_calls(), before, "golpe de bicho sai cedo")

	wolf.take_world_impact(Impact.new(Vector3(60.0, 1.0, 0.0), Vector3.FORWARD, 1.0, 80.0), _prey)
	assert_eq(CreatureShape.point_toward_calls(), before, "golpe longe sai cedo")

	wolf.take_world_impact(Impact.new(Vector3(2.0, 1.0, 0.0), Vector3.FORWARD, 1.0, 200.0), fire)
	assert_eq(CreatureShape.point_toward_calls(), before, "susto sem medir cápsula")
	assert_eq(wolf.mood(), Creature.Mood.NOTICE, "bola de fogo perto ainda assusta")

	wolf.take_world_impact(_blow_at(wolf, 30.0), _prey)
	assert_gt(CreatureShape.point_toward_calls(), before, "golpe perto mede a cápsula")
	assert_lt(wolf.vitals.value(Vitals.Pool.HEALTH), health_before, "dano segue igual")

	wolf.take_world_impact(_blow_at(wolf, 999.0), _prey)
	before = CreatureShape.point_toward_calls()
	wolf.take_world_impact(_blow_at(wolf, 40.0), _prey)
	assert_eq(CreatureShape.point_toward_calls(), before, "morto sai cedo")


func test_head_pose_is_skipped_when_far_and_updates_when_bar_or_crystal_appears() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var body: CreatureBody = add_child_autofree(CreatureBody.new())
	var reads_before: int

	camera.position = Vector3(0.0, 0.0, CreatureBody.CRYSTAL_FOLLOW_DISTANCE + 20.0)
	camera.make_current()
	body.build(Creature.Species.WOLF, false)
	reads_before = body._head_pose_reads

	for _tick in 20:
		body.follow(1.0 / 60.0, 1.0, 0.0, 1.0)

	assert_eq(body._head_pose_reads, reads_before, "longe e sem barra não lê a cabeça")

	body.mark(true)
	assert_eq(body._head_pose_reads, reads_before + 1, "barra acende e já acerta a cabeça")

	body.mark(false)
	reads_before = body._head_pose_reads
	body.follow(1.0 / 60.0, 1.0, 0.0, 1.0)
	assert_eq(body._head_pose_reads, reads_before, "desmarcado longe volta a pular")

	camera.position = Vector3(0.0, 0.0, KarmaCrystal.SHOWN_UP_TO * 0.5)
	body.follow(1.0 / 60.0, 1.0, 0.0, 1.0)
	assert_gt(body._head_pose_reads, reads_before, "perto do cristal volta a acompanhar")


func test_still_creature_skips_transform_writes_and_still_follows_crater_ground() -> void:
	var floor_height: Array[float] = [FLAT_GROUND]
	var boar: Creature = Creature.new()
	var spy: TransformSpy = TransformSpy.new()

	# Perto: de longe ele acompanha o chão aos poucos (CreatureEase).
	_prey.position = Vector3(CreatureEase.AWAKE - 5.0, 0.0, 0.0)
	boar.species = Creature.Species.BOAR
	boar.prey = _prey
	boar.ground = func(_x: float, _z: float) -> float: return floor_height[0]
	boar.group = [boar]
	add_child_autofree(boar)
	boar.set_physics_process(false)
	boar._wander_pause = 60.0
	boar._physics_process(1.0 / 60.0)
	boar.add_child(spy)
	await wait_process_frames(1)
	spy.changes = 0

	for _tick in 30:
		boar._physics_process(1.0 / 60.0)

	await wait_process_frames(1)
	assert_eq(spy.changes, 0, "parado no chão igual não reescreve global_position")

	floor_height[0] = -3.5
	boar._physics_process(1.0 / 60.0)
	await wait_process_frames(1)
	assert_almost_eq(boar.global_position.y, -3.5, 0.001, "acompanha cratera abrindo")
	assert_eq(spy.changes, 1)

	floor_height[0] = FLAT_GROUND
	boar._physics_process(1.0 / 60.0)
	await wait_process_frames(1)
	assert_almost_eq(boar.global_position.y, FLAT_GROUND, 0.001, "acompanha cratera sarando")
	assert_eq(spy.changes, 2)


## Sem ninguém com elas na mão, cada bandido lia do disco as armas, e o chefe as peças de ferro.
func test_what_a_bandit_wears_and_holds_is_read_from_the_disk_only_once() -> void:
	var worn: Array = BanditChiefModel.PIECES.map(
		func(piece: StringName) -> String: return PlayerOutfit.WORN_PATH % [piece, "male"]
	)

	worn.append(WeaponHands.WEAPON_PATH % BanditChiefModel.AXE)
	worn.append(WeaponHands.WEAPON_PATH % WeaponHands.MAIN_WEAPON)

	for species: Creature.Species in [Creature.Species.BANDIT, Creature.Species.BANDIT_CHIEF]:
		var body: CreatureBody = CreatureBody.new()

		add_child(body)
		body.build(species, false)
		body.free()

	assert_eq(
		worn.filter(func(path: String) -> bool: return not ResourceLoader.has_cached(path)), []
	)


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	_arena.add_child(creature)

	return creature


func _blow_at(creature: Creature, energy: float) -> Impact:
	var lift: float = CreatureStats.BODY_BY_SPECIES[creature.species].x
	var center: Vector3 = creature.global_position + Vector3.UP * lift

	return Impact.new(center, Vector3.FORWARD, 1.0, energy)


class TransformSpy:
	extends Node3D
	var changes: int = 0

	func _ready() -> void:
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			changes += 1
