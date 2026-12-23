extends GutTest
## O acabamento do material de cor pura (P63): relevo e brilho na vila, itens e armas; nunca no
## vidro, no rosto nem no que já tem textura.

const HOUSE: String = "res://art/town/casarao.gltf"


func test_the_flat_paint_and_metal_of_a_house_got_relief() -> void:
	var house: Node = autofree((load(HOUSE) as PackedScene).instantiate())
	var seen: Dictionary[String, BaseMaterial3D] = {}

	for node in house.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh

		for surface in mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.surface_get_material(surface) as BaseMaterial3D

			if material != null:
				seen[material.resource_name] = material

	for flat in ["M_TownPaint", "M_TownMetal"]:
		assert_not_null(seen[flat].normal_texture, flat)
		assert_not_null(seen[flat].roughness_texture, flat)

	assert_false(seen["M_TownWood"].uv1_triplanar, "o que já tem textura fica como estava")


func test_glass_and_faces_stay_smooth() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.resource_name = "M_Plain"
	assert_true(FlatFinish.is_flat(material))

	for smooth in ["M_FaceSkin", "M_Eyes", "M_WindowGlass"]:
		material.resource_name = smooth
		assert_false(FlatFinish.is_flat(material), smooth)
