extends GutTest
## Testes de regressão para otimizações do mundo aberto, céu e vila (separação de malha da grama,
## Early-Z do chão opaco e cache de atualizações por quadro na CPU).

const WORLD_SEED: int = 4242
const SKY_SHADER: Shader = preload("res://art/shaders/sky.gdshader")


## De longe a lâmina perde dobras, mas nenhuma lâmina nem flor some, e a ponta fica no lugar.
func test_far_grass_tufts_keep_every_blade_with_fewer_bends() -> void:
	for mesh: ArrayMesh in [WildsGrassMesh.blades_mesh(), WildsGrassMesh.tuft_mesh()]:
		var whole: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var lods: Array = MeshLods.of(mesh, 0).values()
		var sizes: Array = lods.map(func(lod: PackedInt32Array) -> int: return lod.size())
		var extra: int = whole.size() - WildsGrassMesh.BLADES_PER_TUFT * 5 * 3

		assert_eq(
			sizes,
			[extra + WildsGrassMesh.BLADES_PER_TUFT * 9, extra + WildsGrassMesh.BLADES_PER_TUFT * 3]
		)

		for lod: PackedInt32Array in lods:
			assert_true(range(WildsGrassMesh.BLADES_PER_TUFT).all(_has_tip.bind(lod)))


func _has_tip(blade: int, indices: PackedInt32Array) -> bool:
	return (blade + 1) * WildsGrassMesh.VERTICES_PER_BLADE - 1 in indices


## O headless não compila shader: return em vertex(), fragment() ou light() só apareceria como a
## grama sumindo na placa.
func test_no_shader_returns_from_its_entry_functions() -> void:
	var entry: RegEx = RegEx.create_from_string(r"(?s)void (vertex|fragment|light)\(\) \{.*?\n\}")
	var paths: PackedStringArray = DirAccess.get_files_at("res://art/shaders")
	var broken: PackedStringArray = PackedStringArray()

	for path in paths:
		var code: String = _without_comments(
			FileAccess.get_file_as_string("res://art/shaders/" + path)
		)
		var bodies: Array = entry.search_all(code).map(
			func(found: RegExMatch) -> String: return found.get_string()
		)

		if "return" in "".join(bodies):
			broken.append(path)

	assert_gt(paths.size(), 10)
	assert_eq(broken, PackedStringArray())


func test_grass_blades_mesh_has_fewer_triangles_than_flowered_tuft() -> void:
	var blades: ArrayMesh = WildsGrassMesh.blades_mesh()
	var tuft: ArrayMesh = WildsGrassMesh.tuft_mesh()
	var blade_arrays: Array = blades.surface_get_arrays(0)
	var tuft_arrays: Array = tuft.surface_get_arrays(0)
	var blade_indices: PackedInt32Array = blade_arrays[Mesh.ARRAY_INDEX]
	var tuft_indices: PackedInt32Array = tuft_arrays[Mesh.ARRAY_INDEX]

	assert_lt(blade_indices.size(), tuft_indices.size(), "malha sem flor economiza triângulos")
	assert_eq(blade_indices.size(), 90, "30 triângulos para 6 lâminas")
	assert_eq(tuft_indices.size(), 156, "52 triângulos com caule e flor")


func test_grass_split_by_flower_partitions_plain_and_flowered_instances() -> void:
	var stride: int = GrassCover.FLOATS_PER_INSTANCE
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var split: Array[PackedFloat32Array]

	buffer.resize(stride * 3)
	buffer[stride - 1] = 0.0
	buffer[stride * 2 - 1] = WildsGrass.poppy_code()
	buffer[stride * 3 - 1] = 0.0
	split = WildsGrassMesh.split_by_flower(buffer)

	assert_eq(split[0].size(), stride * 2, "dois tufos sem flor")
	assert_eq(split[1].size(), stride, "um tufo com flor")
	assert_almost_eq(split[1][stride - 1], WildsGrass.poppy_code(), 0.0001)


## O material da cratera é montado do zero (duplicate() esperava a thread de desenho): tem de sair
## igual ao dos tufos comuns, inclusive com os cortes de lâmina que já estavam na grama.
func test_the_crater_grass_material_keeps_every_setting_of_the_plain_one() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var ground: BlastGround = BlastGround.new()
	var area: Rect2 = Rect2(Vector2.ZERO, Vector2.ONE * WildsGrass.TILE_SIZE)
	var ground_settings: Dictionary[StringName, bool] = {
		&"ground_by_position": true,
		&"ground_rect": true,
		&"height_texture": true,
		&"mask_texture": true,
	}
	var crater: ShaderMaterial

	grass.world_seed = WORLD_SEED
	add_child_autofree(grass)
	grass.cut_along(Vector3.ZERO, Vector3.RIGHT * 6.0, 1.5)
	ground.size = WildsGrass.TILE_SIZE
	ground.has_grass = false
	add_child_autofree(ground)
	grass.lay_on_ground(area, ground)
	crater = grass._ground_materials[area]

	assert_eq(crater.shader, grass._material.shader)
	assert_eq(crater.get_shader_parameter(&"cut_count"), 1, "o corte já feito vale na cratera")

	for uniform: Dictionary in grass._material.shader.get_shader_uniform_list():
		var setting: StringName = uniform["name"]

		if ground_settings.has(setting):
			continue

		assert_eq(
			crater.get_shader_parameter(setting),
			grass._material.get_shader_parameter(setting),
			String(setting)
		)


