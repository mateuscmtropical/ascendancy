extends CavePlaceCase
## As macieiras do pomar (AppleTree, AppleBait): um golpe derruba maçãs, e os javalis vão comer.

const TREE: Vector2 = Vector2(-4.0, 23.6)
const PEN: Rect2 = Rect2(-11.0, 19.0, 19.0, 16.0)

var _tree: AppleTree


func before_all() -> void:
	build_place(&"mini_southwest")


func before_each() -> void:
	await add_hero(TREE + Vector2(0.0, -3.0))

	for one in _cave.wares:
		if Vector2(one.position.x, one.position.z).distance_to(TREE) < 0.5:
			_tree = one

	_tree.prey = _hero
	_tree.restore()


func after_each() -> void:
	for bait in _baits():
		bait.restore()

	await wait_physics_frames(2)


func after_all() -> void:
	_cave.free()


func test_a_blow_drops_apples_and_a_boar_eats_them() -> void:
	var boar: Creature = _boar(Vector2(2.0, 29.0))

	watch_signals(_tree)
	_strike()
	assert_signal_emit_count(_tree, "shaken", 1)
	assert_gt(_baits().size(), 2)
	_strike()
	assert_signal_emit_count(_tree, "shaken", 1, "it needs a rest")

	await wait_seconds(4.0)
	assert_eq(boar.mood(), Creature.Mood.ERRAND)
	assert_lt(boar.global_position.distance_to(_tree.global_position), 4.0)
	assert_gt(boar._body._lift.rotation.x, 0.1, "its nose is on the ground")

	boar.vitals.take_damage(5.0)
	await wait_seconds(0.2)
	assert_eq(boar._body._lift.rotation.x, 0.0)
	assert_true(boar.mood() in [Creature.Mood.HUNT, Creature.Mood.ERRAND])


func test_uneaten_apples_go_away() -> void:
	_strike()

	for bait in _baits():
		bait._age = AppleBait.LAST_SECONDS

	await wait_physics_frames(3)
	assert_eq(_baits().size(), 0)


func _baits() -> Array[Node]:
	return _tree.find_children("*", "AppleBait", true, false)


func _strike() -> void:
	var spot: Vector3 = _tree.to_global(AppleTree.TRUNK) + Vector3(0.0, 0.0, -0.8)

	Destruction.strike(Impact.new(spot, Vector3.BACK, 0.5, 20.0), _hero)


func _boar(spot: Vector2) -> Creature:
	var boar: Creature = Creature.new()

	boar.species = Creature.Species.BOAR
	boar.prey = _hero
	boar.ground = _cave._ground_at
	boar.pen = PEN
	add_child_autofree(boar)
	boar.global_position = Vector3(spot.x, _cave._ground_at(spot.x, spot.y), spot.y)
	boar.home = boar.global_position
	boar.alert()

	return boar
