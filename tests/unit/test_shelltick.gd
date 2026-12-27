extends GutTest
## O Shelltick: cai do teto em quem passa e dá tempo de sair; gruda, suga sem matar, e a rolada o
## solta; cheio, o golpe dói mais.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const CEILING: float = 5.0

var _hero: PlayerController
var _tick: Creature
var _mind: ShelltickTactics


func before_each() -> void:
	var slab: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(30.0, 1.0, 30.0)
	shape.shape = box
	slab.add_child(shape)
	slab.position.y = CEILING + 0.5
	add_child_autofree(slab)
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_tick = Creature.new()
	_tick.species = Creature.Species.SHELLTICK
	_tick.tactics = ArmorTactics.of_role(ShelltickTactics.ROLE)
	_tick.is_varied = false
	add_child_autofree(_tick)
	_tick.set_physics_process(false)
	_tick.prey = _hero
	_mind = _tick.tactics as ShelltickTactics
	await wait_physics_frames(3)
	_mind.find_perch(_tick)


func test_it_waits_on_the_ceiling_and_drops_on_who_passes() -> void:
	assert_almost_eq(_mind.perch, CEILING, 0.1)
	assert_eq(_mind.step, ShelltickTactics.Step.HANG)
	_hero.global_position = Vector3(6.0, 0.0, 0.0)
	_run(30)
	assert_eq(_mind.step, ShelltickTactics.Step.HANG, "too far to bother")
	_hero.global_position = Vector3(1.6, 0.0, 0.0)
	_run(20)
	assert_eq(_mind.step, ShelltickTactics.Step.DROP)
	_hero.global_position = Vector3(3.0, 0.0, 0.0)
	_run(45)
	assert_eq(_mind.step, ShelltickTactics.Step.WALK, "he stepped out of the ring")


func test_it_drinks_from_who_stays_and_never_kills() -> void:
	var life: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals
	var before: float

	_hero.global_position = Vector3(0.4, 0.0, 0.0)
	_run(60)
	assert_eq(_mind.step, ShelltickTactics.Step.LATCH)
	before = life.share(Vitals.Pool.HEALTH)
	_run(120)
	assert_lt(life.share(Vitals.Pool.HEALTH), before)
	life.take_damage(life.value(Vitals.Pool.HEALTH) * 0.95)
	_run(300)
	assert_false(life.is_dead())
	assert_eq(_mind.step, ShelltickTactics.Step.FULL, "it lets go when it is full")
	assert_gt(_tick.tactics.wound_scale(), 1.0)


func test_a_roll_throws_it_off() -> void:
	_hero.global_position = Vector3(0.4, 0.0, 0.0)
	_run(60)
	assert_true(_mind.is_on_back())
	(_hero.get_node(^"PlayerDodge") as PlayerDodge)._seconds_left = 0.4
	_run(2)
	assert_false(_mind.is_on_back())
	assert_true(_tick.is_stunned())


func test_without_a_ceiling_it_walks() -> void:
	_tick.global_position = Vector3(40.0, 0.0, 0.0)
	_mind.find_perch(_tick)
	assert_eq(_mind.step, ShelltickTactics.Step.WALK)


func test_the_blood_sac_fades_with_the_rest_of_it() -> void:
	var model: ShelltickModel = _tick._body._model as ShelltickModel
	var effect: CreatureVanish = _tick._body.vanish(func() -> void: pass)

	assert_has(effect.materials(), model._sac.get_active_material(0))


func _run(ticks: int) -> void:
	for _index in ticks:
		_tick._physics_process(STEP)
