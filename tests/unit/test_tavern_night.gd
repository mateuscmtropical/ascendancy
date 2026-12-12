extends GutTest
## A taverna de noite: a casa enche até as 19h30 (0.5625 no relógio do céu), esvazia ao
## amanhecer, a música só toca dentro e de noite, e cada freguês tem um lugar próprio.

const NOON: float = 0.25
const SEVEN_THIRTY_PM: float = 0.5625
const MIDNIGHT: float = 0.75
const DUSK: float = 0.54
const BEFORE_DAWN: float = 0.99
const AFTER_DAWN: float = 0.03
const DAY_SECONDS: float = 1440.0
const FAR: Vector3 = Vector3(0.0, 0.0, 200.0)
const IN_THE_HALL: Vector3 = Vector3(3.0, 0.5, -7.0)
const STEP_SECONDS: float = 1.0

var _crowd: TavernCrowd
var _listener: Node3D


func before_each() -> void:
	_listener = Node3D.new()
	_crowd = TavernCrowd.new()
	_crowd.listener = _listener
	add_child_autofree(_crowd)
	add_child_autofree(_listener)
	_crowd.real_seconds_per_day = DAY_SECONDS
	_listener.global_position = FAR


func test_nobody_is_inside_by_day() -> void:
	_at(NOON)

	assert_eq(_crowd.guests_inside(), 0)


func test_everybody_called_is_seated_at_seven_thirty() -> void:
	_at(SEVEN_THIRTY_PM)

	assert_eq(_crowd.guests_inside(), _crowd.guest_count_tonight())
	assert_between(_crowd.guest_count_tonight(), 8, 14)


func test_they_are_still_walking_in_at_dusk() -> void:
	_at(DUSK)

	assert_eq(_crowd.guests_inside(), 0)
	assert_true(_crowd.guests().any(_is_arriving))


func test_the_house_stays_full_through_the_night() -> void:
	_at(MIDNIGHT)

	assert_eq(_crowd.guests_inside(), _crowd.guest_count_tonight())


func test_they_leave_at_dawn() -> void:
	_at(BEFORE_DAWN)
	assert_true(_crowd.guests().any(_is_leaving))

	_at(AFTER_DAWN)
	assert_eq(_crowd.guests_inside(), 0)
	assert_false(_crowd.guests().any(_is_leaving))


func test_the_night_calls_between_eight_and_fourteen_and_varies() -> void:
	var counts: Dictionary = {}

	for night in 30:
		counts[TavernSchedule.headcount_for(night, 8, 14)] = true

	assert_gt(counts.size(), 3)
	assert_true(counts.keys().all(func(count: int) -> bool: return count >= 8 and count <= 14))


func test_the_night_number_changes_at_sunset_not_at_midnight() -> void:
	var cycle: float = DAY_SECONDS
	var before_sunset: int = TavernSchedule.night_index(cycle * 0.49, cycle, 0.0)
	var after_sunset: int = TavernSchedule.night_index(cycle * 0.51, cycle, 0.0)
	var after_midnight: int = TavernSchedule.night_index(cycle * 0.76, cycle, 0.0)
	var before_dawn: int = TavernSchedule.night_index(cycle * 0.99, cycle, 0.0)

	assert_ne(before_sunset, after_sunset)
	assert_eq(after_sunset, after_midnight)
	assert_eq(after_sunset, before_dawn)


func test_music_plays_only_inside_and_at_night() -> void:
	_at(MIDNIGHT)
	_listener.global_position = FAR
	_run_seconds(5.0)
	assert_false(_crowd.is_music_playing(), "outside at night")

	_listener.global_position = IN_THE_HALL
	_run_seconds(5.0)
	assert_true(_crowd.is_music_playing(), "inside at night")

	_at(NOON)
	_run_seconds(5.0)
	assert_false(_crowd.is_music_playing(), "inside by day")


func test_music_fades_out_when_the_player_leaves() -> void:
	_at(MIDNIGHT)
	_listener.global_position = IN_THE_HALL
	_run_seconds(5.0)

	_listener.global_position = FAR
	_run_seconds(5.0)

	assert_false(_crowd.is_music_playing())


func test_the_town_music_ducks_while_the_tavern_plays() -> void:
	var soundscape: Soundscape = Soundscape.new()

	autofree(soundscape)
	_crowd.soundscape = soundscape
	_at(MIDNIGHT)
	_listener.global_position = IN_THE_HALL
	_run_seconds(5.0)
	assert_lt(soundscape.interior_duck_db, -30.0)

	_listener.global_position = FAR
	_run_seconds(5.0)
	assert_eq(soundscape.interior_duck_db, 0.0)


