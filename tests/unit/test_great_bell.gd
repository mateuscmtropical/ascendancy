extends CavePlaceCase
## O sino do templo (GreatBell): um golpe do herói o toca e atordoa quem está perto.

const BESIDE: Vector2 = Vector2(17.4, 78.6)

var _bell: GreatBell


func before_all() -> void:
	build_place(&"mini_island")


func before_each() -> void:
	await add_hero(BESIDE)
	_bell = _cave.find_children("*", "GreatBell", true, false)[0]
	_bell._clock = GreatBell.REST_SECONDS


func after_all() -> void:
	_cave.free()


func test_the_heros_blow_rings_it_and_dazes_the_armor() -> void:
	var armor: Creature = _creature(Creature.Species.LIVING_ARMOR, Vector2(13.4, 76.6))
	var far: Creature = _creature(Creature.Species.SHELLTICK, Vector2(24.0, 54.0))

	watch_signals(_bell)
	_strike(armor)
	assert_signal_not_emitted(_bell, "rung", "only the hero rings it")
	_strike(_hero)
	assert_signal_emit_count(_bell, "rung", 1)
	assert_true(armor.is_stunned())
	assert_false(far.is_stunned())

	_strike(_hero)
	assert_signal_emit_count(_bell, "rung", 1, "not while it still swings")
	await wait_seconds(GreatBell.DAZE_SECONDS - 0.5)
	assert_true(armor.is_stunned())
	assert_ne(_bell._bell.basis, Basis.IDENTITY, "it swings")
	await wait_seconds(0.8)
	assert_false(armor.is_stunned())


func test_the_hero_can_reach_it_with_a_sword() -> void:
	var foot: Vector3 = _bell.to_global(Vector3(0.0, 0.0, 2.1))
	var blow: Impact = Impact.new(foot + Vector3.UP * 1.2, Vector3.FORWARD, 0.6, 20.0)

	watch_signals(_bell)
	Destruction.strike(blow, _hero)
	assert_signal_emitted(_bell, "rung")


func _strike(author: Node3D) -> void:
	var spot: Vector3 = _bell.to_global(GreatBell.MIDDLE)

	Destruction.strike(Impact.new(spot, Vector3.FORWARD, 0.5, 20.0), author)


func _creature(species: Creature.Species, spot: Vector2) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.ground = _cave._ground_at
	add_child_autofree(creature)
	creature.global_position = Vector3(spot.x, _cave._ground_at(spot.x, spot.y), spot.y)
	creature.home = creature.global_position

	return creature


func test_the_toll_runs_out_and_is_gone() -> void:
	var world: Node3D = add_child_autofree(Node3D.new())
	var ring: TollRing = TollRing.spread(world, Vector3.ZERO, 1.7, 15.0)

	assert_almost_eq(ring.scale.x, 1.7, 0.001)
	await wait_seconds(TollRing.SECONDS * 0.6)
	assert_gt(ring.scale.x, 5.0)
	assert_lt(ring.get_instance_shader_parameter(&"fade"), 0.6)
	await wait_seconds(TollRing.SECONDS * 0.6)
	assert_eq(world.get_child_count(), 0)
