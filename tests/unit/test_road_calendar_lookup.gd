extends GutTest
## A busca da estrada não muda a cadência dos encontros nem a ordem dos trechos.

class MeasuredLine extends RoadLine:
	var projections: int = 0

	func nearest(spot: Vector2) -> float:
		projections += 1
		return super.nearest(spot)


func test_only_near_lines_are_projected_once_even_if_they_own_many_stretches() -> void:
	var line := MeasuredLine.new(_road(PackedVector2Array([Vector2.ZERO, Vector2(5000, 0)])))
	var far_line := MeasuredLine.new(
		_road(PackedVector2Array([Vector2(0, 10000), Vector2(5000, 10000)]))
	)
	var lines: Array[RoadLine] = [line, far_line]
	var calendar := RoadCalendar.new(lines, RoadGround.new())
	var spot := Vector2(1250, 10)

	assert_eq(calendar.stretches_near(spot, 380.0), [0, 1])
	assert_eq(line.projections, 1, "one curve projection even across adjacent stretches")
	assert_eq(far_line.projections, 0, "never walk a distant curve")


func test_queries_match_the_exhaustive_search_including_boundaries_and_bends() -> void:
	var lines: Array[RoadLine] = [
		RoadLine.new(_road(PackedVector2Array([
			Vector2(-2000, 0), Vector2(-2000, 500), Vector2(2000, 500), Vector2(2000, -500)
		]))),
		RoadLine.new(_road(PackedVector2Array([Vector2(-500, 0), Vector2(1500, 0)])))
	]
	var calendar := RoadCalendar.new(lines, RoadGround.new())
	var mismatches: Array = []

	for x in [-2400.0, -2000.0, -1000.0, 0.0, 500.0, 1000.0, 2000.0, 2004.0, 2384.0, 10000.0]:
		for y in [-500.0, -380.0, 0.0, 1.0, 380.0, 500.0, 880.0, 10000.0]:
			for reach in [0.0, 1.0, 60.0, 380.0, 4000.0]:
				var spot := Vector2(x, y)
				var expected := _exhaustive(calendar, spot, reach)

				if calendar.stretches_near(spot, reach) != expected:
					mismatches.append([spot, reach])

	assert_eq(mismatches, [], "same ordered indices as the original exact curve scan")


func _road(points: PackedVector2Array) -> Dictionary:
	return {"name": "probe", "kind": "road", "half": 4.0, "points": points}


func _exhaustive(calendar: RoadCalendar, spot: Vector2, reach: float) -> Array[int]:
	var indices: Array[int] = []

	for index in calendar.stretch_count():
		var stretch: Array = calendar._stretches[index]
		var line: RoadLine = stretch[0]
		var closest: float = clampf(line.nearest(spot), stretch[1], stretch[1] + stretch[2])

		if line.point_at(closest).distance_to(spot) < reach:
			indices.append(index)

	return indices
