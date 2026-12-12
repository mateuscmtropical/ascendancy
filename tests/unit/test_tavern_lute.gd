extends GutTest
## O menestrel da taverna (TavernLute): leva um alaúde preso ao osso do quadril, com os dois braços
## nele por IK, e a música sai dele (AudioStreamPlayer3D perto do assento, só com ele sentado).

const DAY_SECONDS: float = 1440.0
const MIDNIGHT: float = 0.75
const DUSK: float = 0.54
const IN_THE_HALL: Vector3 = Vector3(3.0, 0.5, -7.0)
const STEP_SECONDS: float = 1.0
## Do assento do menestrel ao tocador da música: a caixa do alaúde fica no colo dele.
const MUSIC_NEAR_BARD: float = 1.5

var _crowd: TavernCrowd
var _listener: Node3D


func before_each() -> void:
	_listener = Node3D.new()
	_crowd = TavernCrowd.new()
	_crowd.listener = _listener
	add_child_autofree(_crowd)
	add_child_autofree(_listener)
	_crowd.real_seconds_per_day = DAY_SECONDS
	_listener.global_position = IN_THE_HALL


func test_the_bard_carries_a_lute_on_the_hip_bone() -> void:
	_at(MIDNIGHT)
	var lute: TavernLute = _crowd.bard().lute()

	assert_not_null(lute, "o menestrel sentado tem o alaúde")
	assert_is(lute, BoneAttachment3D)
	assert_eq(lute.bone_name, TavernLute.HIP_BONE)
	assert_is(lute.get_parent(), Skeleton3D)
	assert_not_null(lute.instrument().get_node_or_null(TavernLute.LEFT_HAND_MARKER))
	assert_not_null(lute.instrument().get_node_or_null(TavernLute.RIGHT_HAND_MARKER))


func test_the_seated_bard_plays_with_both_arms_on_the_lute() -> void:
	_at(MIDNIGHT)
	var lute: TavernLute = _crowd.bard().lute()
	var ik: TwoBoneIK3D = _find_ik(lute.get_parent())

	assert_true(lute.is_playing())
	assert_not_null(ik, "os braços seguem o alaúde por IK")
	assert_eq(ik.get_setting_count(), 2)
	assert_true(ik.active)

	for arm in ik.get_setting_count():
		var target: Node = ik.get_node(ik.get_target_node(arm))

		assert_true(lute.is_ancestor_of(target), "a mão %d vai a um ponto do alaúde" % arm)


func test_only_the_bard_has_a_lute() -> void:
	_at(MIDNIGHT)

	var with_lute: Array = _crowd.guests().filter(
		func(guest: TavernGuest) -> bool: return guest.lute() != null
	)

	assert_eq(with_lute, [_crowd.bard()])


func test_walking_in_the_bard_carries_the_lute_on_his_back_with_arms_free() -> void:
	var bard: TavernGuest = _crowd.bard()

	_at(TavernSchedule.SUNSET + bard.seated_at - bard.walk_span(DAY_SECONDS) * 0.5)

	assert_eq(bard.phase(_crowd.time_of_day, DAY_SECONDS), TavernSchedule.Phase.ARRIVING)
	assert_not_null(bard.lute())
	assert_false(bard.lute().is_playing())
	assert_false(_find_ik(bard.lute().get_parent()).active)


func test_the_strum_swings_around_the_strings_and_stays_small() -> void:
	var offsets: Array[Vector3] = []

	for step in 20:
		offsets.append(TavernLute.strum_offset(step * 0.05))

	assert_true(offsets.any(func(offset: Vector3) -> bool: return offset.x > 0.0))
	assert_true(offsets.any(func(offset: Vector3) -> bool: return offset.x < 0.0))
	assert_true(offsets.all(func(offset: Vector3) -> bool: return offset.length() < 0.06))


func test_the_music_is_3d_and_comes_from_the_bard() -> void:
	var music: AudioStreamPlayer3D = _crowd.music_player()
	var bard_seat: Vector3 = _crowd.bard().path[-1]

	assert_lt(music.position.distance_to(bard_seat), MUSIC_NEAR_BARD)
	assert_gt(music.position.y, bard_seat.y, "a caixa do alaúde fica acima do assento")
	assert_eq(music.bus, &"Music")


func test_the_whole_hall_hears_it_and_the_street_does_not() -> void:
	var music: AudioStreamPlayer3D = _crowd.music_player()
	var farthest_in_hall: float = TavernCrowd.HALL_BOUNDS.size.length()

	assert_gt(music.max_distance, farthest_in_hall, "o salão inteiro ouve")
	assert_lt(music.max_distance, 60.0, "a rua e o resto da vila não")
	assert_lt(music.max_db, 0.0, "o teto não deixa o fade estourar de perto")


func test_the_music_waits_for_the_bard_to_sit() -> void:
	var bard: TavernGuest = _crowd.bard()

	_at(TavernSchedule.SUNSET + bard.seated_at - bard.walk_span(DAY_SECONDS) * 0.5)
	_run_seconds(5.0)
	assert_false(_crowd.is_music_playing(), "palco vazio, sem música")

	_at(MIDNIGHT)
	_run_seconds(5.0)
	assert_true(_crowd.is_music_playing())


func _at(time_of_day: float) -> void:
	_crowd.time_of_day = time_of_day
	_crowd.advance(0.0)


func _run_seconds(seconds: float) -> void:
	for step in int(seconds / STEP_SECONDS):
		_crowd.advance(STEP_SECONDS)


func _find_ik(skeleton: Node) -> TwoBoneIK3D:
	var found: Array[Node] = skeleton.find_children("*", "TwoBoneIK3D", false, false)

	return null if found.is_empty() else found[0] as TwoBoneIK3D
