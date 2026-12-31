extends GutTest
## O véu da assassina viva (ShadowVeil): sumida, nada a entrega além do vulto (nem trava de mira,
## cristal, barra, sombra ou olhos); o bote, o golpe do herói, a morte e a volta ao posto o rasgam,
## e ela fica inteira como era.

const GONE_SECONDS: float = 0.7

var _prey: Node3D
var _assassin: Creature
var _veil: ShadowVeil


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_assassin = Creature.new()
	_assassin.species = Creature.Species.LIVING_ARMOR
	_assassin.tactics = ArmorTactics.of_role(ArmorTactics.ASSASSIN)
	_assassin.prey = _prey
	_assassin.ground = func(_x: float, _z: float) -> float: return 0.0
	_assassin.position = Vector3(0.0, 0.0, 5.0)
	_assassin.group = [_assassin]
	add_child_autofree(_assassin)
	_assassin.alert()
	_assassin.set_physics_process(false)
	_veil = ShadowVeil.of(_assassin)
	await wait_process_frames(3)


func test_one_veil_for_each_body() -> void:
	assert_same(ShadowVeil.of(_assassin), _veil)
	assert_false(_veil.is_covering())


func test_covered_she_gives_nothing_away_and_torn_she_is_whole_again() -> void:
	var body: CreatureBody = _assassin._body
	var solid: int = _solid().size()
	var shadows: Array = _shadows().filter(func(part: Node3D) -> bool: return part.visible)

	assert_gt(solid, 2, "the shell and two daggers")
	assert_gt(shadows.size(), 0, "she casts a shadow")
	assert_true(body.is_in_group(TargetLock.GROUP), "awake, she can be locked")
	_veil.cover()
	await wait_seconds(GONE_SECONDS)
	assert_true(_veil.is_covering())
	assert_false(body.is_in_group(TargetLock.GROUP), "the lock does not find her")
	assert_eq(_solid().size(), 0, "no part of her is left as it was")
	assert_false(body._crystal.visible, "no crystal over her head")
	assert_eq(
		shadows.filter(func(part: Node3D) -> bool: return part.visible).size(), 0, "no shadow"
	)
	assert_almost_eq(_model()._eyes.emission_energy_multiplier, 0.0, 0.001, "dark eyes")

	_veil.tear()
	assert_false(_veil.is_covering())
	assert_eq(_solid().size(), solid, "in the same frame")
	assert_true(body.is_in_group(TargetLock.GROUP))
	assert_true(shadows.all(func(part: Node3D) -> bool: return part.visible))
	assert_gt(_model()._eyes.emission_energy_multiplier, 1.0)
	await wait_seconds(0.3)
	assert_true(
		_solid().all(func(part: MeshInstance3D) -> bool: return is_zero_approx(part.transparency))
	)


func test_a_blow_finds_her() -> void:
	watch_signals(_veil)
	_veil.cover()
	await wait_seconds(0.3)
	_assassin.vitals.take_damage(5.0)
	assert_false(_veil.is_covering())
	assert_signal_emit_count(_veil, "torn", 1)


func test_she_does_not_die_unseen() -> void:
	var solid: int = _solid().size()

	_veil.cover()
	await wait_seconds(0.4)
	_assassin.vitals.take_damage(99999.0)
	assert_false(_veil.is_covering())
	assert_eq(_solid().size(), solid)
	assert_false(_assassin._body._crystal.visible, "no crystal over the dead")
	_veil.cover()
	assert_false(_veil.is_covering(), "the dead do not hide")


func test_back_at_her_post_she_is_a_statue_that_is_seen() -> void:
	_veil.cover()
	await wait_seconds(0.4)
	_assassin._mood = Creature.Mood.WANDER
	await wait_process_frames(3)
	assert_false(_veil.is_covering())
	assert_false(_assassin._body.is_in_group(TargetLock.GROUP), "asleep, no lock either")


func _model() -> LivingArmorModel:
	return _assassin._body._model as LivingArmorModel


## O que se vê dela com o material de sempre.
func _solid() -> Array:
	return _model().find_children("*", "MeshInstance3D", true, false).filter(
		func(part: MeshInstance3D) -> bool:
			return (
				part.material_override == null
				and part.is_visible_in_tree()
				and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and ShadowVeil._is_solid(part)
				and part.transparency < 1.0
			)
	)


func _shadows() -> Array:
	return _model().find_children("*", "MeshInstance3D", true, false).filter(
		func(part: MeshInstance3D) -> bool:
			return part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)
