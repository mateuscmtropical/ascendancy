extends GutTest
## A catedral do hub usa os materiais internos do seu glTF, não os de Glasshaven.

const TOWN := "res://art/town/"
const WALL := TOWN + "textures/T_CathedralWall_BaseColor.png"
const ROOF := TOWN + "textures/T_CathedralRoof_BaseColor.png"


func test_catedral_and_square_bandstand_use_the_authored_materials() -> void:
	for model: String in ["cathedral.gltf", "cathedral_towers.gltf", "coreto.gltf"]:
		var scene: PackedScene = load(TOWN + model)
		var root: Node = autofree(scene.instantiate())
		var maps: Dictionary[String, String] = {}

		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var body := node as MeshInstance3D
			for index: int in body.mesh.get_surface_count():
				var material := body.get_active_material(index) as StandardMaterial3D
				if material != null and material.albedo_texture != null:
					maps[material.resource_name] = material.albedo_texture.resource_path

		assert_eq(maps.get("M_CathedralRoof", ""), ROOF, model + ": telha compartilhada")
		if model == "cathedral.gltf":
			assert_eq(maps.get("M_CathedralWall", ""), WALL, model + ": cal da nave")


func test_distant_palette_separates_lime_from_fired_clay() -> void:
	var wall := _mean_albedo(WALL)
	var roof := _mean_albedo(ROOF)

	assert_between(wall.r - wall.b, 0.055, 0.17, "marfim, nem amarelo-ocre nem cinza")
	assert_between(roof.r - roof.g, 0.20, 0.45, "terracota, não o vermelho saturado antigo")
	assert_gt(roof.g - roof.b, 0.055, "telhas continuam de barro")
	assert_gt(wall.get_luminance() - roof.get_luminance(), 0.30, "massas distintas de longe")


func _mean_albedo(path: String) -> Color:
	var image := Image.new()
	assert_eq(image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)), OK)
	assert_eq(image.get_size(), Vector2i(2048, 2048), "orçamento da textura original")

	# Aproxima a média do último mip sem depender de uma GPU para ler o BPTC.
	image.resize(16, 16, Image.INTERPOLATE_LANCZOS)
	var mean := Color(0, 0, 0, 0)
	for y: int in 16:
		for x: int in 16:
			mean += image.get_pixel(x, y)
	return mean / 256.0
