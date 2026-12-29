extends "res://tests/shots/eclipse_reel.gd"
## The chain of taps of the sword of black fire on one enemy, as by a player who does not stop.
## --from=side, three, front or player says where it is seen from, --only=1 to 3 is a held blow and
## --empty leaves nobody there, --hits=N stops the chain after N taps.
## --only=7 is him jumping. With --only=0, --review=first repeats a tap from three angles,
## --review=chain the four taps from three angles
## --review=final shows the calling, a run, the chain from two places and the three charges,
## and --review=all shows the chain followed by the three charges in the same recording.

const FROM: Dictionary[String, Array] = {
	"side": [-PI * 0.5, 7.0, 1.5, 2.95, 42.0, 0.98],
	"three": [-2.25, 5.2, 1.75, 1.35, 43.0, 0.95],
	"front": [-0.7, 5.6, 1.5, 1.2, 40.0, 1.0],
	"call": [0.42, 3.9, 1.2, 0.0, 38.0, 1.03],
	"run": [-2.0, 4.0, 1.5, 0.4, 44.0, 0.95],
}

var _eye: String = "side"
## --log=file writes every bone of both, frame by frame, for a drawing without a GPU.
var _log: FileAccess


func _run() -> void:
	_eye = _arguments.get("--from", "side")
	if _arguments.has("--log"):
		_log = FileAccess.open(_arguments["--log"], FileAccess.WRITE)
	await super()


func _summon(_angle: float) -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	_caption.get_parent().hide()

	if _arguments.get("--review", "") == "final":
		_eye = "call"
		_set_eye()
		await _click_slice(wheel.spells.find(_sword))
		await _shown("call", 4.4)

		return

	await _click_slice(wheel.spells.find(_sword))
	await _wait(2.6)
	_set_eye()
	await _wait(0.3)


func _part(level: int) -> void:
	if level == 7:
		await _jumps()

		return

	if _arguments.has("--measure"):
		_player._model.skeleton().skeleton_updated.connect(_measure)

	var review: String = _arguments.get("--review", "")
	var start: Vector3 = _player.global_position
	if review == "first":
		await _take(0, "three", false, 1)
		await _reset_stage(start)
		await _take(0, "side", true, 1)
		await _reset_stage(start)
		await _take(0, "player", false, 1)
	elif review == "chain":
		for from: String in ["side", "three", "player"]:
			await _take(0, from, false, 4)
			await _reset_stage(start)
	elif review == "final":
		_eye = "run"
		_send_action(&"move_forward", true)
		_send_action(&"sprint", true)
		await _wait(0.3)
		await _shown("run", 1.6)
		_send_action(&"move_forward", false)
		_send_action(&"sprint", false)
		await _reset_stage(start)
		await _take(0, "player", false, 4)

		for tier in 4:
			await _reset_stage(start)
			await _take(tier, "three", false, 4)
	elif review == "all":
		for tier in 4:
			if tier > 0:
				await _reset_stage(start)
			await _take(tier, "three", false, 4)
	else:
		await _take(level, _eye, _arguments.has("--empty"), _arguments.get("--hits", "4").to_int())

	print("Eclipse end frame ", Engine.get_frames_drawn(), " peak MiB ", _peak / 1048576.0)


func _shown(called: String, seconds: float) -> void:
	var first: int = Engine.get_frames_drawn()

	await _wait(seconds)
	print("CUES %s %d %d" % [called, first, Engine.get_frames_drawn()])


func _reset_stage(start: Vector3) -> void:
	await _clear()
	_player.global_position = start
	_player.velocity = Vector3.ZERO
	await _wait(0.2)


func _take(level: int, eye: String, empty: bool, taps: int) -> void:
	_eye = eye
	_set_eye()
	if not empty:
		_rival()

	await _wait(0.5)
	print("combo starts at frame ", Engine.get_frames_drawn())
	var first: int = Engine.get_frames_drawn()

	if level > 0:
		await _hold_attack(level)
		await _wait(2.4)
		print("CUES %s_%d %d %d" % [eye, level, first, Engine.get_frames_drawn()])

		return

	for index in mini(taps, EclipseBlows.CHAIN.size()):
		var blow: EclipseBlows.Blow = EclipseBlows.CHAIN[index]
		await _tap(CUT)
		if not _creatures.is_empty():
			_creatures[0].set_physics_process(true)
		await _wait(EclipseBlows.TIMES[blow].y - TAP_SECONDS + 0.1)

	await _wait(1.2)
	print("CUES %s_%d %d %d" % [eye, level, first, Engine.get_frames_drawn()])


## A jump on the spot and one on the run, with the sword and then without it.
func _jumps() -> void:
	for index in 2:
		print("jumps start at frame ", Engine.get_frames_drawn())
		await _tap(&"jump")
		await _wait(1.3)
		_send_action(&"move_forward", true)
		await _wait(0.5)
		await _tap(&"jump")
		await _wait(0.9)
		_send_action(&"move_forward", false)
		await _wait(0.5)

		if index == 0:
			await _tap(WeaponHands.TOGGLE_ACTION)
			await _wait(1.2)
			_start_over()
			await _wait(0.5)


func _process(delta: float) -> void:
	super(delta)

	if _is_looking and _lens.current:
		_set_eye()


func _set_eye() -> void:
	var at: Array = FROM.get(_eye, FROM["side"])

	if _eye == "player":
		_see_as_player()
	else:
		_view(at[0], at[1], at[2], at[3], at[4], at[5])


## World coordinates at the rendered pose, including planted feet and the actual tip of the blade.
func _measure() -> void:
	var rig: Skeleton3D = _player._model.skeleton()
	var motion: EclipseMotion = _sword._motion
	if not is_instance_valid(motion.pose):
		return
	var points: Array[Vector3] = []
	for bone in [&"pelvis", &"spine_03", &"hand_r", &"hand_l", &"ball_l", &"ball_r"]:
		points.append(rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone)).origin)
	var hilt: Transform3D = motion.pose.blade_transform()
	points.append(hilt.origin + hilt.basis.y * EclipseBlade.TIP)
	var health: float = -1.0
	if not _creatures.is_empty() and is_instance_valid(_creatures[0]):
		health = _creatures[0].vitals.value(Vitals.Pool.HEALTH)
	if _log != null:
		_write_bodies(hilt, motion.pose, health)
	print("EDGE ", Engine.get_frames_drawn(), " ", motion.pose.clock, " ", health, " ", points)


func _write_bodies(hilt: Transform3D, pose: EclipsePose, health: float) -> void:
	var line: Dictionary = {
		"frame": Engine.get_frames_drawn(),
		"clock": pose.clock,
		"blow": pose.blow if pose.is_striking else -1,
		"health": health,
		"blade": var_to_str(hilt),
		"him": _bones_of(_player._model.skeleton()),
	}

	if not _creatures.is_empty() and is_instance_valid(_creatures[0]):
		var rigs: Array[Node] = _creatures[0].find_children("*", "Skeleton3D", true, false)
		line["foe"] = _bones_of(rigs[0])

	_log.store_line(JSON.stringify(line))
	_log.flush()


static func _bones_of(rig: Skeleton3D) -> Dictionary:
	var found: Dictionary = {}

	for bone in rig.get_bone_count():
		found[rig.get_bone_name(bone)] = var_to_str(
			rig.global_transform * rig.get_bone_global_pose(bone)
		)

	return found
