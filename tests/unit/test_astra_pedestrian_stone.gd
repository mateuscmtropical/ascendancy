extends GutTest
## O calçadão muda de pigmento sem repintar a rua ou o tijolinho das praças.

const TOWN_TEXTURES := "res://art/town/textures/"
const PAVEMENT := TOWN_TEXTURES + "T_Pavement_BaseColor.png"
const ROUGHNESS := TOWN_TEXTURES + "T_UnevenBrick_Roughness.png"


func test_only_the_pedestrian_stone_uses_the_quarry_palette() -> void:
	var scene := load("res://art/town/ground.gltf") as PackedScene
	var ground: Node = autofree(scene.instantiate())
	var materials: Dictionary[String, StandardMaterial3D] = {}
	for node in ground.find_children("*", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		for index in body.mesh.get_surface_count():
			var material := body.get_active_material(index) as StandardMaterial3D
			if material != null:
				materials[material.resource_name] = material

	for expected in ["M_GroundStone", "M_GroundStreet", "M_GroundBrick"]:
		assert_has(materials, expected)
		if not materials.has(expected):
			return
	var paving := materials["M_GroundStone"]
	var street := materials["M_GroundStreet"]
	var brick := materials["M_GroundBrick"]
	assert_eq(paving.albedo_texture.resource_path, PAVEMENT)
	assert_eq(street.albedo_texture.resource_path, TOWN_TEXTURES + "T_Street_BaseColor.png")
	assert_eq(brick.albedo_texture.resource_path, TOWN_TEXTURES + "T_BrickPaving_BaseColor.png")
	assert_not_null(paving.normal_texture)
	assert_not_null(paving.roughness_texture)
	assert_same(paving.normal_texture, street.normal_texture, "mesmo relevo do kit")
	assert_same(paving.roughness_texture, street.roughness_texture, "mesma rugosidade do kit")
	assert_eq(paving.albedo_texture.get_size(), Vector2(2048, 2048), "orçamento do mapa original")


func test_paving_has_both_warm_and_cool_stones_not_one_brown_wash() -> void:
	# Lê os arquivos-fonte sem GPU. O canal verde do mapa empacotado separa
	# a argamassa das faces. Não exige um RGB exato para nenhuma pedra.
	var ink := Image.new()
	var rough := Image.new()
	assert_eq(ink.load_png_from_buffer(FileAccess.get_file_as_bytes(PAVEMENT)), OK)
	assert_eq(rough.load_png_from_buffer(FileAccess.get_file_as_bytes(ROUGHNESS)), OK)
	assert_eq(ink.get_size(), rough.get_size())
	var warm := 0
	var cool := 0
	var faces := 0
	for y in range(8, ink.get_height(), 16):
		for x in range(8, ink.get_width(), 16):
			if rough.get_pixel(x, y).g < 0.90:
				continue
			var stone := ink.get_pixel(x, y)
			faces += 1
			if stone.r - stone.b > 0.025:
				warm += 1
			elif stone.b - stone.r > 0.025:
				cool += 1
	assert_gt(faces, 0)
	assert_gt(float(warm), faces / 20.0, "há pedras quentes, não só um filtro azulado")
	assert_gt(float(cool), faces / 20.0, "há pedras frias, não só uma tinta ocre")
