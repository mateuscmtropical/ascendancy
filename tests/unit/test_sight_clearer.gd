extends GutTest
## Bicho grande na frente da lente fica translúcido e volta quando sai da frente.

const EYE: Vector3 = Vector3(0.0, 2.0, 5.0)
const CHEST: Vector3 = Vector3(0.0, 0.9, 0.0)

var _creature: Creature


func before_each() -> void:
	_creature = Creature.new()
	_creature.species = Creature.Species.SLIME_BRUTE
	add_child_autofree(_creature)
	_creature.set_physics_process(false)


func test_only_a_body_between_the_lens_and_the_player_is_in_the_way() -> void:
	_creature.global_position = Vector3(0.0, 0.0, 3.5)
	assert_true(SightClearer.is_in_the_way(_creature, EYE, CHEST))

	_creature.global_position = Vector3(0.0, 0.0, -2.5)
	assert_false(SightClearer.is_in_the_way(_creature, EYE, CHEST), "em luta, atrás do jogador")

	_creature.global_position = Vector3(6.0, 0.0, 3.5)
	assert_false(SightClearer.is_in_the_way(_creature, EYE, CHEST), "de lado")


func test_it_turns_see_through_and_comes_back() -> void:
	var clearer: SightClearer = SightClearer.new()
	var mesh: GeometryInstance3D

	add_child_autofree(clearer)
	mesh = _creature.find_children("*", "MeshInstance3D", true, false)[0]
	_creature.global_position = Vector3(0.0, 0.0, 3.5)
	clearer.look(1.0, EYE, CHEST)
	await wait_until(func() -> bool: return mesh.transparency >= SightClearer.SEE_THROUGH, 3.0)

	assert_true(clearer.is_faded(_creature))
	assert_almost_eq(mesh.transparency, SightClearer.SEE_THROUGH, 0.01)

	_creature.global_position = Vector3(0.0, 0.0, -9.0)
	clearer.look(1.0, EYE, CHEST)
	await wait_until(func() -> bool: return mesh.transparency == 0.0, 3.0)

	assert_false(clearer.is_faded(_creature))
	assert_eq(mesh.transparency, 0.0)


func test_the_one_that_dies_see_through_is_seen_again() -> void:
	var clearer: SightClearer = SightClearer.new()
	var mesh: GeometryInstance3D

	add_child_autofree(clearer)
	mesh = _creature.find_children("*", "MeshInstance3D", true, false)[0]
	_creature.global_position = Vector3(0.0, 0.0, 3.5)
	clearer.look(1.0, EYE, CHEST)
	await wait_until(func() -> bool: return mesh.transparency >= SightClearer.SEE_THROUGH, 3.0)
	_creature.vitals.take_damage(100000.0)
	clearer.look(1.0, EYE, CHEST)
	await wait_seconds(SightClearer.FADE_SECONDS * 2.0)

	assert_false(clearer.is_faded(_creature))
	assert_eq(mesh.transparency, 0.0)


## In a corner of the knight's hall one of his empty armours hid the whole fight (29/12).
func test_an_ornamental_armour_in_the_way_turns_see_through_too() -> void:
	var clearer: SightClearer = SightClearer.new()
	var statue: LivingArmorModel = DungeonExtras._statue([Vector3(0.0, 0.0, 3.0), 0.0])

	add_child_autofree(clearer)
	add_child_autofree(statue)
	clearer.look(1.0, EYE, CHEST)

	assert_true(clearer.is_faded(statue))

	statue.global_position = Vector3(0.0, 0.0, -9.0)
	clearer.look(1.0, EYE, CHEST)

	assert_false(clearer.is_faded(statue))
