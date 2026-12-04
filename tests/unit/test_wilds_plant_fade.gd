extends GutTest
## A planta some com a distância pelo material, no passe opaco (WildsPlantFade), e não pelo sumiço
## de grupo do motor, que a mandava para o passe transparente.

const ROCK: WildsFlora.Kind = WildsFlora.Kind.ROCK
const TREE: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_ROUND
const RINGS_BY_USE: Dictionary[WildsThinCrown.Use, int] = {
	WildsThinCrown.Use.WHOLE: WildsThinCrown.WHOLE_RINGS,
	WildsThinCrown.Use.MIDDLE: WildsThinCrown.WHOLE_RINGS + 1,
	WildsThinCrown.Use.FAR: 6,
}


func test_every_material_of_a_plant_fades_wherever_it_can_be_that_far() -> void:
	for kind: WildsFlora.Kind in WildsFlora.Kind.values():
		for use in RINGS_BY_USE:
			_check_kind(kind, use)


func test_a_group_is_drawn_until_its_nearest_plant_is_gone() -> void:
	for kind: WildsFlora.Kind in WildsFlora.Kind.values():
		var cell: float = WildsChunk.SIZE / WildsFlora.rules()[kind].cells
		var corner: float = (Vector2.ONE * cell / 2.0).length()
		var content: WildsChunkContent = _content_with(kind)

		for group: MultiMeshInstance3D in content.groups_of(kind):
			assert_gt(group.visibility_range_end - corner, WildsPlantFade.window_of(kind).y - 0.01)
			assert_eq(
				group.visibility_range_fade_mode,
				GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED,
				"o sumiço do motor é no passe transparente"
			)


func test_the_impostor_covers_every_dot_the_tree_leaves() -> void:
	var window: Vector2 = WildsPlantFade.window_of(TREE)

	for meters in range(floori(window.x), ceili(window.y) + 1):
		var left: float = 1.0 - smoothstep(window.x, window.y, meters)
		var impostor: float = smoothstep(
			WildsImpostors.FADE_IN_START, WildsImpostors.FADE_IN_END, meters
		)

		assert_gte(left + impostor, 1.0, "a %d m" % meters)


func test_a_rock_fades_only_after_its_shadow_is_gone() -> void:
	var content: WildsChunkContent = _content_with(ROCK)
	var group: MultiMeshInstance3D = content.groups_of(ROCK)[0]
	var whole: Mesh = group.multimesh.mesh

	content.set_crown(WildsThinCrown.Use.MIDDLE)
	assert_eq(group.multimesh.mesh, whole, "na sombra a distância seria até o sol")
	content.set_shadowed(false)
	assert_true(_fades(group.multimesh.mesh.surface_get_material(0), ROCK))
	content.set_shadowed(true)
	assert_eq(group.multimesh.mesh, whole)


## O detalhe miúdo de perto usa as mesmas malhas, com a faixa dele.
func test_the_near_clutter_fades_by_its_own_window() -> void:
	var clutter: WildsNearClutter = autofree(WildsNearClutter.new())
	var plants: PackedFloat32Array = PackedFloat32Array()
	var tile: Node3D

	WildsFlora.append_transform(plants, Vector3.ONE, 0.0, Vector3.ONE)
	tile = autofree(clutter._tile_node(Vector2.ZERO, {WildsClutter.Prop.FLOWER_SMALL: plants}))

	for group: MultiMeshInstance3D in tile.get_children():
		var material: BaseMaterial3D = group.multimesh.mesh.surface_get_material(0)

		assert_eq(material.distance_fade_mode, BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER)
		assert_eq(material.distance_fade_min_distance, WildsClutter.FADE_WINDOW.y)
		assert_gt(group.visibility_range_end, WildsClutter.FADE_WINDOW.y)
		assert_eq(
			group.visibility_range_fade_mode, GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		)


