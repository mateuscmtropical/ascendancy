extends GutTest
## Shelltick agarrado a quem anda: vai junto, cai em quem passa, some com o hospedeiro; o do gado
## cai cheio, e morto assim chama o lobo.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController
var _cow: Creature
var _riders: TickRiders
var _cleared: int = 0


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = Vector3(30.0, 0.0, 0.0)
	_cow = _creature(Creature.Species.COW, Vector3.ZERO)
	_riders = TickRiders.bother(_cow)
	autofree(_riders)
	await wait_physics_frames(3)


func test_it_goes_along_with_the_cow() -> void:
	var tick: Creature = _riders.ticks()[0]

	_cow.global_position = Vector3(3.0, 0.0, 2.0)
	await wait_physics_frames(3)
	assert_almost_eq(tick.global_position.x, 3.0, 0.4)
	assert_almost_eq(_mind(tick).perch, _cow.body_size().y * TickRiders.ON_THE_BACK.x, 0.05)
	assert_eq(_mind(tick).step, ShelltickTactics.Step.HANG)


func test_who_comes_near_makes_it_fall_full_and_slow() -> void:
	var tick: Creature = _riders.ticks()[0]

	_hero.global_position = Vector3(1.8, 0.0, 0.0)
	await wait_seconds(1.2)
	assert_eq(_mind(tick).step, ShelltickTactics.Step.FULL)
	assert_gt(_mind(tick).wound_scale(), 1.0)


func test_the_blood_calls_the_wolf() -> void:
	var tick: Creature = _riders.ticks()[0]
	var wolf: Creature = _creature(Creature.Species.WOLF, Vector3(45.0, 0.0, 30.0))

	_riders.cleared.connect(func() -> void: _cleared += 1)
	_hero.global_position = Vector3(1.8, 0.0, 0.0)
	await wait_seconds(1.0)
	assert_ne(wolf.mood(), Creature.Mood.HUNT, "de tão longe ele não o viu")
	tick.vitals.take_damage(500.0)
	tick._die()
	await wait_physics_frames(2)
	assert_eq(wolf.mood(), Creature.Mood.HUNT, "o cheiro o trouxe")
	assert_eq(_cleared, 1)


func test_it_is_gone_with_the_cow() -> void:
	_cow.queue_free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(_riders))


func _creature(species: Creature.Species, at: Vector3) -> Creature:
	var made: Creature = Creature.new()

	made.species = species
	made.is_varied = false
	made.ground = func(_x: float, _z: float) -> float: return 0.0
	made.is_water = func(_x: float, _z: float) -> bool: return false
	made.prey = _hero
	made.position = at
	add_child_autofree(made)

	return made


func _mind(tick: Creature) -> ShelltickTactics:
	return tick.tactics as ShelltickTactics
