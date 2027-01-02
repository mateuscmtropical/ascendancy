extends "res://tests/shots/keep_halls_film.gd"
## How Aldric comes to the fight and calls his sword, for looking at and filming (Movie Maker), in
## the hall of the game with its light. Runs on the version before it too. --takes=name,...:
##   rise_front, rise_side: he leaves the throne, from near;
##   march_front, march_side: he comes down the hall, the camera going with him;
##   enter: the same as the hero sees it, walking in from the door, with the shot of the game;
##   again: that one without the shot, as whoever fell and comes again;
##   call_front, call_side, call_far: the change to the second phase, in the middle of the hall,
##   from before him, from his side, and with the throne and him in one picture;
##   call: the same as the hero sees it; call_near: with him by the throne.
## Each prints "CUES name first_frame last_frame".

## All in metres of the plan (HallsDressing).
const SEATED: Vector3 = Vector3(-6.7, 4.64, -20.0)
const DOORWAY: Vector3 = Vector3(39.0, 3.25, -20.0)
const MIDDLE: Vector3 = Vector3(11.0, 3.2, -20.0)
const RISE_EYES: Dictionary[String, Array] = {
	"rise_front": [Vector3(0.9, 5.3, -18.1), Vector3(-6.2, 6.15, -20.1), 44.0],
	"rise_side": [Vector3(-4.9, 5.7, -13.6), Vector3(-6.1, 5.95, -20.0), 42.0],
}
## From him: ahead, up and to his left; where the camera looks (up), and its angle.
const MARCH_EYES: Dictionary[String, Vector3] = {
	"march_front": Vector3(5.6, 1.35, 0.9), "march_side": Vector3(0.8, 1.35, 6.2)
}
const CALL_EYES: Dictionary[String, Array] = {
	"call_front": [Vector3(6.2, 1.5, 1.9), Vector3(0.0, 1.7, 0.0), 48.0],
	"call_side": [Vector3(0.9, 1.6, 7.6), Vector3(0.0, 1.8, 0.0), 48.0],
	"call_far": [Vector3(-5.0, 3.6, 11.0), Vector3(-7.5, 1.9, 0.0), 75.0],
}
const SITS: float = 1.0
const RISES: float = 7.0
const MARCHES_FROM: float = 3.4
const MARCHES: float = 9.5
const ENTERS: float = 17.0
const CALLS: float = 5.4


func _run() -> void:
	await _enter_halls(false)
	await get_tree().create_timer(READY_SECONDS).timeout

	for take in _arguments.get("--takes", "rise_front,call_front").split(",", false):
		if take in RISE_EYES:
			await _film_rise(take)
		elif take in MARCH_EYES:
			await _film_march(take)
		elif take in ["enter", "again"]:
			await _film_entrance(take)
		else:
			await _film_call(take)

	get_tree().quit()


func _film_rise(take: String) -> void:
	var eye: Array = RISE_EYES[take]
	var first: int

	await _await_him(take)
	_lens.make_current()
	_lens.fov = eye[2]
	_lens.look_at_from_position(_halls.to_global(eye[0]), _halls.to_global(eye[1]))
	first = Engine.get_process_frames()
	await get_tree().create_timer(SITS).timeout
	_player.global_position = _halls.to_global(DOORWAY)
	await get_tree().create_timer(RISES).timeout
	_cut(take, first)


func _film_march(take: String) -> void:
	var first: int

	await _await_him(take)
	_lens.make_current()
	_lens.fov = 46.0
	_player.global_position = _halls.to_global(DOORWAY)
	await get_tree().create_timer(MARCHES_FROM).timeout
	first = Engine.get_process_frames()
	await _go_with_him(MARCH_EYES[take], MARCHES - MARCHES_FROM)
	_cut(take, first)


func _go_with_him(eye: Vector3, seconds: float) -> void:
	var gone: float = 0.0
	var height: float = _halls.fight.boss.global_position.y

	while gone < seconds:
		var him: Vector3 = _halls.fight.boss.global_position

		gone += get_process_delta_time()
		height = lerpf(height, him.y, 0.06)
		him.y = height
		_lens.look_at_from_position(
			him + _halls.global_basis * Vector3(eye.x, eye.y, eye.z), him + Vector3.UP * 1.3
		)
		await get_tree().process_frame


func _film_entrance(take: String) -> void:
	var first: int

	await _await_him(take)
	_show_words(true)
	await _begin(DOORWAY + Vector3(3.0, 0.0, 0.0), SEATED)
	first = Engine.get_process_frames()
	Input.action_press(&"move_forward")
	await _watch_him(ENTERS, 3.0)
	_cut(take, first)


## The camera of the game on him, for so long; the hero walks on until he is this near (m).
func _watch_him(seconds: float, near: float = 0.0) -> void:
	var gone: float = 0.0

	while gone < seconds:
		var him: Vector3 = _halls.fight.boss.global_position

		if _player.global_position.distance_to(him) < near:
			Input.action_release(&"move_forward")

		_combat.camera.look_toward(him + Vector3.UP * 1.2, -0.05, -0.25, 0.1)
		_spare_hero()
		gone += get_process_delta_time()
		await get_tree().process_frame

	Input.action_release(&"move_forward")


func _film_call(take: String) -> void:
	var boss: Boss
	var spot: Vector3 = SEATED + Vector3(4.6, -1.44, 1.2) if take == "call_near" else MIDDLE
	var first: int

	await _await_him(take)
	boss = _halls.fight.boss
	_player.global_position = _halls.to_global(DOORWAY)

	while boss.state() in [Boss.State.WAITING, Boss.State.RISING]:
		await get_tree().process_frame

	boss.global_position = _halls.to_global(spot)
	_player.global_position = _halls.to_global(spot + Vector3(4.2, 0.1, -0.8))
	_combat.model.global_rotation.y = atan2(-1.0, 0.0)
	_combat.vitals.god_mode = true

	if take in CALL_EYES:
		_lens.make_current()
		_lens.fov = CALL_EYES[take][2]
		_lens.look_at_from_position(
			_halls.to_global(spot + CALL_EYES[take][0]), _halls.to_global(spot + CALL_EYES[take][1])
		)
		_player.hide()
	else:
		_show_words(true)
		_player.make_camera_current()
		_combat.camera.look_toward(boss.global_position + Vector3.UP, -0.05, -0.25)

	await get_tree().create_timer(0.3).timeout
	first = Engine.get_process_frames()
	BossVow.start(boss)
	await _watch_him(CALLS)
	_cut(take, first)
	_player.show()


## He sits, and the hero is far from the door of his hall.
func _await_him(take: String) -> void:
	# The shot of the game only in the take that is seen as the hero sees it.
	BossShot.seen.clear()

	if take != "enter":
		BossShot.seen[&"boss_2"] = true

	_halls.fight.restore()
	_combat.let_go_of_the_fight()
	_show_words(false)
	_player.velocity = Vector3.ZERO
	_player.is_input_enabled = true
	_player.global_position = _halls.to_global(DOORWAY + Vector3(6.0, 0.0, 0.0))
	await get_tree().create_timer(0.6).timeout
