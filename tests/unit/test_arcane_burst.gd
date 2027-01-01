extends GutTest
## O estouro da magia da armadura maga (ArcaneBurst) e o orbe que o traz (ArmorSpells): onde cada
## camada abre no corpo do herói, no chão e na parede, e o que fica depois.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const FAR: float = 6.0

var _world: Node3D
var _hero: PlayerController
var _mage: Creature
var _front: Vector3


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	_hero = PLAYER.instantiate()
	_world.add_child(_hero)
	_hero.set_physics_process(false)
	_front = (_hero.get_node("PlayerCombat") as PlayerCombat).model.global_basis.z.normalized()
	_mage = Creature.new()
	_mage.species = Creature.Species.LIVING_ARMOR
	_mage.tactics = ArmorTactics.of_role(ArmorTactics.MAGE)
	_mage.prey = _hero
	_mage.position = _front * FAR
	_mage.group = [_mage]
	_mage.ground = func(_x: float, _z: float) -> float: return 0.0
	_world.add_child(_mage)
	_mage.set_physics_process(false)


func after_each() -> void:
	get_tree().call_group(ScorchMark.GROUP, &"free")


func _block(size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.position = at
	body.add_child(shape)
	_world.add_child(body)


func _floor() -> void:
	_block(Vector3(60.0, 1.0, 60.0), Vector3.DOWN * 0.5)


func _bursts() -> Array[Node]:
	return _world.get_children().filter(func(node: Node) -> bool: return node is ArcaneBurst)


func _dust() -> Array[Node]:
	return _world.get_children().filter(func(node: Node) -> bool: return node is FallDust)


func test_on_the_hero_it_opens_before_him_and_its_wave_runs_the_floor() -> void:
	_floor()
	await wait_physics_frames(2)
	ArmorSpells.loose(_mage, 14.0)._physics_process(2.0)

	assert_eq(_bursts().size(), 1)

	var burst: ArcaneBurst = _bursts()[0]
	var radius: float

	await wait_seconds(ArcaneBurst.OPEN_SECONDS)
	radius = burst._ball.scale.x
	assert_gt(radius, ArcaneBurst.BALL_METRES * 0.8, "de uma vez")
	assert_gt(
		burst._ball.global_position.dot(_front) - radius,
		_hero.global_position.dot(_front) - 0.3,
		"a bola fica do lado de lá dele: ele não some dentro dela"
	)
	assert_almost_eq(burst._wave.global_position.y, ArcaneBurst.OVER_STONE, 0.01, "no chão dele")
	assert_almost_eq(burst._wave.global_basis.y.normalized().y, 1.0, 0.001)
	assert_eq(_dust().size(), 1)
	assert_eq(get_tree().get_nodes_in_group(ScorchMark.GROUP).size(), 0, "nada queimou")


func test_on_a_wall_the_wave_lies_on_it_and_the_stone_stays_lit_cold() -> void:
	_block(Vector3(20.0, 6.0, 1.0), Vector3(6.0, 3.0, -4.0))
	await wait_physics_frames(2)
	(
		ArmorSpells
		. loose(_mage, 14.0, Vector3(6.0, 1.5, -8.0), Vector3(6.0, 1.5, 0.0))
		. _physics_process(1.0)
	)

	var burst: ArcaneBurst = _bursts()[0]
	var marks: Array[Node] = get_tree().get_nodes_in_group(ScorchMark.GROUP)

	assert_almost_eq(burst.global_position.z, -3.5, 0.02)
	assert_almost_eq(burst._wave.global_basis.y.normalized(), Vector3.BACK, Vector3.ONE * 0.001)
	assert_gt(burst._ball.global_position.z, -3.5, "sai da parede, não entra nela")
	assert_true(_dust().is_empty(), "a poeira é do chão")
	assert_eq(burst.find_children("*", "CPUParticles3D", false, false).size(), 1, "as lascas")
	assert_eq(marks.size(), 1)

	var ember: Color = (marks[0] as ScorchMark).texture_emission.get_image().get_pixel(35, 64)

	assert_gte(ember.b, ember.r, "a brasa é azul")


func test_it_opens_in_the_air_over_nothing_and_leaves_no_trace() -> void:
	var burst: ArcaneBurst = ArcaneBurst.open(
		_world, Vector3(30.0, 40.0, 0.0), Vector3.FORWARD, Vector3.ZERO
	)

	assert_false(burst._wave.visible, "sem chão perto não há onda")
	assert_true(_dust().is_empty())
	await wait_seconds(ArcaneBurst.LIFE_SECONDS + 0.2)
	assert_false(is_instance_valid(burst))


func test_every_burst_shares_the_same_meshes() -> void:
	var one: ArcaneBurst = ArcaneBurst.open(_world, Vector3.UP * 9.0, Vector3.FORWARD, Vector3.ZERO)
	var other: ArcaneBurst = ArcaneBurst.open(_world, Vector3.UP * 9.0, Vector3.FORWARD, Vector3.UP)

	assert_same(one._ball.mesh, other._ball.mesh)
	assert_same(one._wave.mesh, other._wave.mesh)
	assert_same(ArmorSpells.orb(), ArmorSpells.orb())


func test_the_tail_of_the_orb_grows_behind_it() -> void:
	var orb: ArmorSpells = ArmorSpells.loose(_mage, 14.0)
	var short: float = orb._tail.scale.y

	for step in 20:
		orb._physics_process(1.0 / 60.0)

	assert_lt(short, 0.4, "ao sair não passa para trás do cajado")
	assert_almost_eq(orb._tail.scale.y, ArmorSpells.DROP.y * orb.size, 0.01)
	assert_gt(orb._tail.global_position.dot(_front), orb.global_position.dot(_front), "atrás dele")


func test_the_orb_of_the_staff_is_bigger_than_the_ones_of_the_fan() -> void:
	var strong: ArmorSpells = ArmorSpells.loose(_mage, CreatureArcher.ARROW_ENERGY * 0.7)
	var weak: ArmorSpells = ArmorSpells.loose(_mage, CreatureArcher.ARROW_ENERGY * 0.45)

	assert_almost_eq(strong.size, ArmorSpells.SIZES.y, 0.001)
	assert_almost_eq(weak.size, ArmorSpells.SIZES.x, 0.001)
