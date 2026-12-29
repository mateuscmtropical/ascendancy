extends GutTest
## A bússola só encurta a lista; a prioridade, a folga de retirada e o número por passo não mudam.

func test_walking_and_map_jumps_keep_the_same_pieces_in_the_same_order() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var sides := Roadsides.new(func(_x: float, _z: float) -> float: return 0.0, null, hero)
	var expected_runs: Dictionary[int, bool] = {}
	var expected_singles: Dictionary[int, bool] = {}
	var here := Vector2(-90000.0, 90000.0)
	var run: RoadsidePlan.Run = sides.runs[0]
	var single: RoadsidePlan.Single = RoadsidePlan.singles()[0]
	var on_edge := run.middle + Vector2.RIGHT * (Roadsides.RUN_SEEN + run.reach + Roadsides.WAKE_ROOM)
	var path: Array[Vector2] = [
		here, on_edge + Vector2.RIGHT, on_edge - Vector2.RIGHT, run.middle, run.middle,
		run.middle, run.middle + Vector2(14.5, -12.5), run.middle + Vector2(126, 0),
		run.middle + Vector2(130, 0), single.at, single.at, here, single.at, run.middle, here,
	]

	add_child_autofree(sides)
	sides.set_process(false)

	for point in path:
		_step_reference(sides.runs, point, expected_runs, expected_singles)
		sides.look_around(point)
		assert_eq(sides._runs.keys(), expected_runs.keys(), "ordered runs at %s" % point)
		assert_eq(sides._singles.keys(), expected_singles.keys(), "ordered singles at %s" % point)


func _step_reference(
	runs: Array[RoadsidePlan.Run], here: Vector2,
	shown_runs: Dictionary[int, bool], shown_singles: Dictionary[int, bool]
) -> void:
	var next_run: int = -1
	var next_single: int = -1
	var least: float = INF

	for run in runs:
		var away: float = run.middle.distance_to(here) - run.reach - Roadsides.RUN_SEEN

		if shown_runs.has(run.number):
			if away > Roadsides.SLEEP_ROOM:
				shown_runs.erase(run.number)
		elif away < Roadsides.WAKE_ROOM and away < least:
			next_run = run.number
			least = away

	least = INF
	for single in RoadsidePlan.singles():
		var distance: float = single.at.distance_to(here)
		var away: float = distance - Roadsides.SEEN[single.kind]

		if shown_singles.has(single.number):
			if away > Roadsides.SLEEP_ROOM:
				shown_singles.erase(single.number)
		elif away < Roadsides.WAKE_ROOM and distance < least:
			next_single = single.number
			least = distance

	if next_run >= 0:
		shown_runs[next_run] = true
	if next_single >= 0:
		shown_singles[next_single] = true
