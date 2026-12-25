extends GutTest
## O lobo se lê como lobo (A15 da comparação com os Souls): pelo de dois tons (lombo escuro,
## barriga e pernas claras) em vez do cinza-azulado claro em que veio, e o bote é um salto de 1 m
## que chega ao alto quando o golpe sai.

const WINDUP: float = 0.4
const HEAVY_WINDUP: float = 0.8


func test_the_wolf_leaves_the_ground_late_in_the_warning_and_peaks_as_the_blow_lands() -> void:
	var body: CreatureBody = _body(Creature.Species.WOLF)

	body.wind_up(WINDUP)
	body._leap_tween.custom_step(WINDUP - CreatureLeap.RISE_SECONDS - 0.01)

	assert_almost_eq(body._lift.position.y, 0.0, 0.001, "still crouching on the ground")

	body._leap_tween.custom_step(CreatureLeap.RISE_SECONDS + 0.01)

	assert_almost_eq(body._lift.position.y, 1.0, 0.02, "1 m up when the blow goes out")
	assert_gt(body._lift.position.z, 0.2, "and going at the player")

	body._leap_tween.custom_step(CreatureLeap.FALL_SECONDS)

	assert_almost_eq(body._lift.position.y, 0.0, 0.001, "landed")

	body._leap_tween.custom_step(CreatureLeap.SETTLE_SECONDS)

	assert_true(body._lift.transform.is_equal_approx(Transform3D.IDENTITY), "back in place")


func test_the_long_warning_of_the_heavy_blow_keeps_the_wolf_down_longer() -> void:
	var body: CreatureBody = _body(Creature.Species.WOLF)

	body.wind_up(HEAVY_WINDUP, WINDUP / HEAVY_WINDUP)
	body._leap_tween.custom_step(WINDUP)

	assert_almost_eq(body._lift.position.y, 0.0, 0.001, "the leap waits for the end of it")

	body._leap_tween.custom_step(HEAVY_WINDUP - WINDUP)

	assert_almost_eq(body._lift.position.y, 1.0, 0.02)


func test_a_wolf_staggered_in_the_air_drops_at_once() -> void:
	var body: CreatureBody = _body(Creature.Species.WOLF)

	body.wind_up(WINDUP)
	body._leap_tween.custom_step(WINDUP)
	body.stagger()
	body._leap_tween.custom_step(CreatureLeap.DROP_SECONDS)

	assert_true(body._lift.transform.is_equal_approx(Transform3D.IDENTITY), "on the ground")


func test_creatures_that_do_not_leap_stay_on_the_ground() -> void:
	var body: CreatureBody = _body(Creature.Species.BOAR)

	body.wind_up(0.5)

	assert_null(body._leap_tween)


func test_the_wolf_fur_is_two_toned_and_every_wolf_wears_the_same_material() -> void:
	var first: MeshInstance3D = _body(Creature.Species.WOLF)._meshes[0]
	var second: MeshInstance3D = _body(Creature.Species.WOLF)._meshes[0]
	var fur: BaseMaterial3D = first.get_active_material(0)
	var raw: BaseMaterial3D = first.mesh.surface_get_material(0)
	var colors: PackedColorArray = first.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]

	assert_true(fur.vertex_color_use_as_albedo)
	assert_null(fur.next_pass, "o lombo escuro não exige outro desenho do lobo")
	assert_gt(fur.albedo_color.get_luminance(), 0.6, "light belly, legs and chest")
	assert_true(Array(colors).any(func(tint: Color) -> bool: return tint.get_luminance() < 0.2))
	assert_true(Array(colors).any(func(tint: Color) -> bool: return tint.get_luminance() > 0.8))
	assert_true(fur.rim_enabled, "a lit rim draws the outline")
	assert_eq(fur.albedo_texture, raw.albedo_texture, "the fur texture is still the model's")
	assert_same(fur, second.get_active_material(0), "one dyed material for the pack")
	assert_eq(raw.albedo_color, Color.WHITE, "the model's own material is left alone")


func test_a_species_without_a_tint_keeps_the_material_it_came_with() -> void:
	var mesh: MeshInstance3D = _body(Creature.Species.BOAR)._meshes[0]

	assert_same(mesh.get_active_material(0), mesh.mesh.surface_get_material(0))


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	add_child_autofree(body)
	body.build(species, false)

	return body
