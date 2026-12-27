extends GutTest
## A mesma cor do telhado no modelo perto e na massa de longe dos arredores.
## O pigmento é gravado na cor de vértice, não no atlas comum nem em overrides.

const HOUSE: int = WildsPlaceParts.Part.HOUSE_TERREA
const PIGMENT := Color(0.598942, 0.529523, 0.415148)
const NEAR_MODEL := "res://art/town/houses/terrea_w6_0.gltf"


func test_terracotta_keeps_original_maps_and_vertex_pigment() -> void:
	var packed := load(NEAR_MODEL) as PackedScene
	var house: Node = autofree(packed.instantiate())
	var seen: bool = false

	for node: Node in house.find_children("*", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		for index: int in body.mesh.get_surface_count():
			var material := body.get_active_material(index) as StandardMaterial3D
			if material == null or material.resource_name != "M_TownTiles":
				continue
			seen = true
			assert_eq(
				material.albedo_texture.resource_path.get_file(), "T_RoundTiles_BaseColor.png"
			)
			assert_eq(material.normal_texture.resource_path.get_file(), "T_RoundTiles_Normal.png")
			assert_true(material.vertex_color_use_as_albedo)
			assert_true(_has_pigment(body.mesh.surface_get_arrays(index), PIGMENT))
	assert_true(seen, "telhado original com material e mapas próprios")


func test_outskirts_far_mass_keeps_the_same_roof_family() -> void:
	var distant: ArrayMesh = WildsPlaceModels.far_mesh_of(HOUSE)
	var tint: Color = WildsPaintedMesh.tint_of(
		WildsPlaceModels.FAR_COLOR_BY_MATERIAL[&"M_TownTiles"]
	)

	assert_eq(distant.get_surface_count(), 1, "a casa pintada continua um desenho")
	assert_true(_has_pigment(distant.surface_get_arrays(0), tint * PIGMENT))


func _has_pigment(arrays: Array, expected: Color) -> bool:
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for color: Color in colors:
		if (
			absf(color.r - expected.r) < 0.012
			and absf(color.g - expected.g) < 0.012
			and absf(color.b - expected.b) < 0.012
		):
			return true
	return false
