extends GutTest
## O acabamento do material de cor pura (P63): relevo e brilho na vila, itens e armas; nunca no
## vidro nem no rosto. A textura que só tinha cor e relevo ganha o mapa de brilho dela.

const HOUSE: String = "res://art/town/casarao.gltf"


func test_the_flat_paint_and_metal_of_a_house_got_relief() -> void:
	var house: Node = autofree((load(HOUSE) as PackedScene).instantiate())
	var seen: Dictionary[String, Material] = {}

	for node in house.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh

		for surface in mesh.get_surface_count():
			var material: Material = mesh.surface_get_material(surface)

			if material != null:
				seen[material.resource_name] = material

	for flat in ["M_TownPaint", "M_TownMetal"]:
		assert_not_null(seen[flat].normal_texture, flat)
		assert_not_null(seen[flat].roughness_texture, flat)

	assert_not_null(seen["M_TownWood"].roughness_texture, "a madeira tem o brilho da cor dela")
	assert_false(seen["M_TownWood"].uv1_triplanar, "a madeira no UV dela")

	for painted: String in ["M_TownStone", "M_TownTiles", "M_TownPlaster"]:
		var rough: Texture2D = seen[painted].get_shader_parameter(&"roughness_texture")

		assert_not_null(rough, "%s tem o brilho da cor dela" % painted)


func test_glasshaven_has_a_roughness_map() -> void:
	for called: String in ["tile", "paving"]:
		var material: BaseMaterial3D = load("res://art/materials/haven_%s.tres" % called)

		assert_not_null(material.roughness_texture, called)

	# A pedra e o reboco têm shader próprio (musgo e sujeira do pé do muro).
	for called: String in ["stone", "plaster"]:
		var material: ShaderMaterial = load("res://art/materials/haven_%s.tres" % called)

		assert_not_null(material.get_shader_parameter(&"roughness_texture"), called)


func test_a_map_is_never_replaced_and_a_strange_texture_gets_none() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var own: Texture2D = PlaceholderTexture2D.new()

	material.albedo_texture = PlaceholderTexture2D.new()
	FlatFinish.roughen(material)
	assert_null(material.roughness_texture)

	material.albedo_texture = load("res://art/town/textures/T_Sandstone_BaseColor.png")
	material.roughness_texture = own
	FlatFinish.roughen(material)
	assert_eq(material.roughness_texture, own)


func test_glass_and_faces_stay_smooth() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.resource_name = "M_Plain"
	assert_true(FlatFinish.is_flat(material))

	for smooth in ["M_FaceSkin", "M_Eyes", "M_WindowGlass"]:
		material.resource_name = smooth
		assert_false(FlatFinish.is_flat(material), smooth)
