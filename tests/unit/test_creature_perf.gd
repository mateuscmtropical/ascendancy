extends GutTest
## Regressões de custo por quadro e por golpe nas criaturas (Creature, CreatureShape, CreatureBody).

const FLAT_GROUND: float = 0.0

var _prey: Node3D


func before_each() -> void:
	_prey = add_child_autofree(Node3D.new())


func test_creature_blows_far_hits_and_dead_mobs_skip_capsule_math() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(10.0, 0.0, 0.0))
	var other: Creature = _spawn(Creature.Species.BOAR, Vector3(11.0, 0.0, 0.0))
	var fire: Fireball = add_child_autofree(Fireball.new())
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


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _blow_at(creature: Creature, energy: float) -> Impact:
	var lift: float = CreatureStats.BODY_BY_SPECIES[creature.species].x
	var center: Vector3 = creature.global_position + Vector3.UP * lift

	return Impact.new(center, Vector3.FORWARD, 1.0, energy)