func test_wilds_grass_tile_uses_blades_mesh_and_syncs_flower_child_material() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var chunk: WildsChunk = _flat_grass_chunk()
	var samples: Dictionary
	var grown: Dictionary
	var tile: MultiMeshInstance3D
	var flowers: MultiMeshInstance3D
	var ground: BlastGround = BlastGround.new()
	var area: Rect2 = Rect2(Vector2.ZERO, Vector2.ONE * WildsGrass.TILE_SIZE)

	grass.world_seed = WORLD_SEED
	add_child_autofree(grass)
	samples = grass._tile_samples(chunk, Vector2.ZERO)
	grown = {"coords": Vector2i.ZERO, "is_near": true, "samples": samples}
	grass._grow_tufts(grown)
	tile = grass._tile_node(grown)
	grass._tiles[Vector2i.ZERO] = tile
	grass.add_child(tile)
	flowers = tile.get_node_or_null(NodePath(WildsGrass.FLOWERS_NODE)) as MultiMeshInstance3D

	assert_eq(tile.multimesh.mesh, grass._blades, "ladrilho base usa malha só de lâminas")
	assert_not_null(flowers, "tufos com flor vão no filho dedicado")
	assert_eq(flowers.multimesh.mesh, grass._tuft, "filho de flores usa malha com cabeça")

	ground.size = WildsGrass.TILE_SIZE
	ground.has_grass = false
	add_child_autofree(ground)
	grass.lay_on_ground(area, ground)

	assert_ne(tile.material_override, grass._material)
	assert_eq(
		flowers.material_override, tile.material_override, "flores recebem material da cratera"
	)
	assert_gt(
		tile.multimesh.instance_count,
		flowers.multimesh.instance_count,
		"maioria dos tufos fica na malha leve de lâminas"
	)

	grass.lift_off_ground(area)

	assert_eq(tile.material_override, grass._material)
	assert_eq(flowers.material_override, grass._material)


