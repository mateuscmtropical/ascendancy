extends GutTest
## A tabela de tomadas do trailer "Ascend" (tests/promo/trailer4_shots*.gd) tem de estar completa e
## na ordem do dia: o diretor só lê esses campos e uma tomada mal escrita estraga a gravação.

const MIN_SHOTS: int = 30
const REQUIRED: PackedStringArray = ["name", "place", "facing_deg", "time", "seconds"]
const RIG_MODES: PackedStringArray = ["chase", "crane", "over_shoulder"]


func test_there_are_enough_takes_with_unique_names() -> void:
	var names: Dictionary[String, bool] = {}

	for shot in Trailer4Shots.all():
		names[shot["name"]] = true

	assert_gte(names.size(), MIN_SHOTS, "30+ takes")
	assert_eq(names.size(), Trailer4Shots.all().size(), "no repeated name")


func test_every_take_has_its_fields() -> void:
	for shot in Trailer4Shots.all():
		assert_true(shot.has_all(REQUIRED), "%s lacks a field" % shot.get("name", "?"))


func test_the_day_passes_only_once() -> void:
	var last: float = -1.0

	for shot in Trailer4Shots.all():
		assert_gte(float(shot["time"]), last, "%s goes back in the day" % shot["name"])
		last = float(shot["time"])


func test_events_are_known() -> void:
	for pair in _all_events():
		var event: Array = pair["event"]

		assert_true(event[1] in Trailer4Shots.KINDS, "%s: %s" % [pair["name"], event[1]])


func test_events_are_in_order() -> void:
	for shot in Trailer4Shots.all():
		var times: Array = (shot.get("events", []) as Array).map(
			func(event: Array) -> float: return float(event[0])
		)
		var sorted: Array = times.duplicate()

		sorted.sort()
		assert_eq(times, sorted, "%s: event out of order" % shot["name"])


func test_cameras_stay_behind_her() -> void:
	for shot in Trailer4Shots.all():
		if not shot.has("rig"):
			continue

		assert_true(shot["rig"]["mode"] in RIG_MODES, "%s: camera mode" % shot["name"])


func test_every_take_runs_long_enough_for_its_last_event() -> void:
	for pair in _all_events():
		assert_lt(float(pair["event"][0]), float(pair["seconds"]), "%s: late event" % pair["name"])


## Todos os eventos de todas as tomadas, cada um com o nome e a duração da tomada.
func _all_events() -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []

	for shot in Trailer4Shots.all():
		pairs.append_array(_events_of(shot))

	return pairs


## The events of one take, each with the take's name and length (a multi-line lambda inside the
## call above did not parse in Godot 4.7.2).
func _events_of(shot: Dictionary) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []

	for event in shot.get("events", []):
		pairs.append({"name": shot["name"], "seconds": shot["seconds"], "event": event})

	return pairs
