extends SceneTree
## Gera o atlas 2D dos impostores de árvores (art/wilds/tree_impostors.png) e as métricas de
## tamanho/base (art/wilds/tree_impostors.json) renderizando cada modelo glTF fora da tela em um
## SubViewport transparente, sem roubar o foco da janela do jogador.
## Uso:
## tools/Godot_v4.7.2-stable_win64_console.exe --path . --screen 0 --audio-driver Dummy \
##   --windowed --resolution 64x64 --position -20000,-20000 -s tools_src/bake_tree_impostors.gd

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const WINDOW_SIZE: Vector2i = Vector2i(64, 64)
const HEADLESS_DISPLAY: String = "headless"
const CELL_PADDING: float = 1.06
const BOTTOM_MARGIN: float = 0.03
const DILATE_PASSES: int = 4
const OPAQUE_THRESHOLD: float = 0.1


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(WINDOW_SIZE)
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_bake_all.call_deferred()


func _bake_all() -> void:
	var cell_pixels: int = WildsImpostors.CELL_PIXELS
	var atlas_width: int = WildsImpostors.ATLAS_COLUMNS * cell_pixels
	var atlas_height: int = WildsImpostors.ATLAS_ROWS * cell_pixels
	var atlas: Image
	var stage: Dictionary
	var metrics: Dictionary = {}

	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		push_error("bake_tree_impostors precisa de renderizador grafico (nao use --headless).")
		quit(1)

		return

	atlas = Image.create_empty(atlas_width, atlas_height, false, Image.FORMAT_RGBA8)
	stage = _build_stage(cell_pixels)

	for kind: WildsFlora.Kind in WildsImpostors.TREE_KINDS:
		var slot: int = WildsImpostors.SLOT_BY_KIND[kind]
		var baked: Dictionary = await _bake_tree(stage, kind)
		var cell_image: Image = baked["image"]
		var dest: Vector2i = _slot_origin(slot, cell_pixels)
		var kind_name: String = WildsFlora.Kind.keys()[kind]

		atlas.blit_rect(cell_image, Rect2i(Vector2i.ZERO, cell_image.get_size()), dest)
		metrics[kind_name] = {
			"slot": slot,
			"span": snappedf(baked["span"], 0.001),
			"base_offset": snappedf(baked["base_offset"], 0.001),
		}

	_save_outputs(atlas, metrics)
	print(
		"BAKED tree impostors -> ",
		WildsImpostors.ATLAS_PATH,
		" (",
		WildsImpostors.TREE_KINDS.size(),
		" species)"
	)
	quit(0)


func _build_stage(cell_pixels: int) -> Dictionary:
	var viewport: SubViewport = SubViewport.new()
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var camera: Camera3D = Camera3D.new()

	viewport.size = Vector2i(cell_pixels, cell_pixels)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.96, 0.98)
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world_env.environment = env
	sun.rotation_degrees = Vector3(-55.0, 20.0, 0.0)
	sun.light_color = Color(1.0, 0.99, 0.96)
	sun.light_energy = 0.65
	sun.shadow_enabled = false
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.1
	camera.far = 200.0
	viewport.add_child(world_env)
	viewport.add_child(sun)
	viewport.add_child(camera)
	root.add_child(viewport)
	camera.make_current()

	return {"viewport": viewport, "camera": camera}


func _bake_tree(stage: Dictionary, kind: WildsFlora.Kind) -> Dictionary:
	var viewport: SubViewport = stage["viewport"]
	var camera: Camera3D = stage["camera"]
	var model_path: String = WildsChunkContent.MODEL_BY_KIND[kind]
	var scene: PackedScene = load(model_path)
	var tree_node: Node3D = scene.instantiate() as Node3D
	var bounds: AABB
	var span: float
	var base_offset: float
	var center_y: float
	var cell_image: Image

	viewport.add_child(tree_node)
	WildsFoliage.apply_to_node(tree_node, true)
	_clear_grove(tree_node)
	bounds = _tree_bounds(tree_node)
	span = _framing_span(bounds)
	base_offset = bounds.position.y - span * BOTTOM_MARGIN
	center_y = base_offset + span * 0.5
	camera.size = span
	camera.look_at_from_position(
		Vector3(0.0, center_y, span * 2.5 + 10.0), Vector3(0.0, center_y, 0.0)
	)

	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

	cell_image = viewport.get_texture().get_image()
	cell_image.convert(Image.FORMAT_RGBA8)
	_dilate_transparent_rgb(cell_image, DILATE_PASSES)
	tree_node.queue_free()

	await process_frame

	return {
		"image": cell_image,
		"span": span,
		"base_offset": base_offset,
	}


