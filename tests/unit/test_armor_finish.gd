extends GutTest
## O acabamento da armadura viva pelo grau (ArmorFinish): cada grau se distingue na placa, só por
## cor, metal e brilho (nenhum recurso novo, que a placa de vídeo teria de compilar na hora da
## luta), e as do mesmo grau dividem o mesmo material.

const STATUE_SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const MAY_CHANGE: Array[String] = ["albedo_color", "metallic", "roughness"]
## Dois graus com a placa mais parecida que isto são o mesmo de longe.
const APART: float = 0.12


func test_a_finish_changes_only_colour_metal_and_polish() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		for material: StandardMaterial3D in _plain_materials(role):
			for grade: ArmorRank.Grade in ArmorFinish.LOOKS:
				if ArmorFinish.LOOKS[grade].has(material.resource_name):
					var changed: Array = _changes(material, ArmorFinish._finished(material, grade))

					assert_eq(changed.filter(_is_forbidden), [], "%s %d" % [role, grade])
					assert_gt(changed.size(), 0)


func test_the_plate_tells_each_rank_from_the_next() -> void:
	var plates: Array = ArmorRank.Grade.values().map(
		func(grade: ArmorRank.Grade) -> Vector4:
			var plate: StandardMaterial3D = _worn(grade, ArmorFinish.PLATE)
			var colour: Color = plate.albedo_color

			return Vector4(colour.r, colour.g, colour.b, plate.roughness)
	)

	for index in range(1, plates.size()):
		assert_gt((plates[index] as Vector4).distance_to(plates[index - 1]), APART, str(index))


func test_the_hall_of_oaths_wears_the_steel_of_the_file() -> void:
	var shell: MeshInstance3D = _shell(_statue(ArmorRank.Grade.SWORN))

	for surface in shell.mesh.get_surface_count():
		if shell.mesh.surface_get_material(surface).resource_name.begins_with("M_ArmorPlate"):
			assert_null(shell.get_surface_override_material(surface))


func test_armours_of_a_rank_share_one_material() -> void:
	var first: StandardMaterial3D = _worn(ArmorRank.Grade.GILDED, ArmorFinish.RIM)

	assert_same(first, _worn(ArmorRank.Grade.GILDED, ArmorFinish.RIM))
	assert_ne(first, _worn(ArmorRank.Grade.STARBOUND, ArmorFinish.RIM))


## Um grau mais forte tem os olhos mais acesos, e os materiais dos olhos continuam um por armadura.
func test_the_eyes_burn_brighter_with_the_rank() -> void:
	var shares: Array = ArmorRank.Grade.values().map(
		func(grade: ArmorRank.Grade) -> float: return _statue(grade)._eye_share
	)
	var sorted: Array = shares.duplicate()

	sorted.sort()
	assert_eq(shares, sorted)
	assert_lt(shares[0], 1.0)
	assert_gt(shares[-1], 1.0)


func _is_forbidden(property: String) -> bool:
	return property not in MAY_CHANGE


func _changes(one: Material, other: Material) -> Array:
	var stored: Array = one.get_property_list().filter(
		func(property: Dictionary) -> bool: return property["usage"] & PROPERTY_USAGE_STORAGE
	)
	var names: Array = stored.map(func(property: Dictionary) -> String: return property["name"])

	return names.filter(
		func(property: String) -> bool: return one.get(property) != other.get(property)
	)


func _plain_materials(role: String) -> Array:
	var mesh: Mesh = LivingArmorModel._mesh_for_role(role)

	return range(mesh.get_surface_count()).map(mesh.surface_get_material)


func _worn(grade: ArmorRank.Grade, surface_name: String) -> StandardMaterial3D:
	var shell: MeshInstance3D = _shell(_statue(grade))
	var surfaces: Array = range(shell.mesh.get_surface_count())
	var found: int = surfaces.find_custom(
		func(surface: int) -> bool:
			return shell.mesh.surface_get_material(surface).resource_name == surface_name
	)

	return shell.get_active_material(found) as StandardMaterial3D


func _shell(statue: LivingArmorModel) -> MeshInstance3D:
	return LivingArmorModel._shell_of(statue._body)


func _statue(grade: ArmorRank.Grade) -> LivingArmorModel:
	var statue: LivingArmorModel = STATUE_SCENE.instantiate()

	statue.is_statue = true
	statue.rank = ArmorRank.of(grade)
	add_child_autofree(statue)

	return statue