func test_chunk_view_defaults_to_opaque_ground_without_discard() -> void:
	var opaque_material: ShaderMaterial = WildsChunkView.GROUND_OPAQUE_MATERIAL
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var scars: WildsScars = WildsScars.new()
	var spawn: Vector3
	var coords: Vector2i
	var view: WildsChunkView
	var scar: WildsScar

	assert_false(
		_without_comments(opaque_material.shader.code).contains("discard"),
		"shader opaco preserva Early-Z"
	)

	streamer.open_world(WORLD_SEED)
	scars.streamer = streamer
	add_child_autoqfree(scars)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)
	coords = WildsChunk.coords_of(spawn.x, spawn.z)
	view = streamer.get_node("Chunk_%d_%d" % [coords.x, coords.y]) as WildsChunkView

	assert_false(view.is_cutout_enabled(), "pedaço intacto usa chão opaco")
	assert_eq(view._ground.mesh.surface_get_material(0), opaque_material)

	scars.dig_crater(
		spawn,
		ExplosionEffect.WEAK_RADIUS * ExplosionSpell.CRATER_SHARE,
		ExplosionEffect.WEAK_RADIUS * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	scars.flush_jobs()
	scar = scars._scar_at(spawn)

	assert_true(view.is_cutout_enabled(), "pedaço sob cratera ativa shader de furo")

	scar.ground.restore()

	await wait_process_frames(2)

	assert_false(view.is_cutout_enabled(), "pedaço volta ao shader opaco depois de sarar")


func test_day_night_cycle_sends_meteor_count_and_caches_slot_arrays() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	var cycle: DayNightCycle = DayNightCycle.new()
	var slot: int
	var meteor: SkyMeteor

	material.shader = SKY_SHADER
	sky.sky_material = material
	env.sky = sky
	world_env.environment = env
	cycle.world_environment = world_env
	cycle.time_scale = 0.0
	add_child_autofree(world_env)
	add_child_autofree(cycle)
	slot = SkyEvents.slot_of(cycle.game_seconds)

	assert_eq(cycle._last_meteor_slot, slot)
	assert_true(is_same(cycle._meteors_of_slot(slot), cycle._meteors_of_slot(slot)))

	meteor = SkyMeteor.new(cycle.game_seconds - 0.1, 2.0, Vector3.UP, Vector3(0.2, 0.9, 0.2), 1.0)
	cycle._forced_meteors = [meteor]
	cycle.apply_sky()

	assert_eq(material.get_shader_parameter(&"meteor_count"), 1)


func test_wilds_scanners_skip_rescan_when_focus_is_within_threshold() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var focus: Node3D = Node3D.new()
	var grass: WildsGrass = WildsGrass.new()
	var clutter: WildsNearClutter = WildsNearClutter.new()
	var far_trees: WildsFarTrees = WildsFarTrees.new()

	add_child_autofree(focus)
	streamer.focus = focus
	streamer.terrain = WildsTerrain.new(WORLD_SEED)
	grass.streamer = streamer
	clutter.streamer = streamer
	far_trees.streamer = streamer
	add_child_autofree(grass)
	add_child_autofree(clutter)
	add_child_autofree(far_trees)

	grass._has_pending = false
	grass._last_center = Vector2.ZERO
	clutter._has_pending = false
	clutter._last_scan_center = Vector2.ZERO
	far_trees._has_settled_once = true
	far_trees._last_scan_center = Vector2.ZERO
	focus.global_position = Vector3(0.1, 0.0, 0.0)
	grass._process(0.016)
	clutter._process(0.016)
	far_trees._process(0.016)
	far_trees._material.set_shader_parameter(&"hole_radius", -99.0)
	far_trees._sync_horizon_hole()

	assert_eq(grass._last_center, Vector2.ZERO, "grama não revarre abaixo do limiar")
	assert_eq(clutter._last_scan_center, Vector2.ZERO, "detalhe miúdo não revarre abaixo do limiar")
	assert_eq(far_trees._last_scan_center, Vector2.ZERO, "impostores não revarrem abaixo do limiar")
	assert_almost_eq(
		far_trees._material.get_shader_parameter(&"hole_radius"),
		-99.0,
		0.001,
		"hole_radius não reescreve no shader quando foco e raio não mudam"
	)


func test_chimney_smoke_and_sun_through_glass_skip_redundant_updates() -> void:
	var smoke: ChimneySmoke = ChimneySmoke.new()
	var cycle: DayNightCycle = DayNightCycle.new()
	var glass: SunThroughGlass = SunThroughGlass.new()

	cycle.time_scale = 0.0
	add_child_autofree(cycle)
	smoke.day_night = cycle
	add_child_autofree(smoke)
	smoke._process(0.016)
	smoke._material.set_shader_parameter(&"smoke_color", Color.MAGENTA)
	smoke._process(0.016)

	assert_eq(
		smoke._material.get_shader_parameter(&"smoke_color"),
		Color.MAGENTA,
		"fumaça não reescreve shader quando a claridade não mudou"
	)

	glass.day_night = cycle
	glass.inward_normal = Vector3.BACK
	add_child_autofree(glass)
	cycle.sun_direction_now = Vector3(0.0, 0.5, -0.866).normalized()
	cycle.sunlight = 1.0
	glass._process(0.016)
	glass.light_energy = 77.0
	glass._process(0.016)

	assert_almost_eq(glass.light_energy, 77.0, 0.001, "vitral não atualiza com sol igual")


func test_grass_pusher_caches_last_sent_vector() -> void:
	var pusher: GrassPusher = GrassPusher.new()
	var expected: Vector4 = Vector4(4.0, 0.0, -3.0, GrassPusher.WALKING_RADIUS)

	add_child_autofree(pusher)
	pusher.global_position = Vector3(4.0, 0.0, -3.0)
	pusher._process(0.016)

	assert_eq(pusher._last_sent, expected, "guarda último valor enviado ao shader global")

	pusher.global_position = Vector3(5.0, 0.0, -3.0)
	pusher._process(0.016)

	assert_eq(
		pusher._last_sent,
		Vector4(5.0, 0.0, -3.0, GrassPusher.WALKING_RADIUS),
		"atualiza cache quando o jogador anda"
	)


func _flat_grass_chunk() -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var side: int = WildsChunk.SAMPLES_PER_SIDE

	for _index in side * side:
		chunk.heights.append(0.0)
		chunk.normals.append(Vector3.UP)
		chunk.colors.append(Color(WildsChunkBuilder.MEADOW_GRASS, 0.0))

	return chunk


func _without_comments(code: String) -> String:
	return RegEx.create_from_string("//.*").sub(code, "", true)


## A fila é ordenada pela distância euclidiana, não pela de Chebyshev. Depois de
## cada retirada e teleporte, o buraco do horizonte deve ser exatamente o mesmo
## que na varredura escalar de todos os pedidos restantes (inclusive os empates).
func test_horizon_hole_matches_full_pending_queue_at_every_pop() -> void:
	var streamer: WildsStreamer = WildsStreamer.new()

	for center: Vector2i in [Vector2i(-8, 3), Vector2i(72, -51), Vector2i.ZERO]:
		streamer._focus_coords = center
		streamer._plan_around(center)
		while not streamer._pending.is_empty():
			var reference: int = streamer.view_radius
			for coords: Vector2i in streamer._pending:
				var offset: Vector2i = (coords - center).abs()
				reference = mini(reference, maxi(offset.x, offset.y) - 1)
			assert_eq(streamer.complete_rings(), maxi(reference, 0))
			streamer._pending.pop_back()
		assert_eq(streamer.complete_rings(), streamer.view_radius)

	streamer.free()