func test_the_murmur_is_heard_outside_only_muffled() -> void:
	_at(MIDNIGHT)
	_listener.global_position = Vector3(8.0, 0.5, 14.0)
	_run_seconds(3.0)
	var outside_db: float = _crowd.murmur_db()
	var outside_cutoff: float = _crowd.murmur_cutoff_hz()

	_listener.global_position = IN_THE_HALL
	_run_seconds(3.0)

	assert_true(_crowd.is_murmur_playing())
	assert_gt(_crowd.murmur_db(), outside_db + 6.0)
	assert_gt(_crowd.murmur_cutoff_hz(), outside_cutoff * 4.0)


func test_a_listener_in_the_hall_sees_the_guests_and_far_away_nothing() -> void:
	_at(MIDNIGHT)
	_listener.global_position = IN_THE_HALL
	_crowd.advance(0.1)
	var seen: int = (
		_crowd.guests().filter(func(guest: TavernGuest) -> bool: return guest.has_model()).size()
	)

	assert_eq(seen, _crowd.guest_count_tonight())

	_listener.global_position = FAR
	_crowd.advance(0.1)

	assert_false(_crowd.guests().any(func(guest: TavernGuest) -> bool: return guest.has_model()))


func test_the_voice_hook_uses_lines_when_there_are_some() -> void:
	var line: AudioStreamWAV = AudioStreamWAV.new()

	_crowd.lines_by_archetype.clear()

	assert_eq(_crowd.voice_for(&"villager"), TavernCrowd.LAUGH_STREAM, "no clips yet")

	_crowd.lines_by_archetype[&"villager"] = [line]

	assert_eq(_crowd.voice_for(&"villager"), line)
	assert_eq(_crowd.voice_for(&"adventurer"), TavernCrowd.LAUGH_STREAM)


func test_every_seat_is_in_the_hall_and_apart_from_the_others() -> void:
	var seats: Array[Dictionary] = TavernSeats.roster()
	var points: PackedVector3Array = PackedVector3Array()

	for seat in seats:
		points.append(seat["seat"])
		assert_true(TavernCrowd.HALL_BOUNDS.has_point(seat["seat"] + Vector3.UP * 0.1))

	assert_eq(seats.size(), 14)
	assert_gt(_closest_pair(points), 0.8)


func test_the_walk_starts_in_the_street_and_ends_in_the_seat() -> void:
	var guest: TavernGuest = _crowd.guests()[1]
	var lengths: PackedFloat32Array = TavernGuest.lengths_of(guest.path)

	assert_eq(TavernGuest.point_at(guest.path, lengths, 0.0), guest.path[0])
	assert_eq(TavernGuest.point_at(guest.path, lengths, 1.0), guest.path[-1])
	assert_gt(guest.path[0].z, 0.0, "starts in the street, in front of the facade")


func test_the_way_up_to_the_terrace_climbs_the_ramp() -> void:
	var guest: TavernGuest = _crowd.guests()[9]
	var heights: Array = Array(guest.path).map(func(point: Vector3) -> float: return point.y)

	assert_almost_eq(float(heights.max()), TavernSeats.TERRACE_Y, 0.001)
	assert_eq(heights.min(), 0.0)


func _at(time_of_day: float) -> void:
	_crowd.time_of_day = time_of_day
	_crowd.advance(0.0)


func _run_seconds(seconds: float) -> void:
	for step in int(seconds / STEP_SECONDS):
		_crowd.advance(STEP_SECONDS)


func _is_arriving(guest: TavernGuest) -> bool:
	return guest.phase(_crowd.time_of_day, DAY_SECONDS) == TavernSchedule.Phase.ARRIVING


func _is_leaving(guest: TavernGuest) -> bool:
	return guest.phase(_crowd.time_of_day, DAY_SECONDS) == TavernSchedule.Phase.LEAVING


func _closest_pair(points: PackedVector3Array) -> float:
	var closest: float = INF

	for index in points.size():
		closest = minf(closest, _closest_to(points, index))

	return closest


func _closest_to(points: PackedVector3Array, index: int) -> float:
	var others: Array = Array(points).filter(
		func(point: Vector3) -> bool: return point != points[index]
	)

	return others.map(func(point: Vector3) -> float: return point.distance_to(points[index])).min()