## Sem a cor do bosque: o impostor a põe depois, conforme o lugar em que a árvore está.
func _clear_grove(tree_node: Node3D) -> void:
	for node: Node in tree_node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D

		for surface in mesh_instance.mesh.get_surface_count():
			var material: ShaderMaterial = (
				mesh_instance.get_active_material(surface) as ShaderMaterial
			)

			if material != null:
				material.set_shader_parameter(&"autumn_share", 0.0)


func _tree_bounds(tree_node: Node3D) -> AABB:
	var meshes: Array[Node] = tree_node.find_children("*", "MeshInstance3D", true, false)
	var has_bounds: bool = false
	var combined: AABB = AABB()

	for node: Node in meshes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		var transformed: AABB

		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		transformed = mesh_instance.global_transform * mesh_instance.mesh.get_aabb()

		if not has_bounds:
			combined = transformed
			has_bounds = true
		else:
			combined = combined.merge(transformed)

	return combined


func _framing_span(bounds: AABB) -> float:
	var height: float = bounds.size.y
	var half_x: float = maxf(absf(bounds.position.x), absf(bounds.end.x))
	var half_z: float = maxf(absf(bounds.position.z), absf(bounds.end.z))
	var width: float = maxf(half_x, half_z) * 2.0

	return maxf(width, height) * CELL_PADDING


func _slot_origin(slot: int, cell_pixels: int) -> Vector2i:
	var column: int = slot % WildsImpostors.ATLAS_COLUMNS
	@warning_ignore("integer_division")
	var row: int = slot / WildsImpostors.ATLAS_COLUMNS

	return Vector2i(column * cell_pixels, row * cell_pixels)


func _dilate_transparent_rgb(image: Image, passes: int) -> void:
	var original: Image = image.duplicate() as Image

	for _pass in passes:
		_dilate_once(image)

	_restore_alpha(image, original)


func _dilate_once(image: Image) -> void:
	var source: Image = image.duplicate() as Image
	var width: int = image.get_width()
	var height: int = image.get_height()
	var total: int = width * height

	for index in total:
		var x: int = index % width
		@warning_ignore("integer_division")
		var y: int = index / width
		var pixel: Color = source.get_pixel(x, y)
		var filled: Color

		if pixel.a >= OPAQUE_THRESHOLD:
			continue

		filled = _average_opaque_neighbor(source, x, y, width, height)

		if filled.a > 0.0:
			image.set_pixel(x, y, Color(filled.r, filled.g, filled.b, 1.0))


func _restore_alpha(image: Image, original: Image) -> void:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var total: int = width * height

	for index in total:
		var x: int = index % width
		@warning_ignore("integer_division")
		var y: int = index / width
		var pixel: Color = image.get_pixel(x, y)
		var alpha: float = original.get_pixel(x, y).a

		image.set_pixel(x, y, Color(pixel.r, pixel.g, pixel.b, alpha))


func _average_opaque_neighbor(source: Image, x: int, y: int, width: int, height: int) -> Color:
	var offsets: Array[Vector2i] = [
		Vector2i(-1, 0),
		Vector2i(1, 0),
		Vector2i(0, -1),
		Vector2i(0, 1),
	]
	var sum: Color = Color(0.0, 0.0, 0.0, 0.0)
	var count: int = 0

	for offset: Vector2i in offsets:
		var nx: int = x + offset.x
		var ny: int = y + offset.y
		var neighbor: Color

		if nx < 0 or nx >= width or ny < 0 or ny >= height:
			continue

		neighbor = source.get_pixel(nx, ny)

		if neighbor.a >= OPAQUE_THRESHOLD:
			sum += neighbor
			count += 1

	if count == 0:
		return Color(0.0, 0.0, 0.0, 0.0)

	return Color(sum.r / count, sum.g / count, sum.b / count, 1.0)


func _save_outputs(atlas: Image, metrics: Dictionary) -> void:
	var atlas_file: String = ProjectSettings.globalize_path(WildsImpostors.ATLAS_PATH)
	var json_file: String = ProjectSettings.globalize_path(WildsImpostors.METRICS_PATH)
	var json_text: String = JSON.stringify(metrics, "\t") + "\n"
	var writer: FileAccess

	atlas.save_png(atlas_file)
	writer = FileAccess.open(json_file, FileAccess.WRITE)
	writer.store_string(json_text)
	writer.close()
