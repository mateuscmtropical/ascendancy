extends GutTest
## Água por distância: cada pedaço do mundo tem a água de perto (lê a tela) até
## WATER_DETAIL_DISTANCE e a de longe (não lê a tela) dali em diante, na mesma malha; os valores
## do andar (sol, crateras, estilo) chegam às duas.


func after_each() -> void:
	WildsCraterWater.clear()


func test_a_chunk_shows_detailed_water_near_and_cheap_water_far() -> void:
	var view: WildsChunkView = _view_with_water()
	var near: MeshInstance3D = view.get_node("Water")
	var far: MeshInstance3D = view.get_node("WaterFar")

	assert_eq(far.mesh, near.mesh, "a mesma malha")
	assert_eq(near.visibility_range_end, WildsChunkView.WATER_DETAIL_DISTANCE)
	assert_eq(far.visibility_range_begin, WildsChunkView.WATER_DETAIL_DISTANCE)
	assert_eq(far.material_override, WildsChunkView.FAR_WATER_MATERIAL)


## Cada instância guarda a própria histerese da margem e nasce escondida: com margem, um pedaço
## que carrega com a água entre WATER_DETAIL_DISTANCE ± margem não mostrava nenhuma das duas.
func test_near_and_far_water_cover_every_distance_from_the_first_frame() -> void:
	var view: WildsChunkView = _view_with_water()
	var near: MeshInstance3D = view.get_node("Water")
	var far: MeshInstance3D = view.get_node("WaterFar")

	assert_eq(near.visibility_range_end_margin, 0.0, "sem histerese que nasce escondida")
	assert_eq(far.visibility_range_begin_margin, 0.0, "sem histerese que nasce escondida")
	assert_eq(near.visibility_range_begin, 0.0, "a de perto vai até a câmera")
	assert_eq(far.visibility_range_end, 0.0, "a de longe vai até o horizonte")


func test_the_far_water_never_reads_the_screen() -> void:
	var code: String = WildsChunkView.FAR_WATER_MATERIAL.shader.code

	assert_false(code.contains("hint_screen_texture"), "a de longe não paga a cópia da tela")
	assert_false(code.contains("hint_depth_texture"))


func test_craters_and_sunlight_reach_near_and_far_water() -> void:
	WildsCraterWater.add(Vector3(5.0, 0.0, 7.0), 3.0)
	WaterWorld.set_river_parameter(&"sunlight", 0.3)

	for material: ShaderMaterial in [WaterWorld.WATER_MATERIAL, WaterWorld.FAR_MATERIAL]:
		assert_eq(material.get_shader_parameter(&"crater_count"), 1)
		assert_almost_eq(material.get_shader_parameter(&"sunlight"), 0.3, 0.001)


func _view_with_water() -> WildsChunkView:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var view: WildsChunkView = WildsChunkView.new()

	chunk.water_vertices = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK])
	chunk.water_colors = PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK])
	chunk.water_indices = PackedInt32Array([0, 1, 2])
	view.chunk = chunk
	view._add_water()
	add_child_autofree(view)

	return view
