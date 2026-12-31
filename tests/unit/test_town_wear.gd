extends GutTest
## O tempo pintado nas paredes, telhados e calçamento da vila (TownWear), só do lado de fora.

const HOUSE: String = "res://art/town/houses/palacete_w10_0.gltf"
const GROUND: String = "res://art/town/ground.gltf"
const GATE: String = "res://art/town/town_gate.gltf"
const FARMHOUSE: String = "res://art/town/farm/farmhouse.gltf"
const SHOP: String = "res://art/town/shops/shop_school.gltf"


func test_walls_roofs_and_paving_are_worn() -> void:
	for model: String in [HOUSE, GROUND, GATE]:
		var materials: Dictionary[String, Material] = _materials_of(model)
		var worn: int = 0

		for called: String in materials:
			if TownWear.FILE_BY_NAME.has(called):
				assert_eq(materials[called], TownWear.worn(called), "%s em %s" % [called, model])
				worn += 1

		assert_gt(worn, 1, model)


func test_the_inside_of_a_shop_stays_clean() -> void:
	assert_true(_materials_of(SHOP)["M_TownPlaster"] is StandardMaterial3D)


func test_the_farmhouse_only_wears_its_roof() -> void:
	var materials: Dictionary[String, Material] = _materials_of(FARMHOUSE)

	assert_true(materials["M_TownPlaster"] is StandardMaterial3D)
	assert_eq(materials["M_TownTiles"], TownWear.worn("M_TownTiles"))


func test_every_worn_material_keeps_its_name_and_textures() -> void:
	for called: String in TownWear.FILE_BY_NAME:
		var material: ShaderMaterial = TownWear.worn(called)

		assert_eq(material.resource_name, called)

		for texture: StringName in [&"albedo_texture", &"normal_texture", &"wear_noise"]:
			assert_not_null(material.get_shader_parameter(texture), "%s de %s" % [texture, called])


func test_the_plain_walls_of_the_wilds_still_wear_the_stone_of_the_gate() -> void:
	var material: StandardMaterial3D = WildsPlaceModels.material_of(&"stone")

	assert_eq(material.albedo_texture.resource_path.get_file(), "T_TownStone_BaseColor.png")
	assert_true(material.uv1_world_triplanar)


func _materials_of(path: String) -> Dictionary[String, Material]:
	var model: Node = autofree((load(path) as PackedScene).instantiate())
	var found: Dictionary[String, Material] = {}

	for body: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in body.mesh.get_surface_count():
			var material: Material = body.mesh.surface_get_material(surface)

			if material != null:
				found[material.resource_name] = material

	return found
