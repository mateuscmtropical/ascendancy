extends GutTest
## O musgo dos troncos da mata (tools_src/moss_trunks.py) vem na cor dos vértices: quem refizer um
## modelo sem rodar o script perde o verde do pé, e isto avisa.

const TREES: Array[String] = ["CommonTree_1", "CommonTree_3", "CommonTree_5", "Pine_1", "Pine_3"]
const WOOD_BARK: StandardMaterial3D = preload("res://art/materials/wood_bark.tres")
const BARK: String = "Bark_NormalTree"
# Abaixo disto o pé do tronco na sombra vira uma mancha preta.
const LEAST_FOOT_GREEN: float = 0.65


func test_the_foot_of_a_trunk_is_green_and_its_top_is_bark() -> void:
	for tree: String in TREES:
		var model: Node = autofree(
			(load("res://art/nature/%s.gltf" % tree) as PackedScene).instantiate()
		)
		var foot: Color = _average_tint(model, 0.0, 0.6)
		var top: Color = _average_tint(model, 3.0, 5.0)

		assert_gt(foot.g, foot.r * 1.2, "%s: o pé" % tree)
		assert_gt(foot.g, LEAST_FOOT_GREEN, "%s: o pé claro" % tree)
		assert_lt(top.g, top.r * 1.2, "%s: o alto" % tree)


func test_the_bark_shows_the_colour_of_its_vertices() -> void:
	for tree: String in TREES:
		var model: Node = autofree(
			(load("res://art/nature/%s.gltf" % tree) as PackedScene).instantiate()
		)
		var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]

		assert_eq(body.mesh.surface_get_material(0), WOOD_BARK, tree)

	assert_true(WOOD_BARK.vertex_color_use_as_albedo)


func _average_tint(model: Node, low: float, high: float) -> Color:
	var total: Color = Color.BLACK
	var count: int = 0

	for body: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in body.mesh.get_surface_count():
			if body.mesh.surface_get_material(surface).resource_name != BARK:
				continue

			var arrays: Array = body.mesh.surface_get_arrays(surface)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

			for index in points.size():
				if points[index].y >= low and points[index].y <= high:
					total += colors[index]
					count += 1

	return total / maxi(count, 1)
