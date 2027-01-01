extends GutTest

const HOUSE_MODEL: PackedScene = preload("res://art/town/houses/sobrado_w10_0.gltf")
const SHOP_MODEL: PackedScene = preload("res://art/town/shops/shop_library.gltf")
const SHOP_INTERIOR_MODEL: PackedScene = preload("res://art/town/shops/shop_magic_interior.gltf")
const ROAD_LANTERN: ShaderMaterial = preload("res://art/materials/road_lantern.tres")
const FURNITURE_GLASS_NAME: String = "M_TownVitrine"
## frame_window_panes.py: the fraction of UV2 runs from this at one side of the pane to the rest
## of one at the other; zero is glass with no room behind it.
const PANE_EDGE: float = 0.1


func test_house_windows_use_the_glass_that_lights_up_at_night() -> void:
	var materials: Array[Material] = _imported_materials(HOUSE_MODEL)
	var has_plain_glass: bool = _has_material_named(materials, WindowGlass.GLASS_MATERIAL_NAME)

	assert_true(materials.has(WindowGlass.NIGHT_GLASS), "imported windows wear the night glass")
	assert_false(has_plain_glass, "no plain glass left")


func test_every_street_pane_knows_where_it_begins_and_ends() -> void:
	var framed: PackedVector2Array = _pane_spots(HOUSE_MODEL)
	var lowest: Vector2 = Vector2.ONE
	var highest: Vector2 = Vector2.ZERO

	assert_gt(framed.size(), 0, "the house has framed panes")

	for spot in framed:
		var share: Vector2 = spot - spot.floor()

		lowest = lowest.min(share)
		highest = highest.max(share)

	assert_almost_eq(lowest, Vector2.ONE * PANE_EDGE, Vector2.ONE * 0.01)
	assert_almost_eq(highest, Vector2.ONE * (1.0 - PANE_EDGE), Vector2.ONE * 0.01)


func test_the_edge_of_a_pane_stays_dark_but_the_lanterns_burn_in_full() -> void:
	for windows: ShaderMaterial in [WindowGlass.NIGHT_GLASS, WindowGlass.FARM_GLASS]:
		assert_lt(windows.get_shader_parameter(&"bare_glow"), 0.2)

	for lantern: ShaderMaterial in [WindowGlass.LANTERN_GLASS, ROAD_LANTERN]:
		assert_null(lantern.get_shader_parameter(&"bare_glow"), "the shader's own value, 1")


func test_shop_windows_use_the_shopfront_glass_that_lights_up_at_night() -> void:
	var materials: Array[Material] = _imported_materials(SHOP_MODEL)
	var has_plain_shopfront: bool = _has_material_named(
		materials, WindowGlass.SHOPFRONT_MATERIAL_NAME
	)

	assert_true(materials.has(WindowGlass.SHOPFRONT_GLASS), "shop windows wear the shopfront glass")
	assert_false(has_plain_shopfront, "no plain shopfront glass left")


func test_glass_of_the_furniture_stays_plain() -> void:
	var materials: Array[Material] = _imported_materials(SHOP_INTERIOR_MODEL)
	var has_furniture_glass: bool = _has_material_named(materials, FURNITURE_GLASS_NAME)

	assert_true(has_furniture_glass, "glass cases and flasks keep their own glass")
	assert_false(materials.has(WindowGlass.SHOPFRONT_GLASS), "furniture glass does not glow")


## UV2 of the glass that has a room behind it (art/shaders/window_glass.gdshader).
func _pane_spots(model: PackedScene) -> PackedVector2Array:
	var scene: Node = model.instantiate()
	var spots: PackedVector2Array = PackedVector2Array()

	for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for surface in instance.mesh.get_surface_count():
			if instance.mesh.surface_get_material(surface) != WindowGlass.NIGHT_GLASS:
				continue

			for spot: Vector2 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV2]:
				if spot.x > PANE_EDGE * 0.5:
					spots.append(spot)

	scene.free()

	return spots


func _imported_materials(model: PackedScene) -> Array[Material]:
	var scene: Node = model.instantiate()
	var materials: Array[Material] = _surface_materials(scene)

	scene.free()

	return materials


func _has_material_named(materials: Array[Material], material_name: String) -> bool:
	var is_named: Callable = func(material: Material) -> bool:
		return material != null and material.resource_name == material_name

	return materials.any(is_named)


func _surface_materials(scene: Node) -> Array[Material]:
	var materials: Array[Material] = []
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)

	for mesh_instance in meshes:
		materials.append_array(_materials_of((mesh_instance as MeshInstance3D).mesh))

	return materials


func _materials_of(mesh: Mesh) -> Array[Material]:
	var materials: Array[Material] = []

	for surface in mesh.get_surface_count():
		materials.append(mesh.surface_get_material(surface))

	return materials
