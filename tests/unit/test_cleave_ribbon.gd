extends GutTest
## O corte riscado voa como uma lâmina só com a forma do risco (CleaveRibbon), não uma meia-lua por
## trecho (o dono via várias iguais).

const SCREEN_HEIGHT: float = 1080.0


func test_the_ribbon_keeps_the_drawn_shape_at_any_depth() -> void:
	var rays: Array[Vector3] = [
		Vector3(-0.3, 0.1, -1.0).normalized(),
		Vector3(0.0, -0.2, -1.0).normalized(),
		Vector3(0.3, 0.1, -1.0).normalized(),
	]
	var near: PackedVector3Array = CleaveRibbon.points_at(Vector3.ZERO, Vector3.FORWARD, rays, 5.0)
	var far: PackedVector3Array = CleaveRibbon.points_at(Vector3.ZERO, Vector3.FORWARD, rays, 20.0)

	for index in rays.size():
		assert_almost_eq(near[index].z, -5.0, 0.001, "on the plane at that depth")
		assert_almost_eq(far[index], near[index] * 4.0, Vector3.ONE * 0.001, "same shape, bigger")


func test_a_drawn_stroke_gives_one_ray_per_outline_point_in_order() -> void:
	var spell: CleaveSpell = CleaveSpell.new()
	var outline: PackedVector2Array
	var parts: Array[CleaveSight]

	autofree(spell)
	spell.stroke.extend(Vector2(200.0, 0.0), SCREEN_HEIGHT)

	for corner: Vector2 in [Vector2(-200.0, 150.0), Vector2(-200.0, -150.0)]:
		_extend_in_steps(spell.stroke, corner)

	outline = spell.stroke.outline()
	spell.view = func(ends: Array[Vector2]) -> CleaveSight:
		return CleaveSight.new(
			Vector3.ZERO,
			Vector3(ends[0].x, -ends[0].y, -800.0),
			Vector3(ends[1].x, -ends[1].y, -800.0)
		)

	parts = spell._sights_of_stroke()

	assert_eq(spell._stroke_rays.size(), outline.size())
	assert_eq(parts.size(), outline.size() - 1, "the hits still go per stretch")

	for index in outline.size():
		var expected: Vector3 = Vector3(outline[index].x, -outline[index].y, -800.0).normalized()

		assert_almost_eq(spell._stroke_rays[index], expected, Vector3.ONE * 0.001)


func _extend_in_steps(stroke: CleaveStroke, move: Vector2) -> void:
	for _step in 30:
		stroke.extend(move / 30.0, SCREEN_HEIGHT)