## Copiar malha e material espera a thread de desenho: o primeiro arbusto de cada espécie no caminho
## segurava o jogo por um quadro.
func test_no_plant_is_copied_after_the_world_is_ready() -> void:
	var falls: WildsTreeFalls = add_child_autofree(WildsTreeFalls.new())
	var made: Array

	WildsPlantFade._fading.clear()
	add_child_autofree(WildsNearClutter.new())
	WildsFlora.Kind.values().map(falls.prepare)
	made = WildsPlantFade._fading.keys()

	assert_gt(made.size(), 0)
	_wear_everything()
	assert_eq(WildsPlantFade._fading.keys(), made)


func test_a_leaf_copy_keeps_every_parameter() -> void:
	var leaves: ShaderMaterial = WildsChunkContent.meshes_of(TREE)[0].surface_get_material(1)
	var copy: ShaderMaterial = WildsFoliage.with_shader(leaves, WildsFoliage.FADING_SHADER)

	for uniform: Dictionary in leaves.shader.get_shader_uniform_list():
		var parameter: StringName = uniform["name"]

		assert_eq(
			copy.get_shader_parameter(parameter), leaves.get_shader_parameter(parameter), parameter
		)


func test_a_falling_tree_fades_like_the_standing_one() -> void:
	var window: Vector2 = WildsPlantFade.window_of(TREE)
	var mesh: Mesh = WildsPlantFade.mesh_of(WildsChunkContent.meshes_of(TREE)[0], window)

	for surface in mesh.get_surface_count():
		var falling: ShaderMaterial = WildsFallingGroup.falling_material(
			mesh.surface_get_material(surface)
		)

		assert_eq(falling.get_shader_parameter(&"fade_start"), window.x)
		assert_eq(falling.get_shader_parameter(&"fade_end"), window.y)
		assert_true(_declares_fade(falling.shader), "o shader que cai sabe sumir")


func _wear_everything() -> void:
	for kind: WildsFlora.Kind in WildsFlora.Kind.values():
		for use in RINGS_BY_USE:
			for mesh: Mesh in WildsChunkContent.meshes_of(kind):
				WildsPlantFade.worn_at(WildsThinCrown.of(mesh, use), kind, use)

	for kind: WildsFlora.Kind in WildsClutter.FLORA_KIND_BY_PROP.values():
		WildsChunkContent.meshes_of(kind).map(WildsNearClutter._fading)


func _check_kind(kind: WildsFlora.Kind, use: WildsThinCrown.Use) -> void:
	var window: Vector2 = WildsPlantFade.window_of(kind)
	var farthest: float = (Vector2.ONE * WildsChunk.SIZE * (RINGS_BY_USE[use] + 1)).length()
	var label: String = "%s %s" % [WildsFlora.Kind.find_key(kind), use]

	for mesh: Mesh in WildsChunkContent.meshes_of(kind):
		var worn: Mesh = WildsPlantFade.worn_at(mesh, kind, use)

		if farthest < window.x:
			assert_eq(worn, mesh, "%s: perto não paga o recorte" % label)
			continue

		for surface in worn.get_surface_count():
			assert_true(_fades(worn.surface_get_material(surface), kind), label)


func _fades(material: Material, kind: WildsFlora.Kind) -> bool:
	var window: Vector2 = WildsPlantFade.window_of(kind)
	var leaves: ShaderMaterial = material as ShaderMaterial
	var solid: BaseMaterial3D = material as BaseMaterial3D

	if leaves != null:
		return (
			_declares_fade(leaves.shader)
			and leaves.get_shader_parameter(&"fade_start") == window.x
			and leaves.get_shader_parameter(&"fade_end") == window.y
		)

	return (
		solid.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		and solid.distance_fade_max_distance == window.x
		and solid.distance_fade_min_distance == window.y
	)


func _declares_fade(shader: Shader) -> bool:
	return shader.get_shader_uniform_list().any(
		func(uniform: Dictionary) -> bool: return uniform["name"] == "fade_start"
	)


func _content_with(kind: WildsFlora.Kind) -> WildsChunkContent:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var plants: PackedFloat32Array = PackedFloat32Array()

	WildsFlora.append_transform(plants, Vector3(16.0, 0.0, 16.0), 0.0, Vector3.ONE)
	chunk.flora[kind] = plants

	return add_child_autofree(WildsChunkContent.build(chunk))
