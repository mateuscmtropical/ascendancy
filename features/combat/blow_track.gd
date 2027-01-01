extends AnimationPlayer
## Uma faixa de eventos por golpe, compartilhada entre as pegadas. Avanço manual no tempo
## do clipe para que a física receba o acerto antes de trocar de golpe, mesmo em quadro longo.

## Of two keys at the same moment a track keeps only the last: the ribbon has one of its own, for
## the cuts where it starts with the sound.
enum { RIBBON, BLOW }

var _library: AnimationLibrary = AnimationLibrary.new()
var _fighter: UnarmedFighter


func _init() -> void:
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	root_node = ^"."
	add_animation_library(&"", _library)


func begin(move: FighterMoves.Move) -> void:
	_fighter = get_parent()
	var lead: float = FlowClips.lead_of(_fighter.animation_of(move))
	var key: StringName = "%d_%d" % [move, roundi(lead * 1000.0)]
	if not _library.has_animation(key):
		var clip: Animation = Animation.new()
		var contact: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		clip.length = MoveTimes.LENGTH_SECONDS_BY_MOVE[move]
		for track: int in [RIBBON, BLOW]:
			clip.add_track(Animation.TYPE_METHOD)
			clip.track_set_path(track, ^".")
		if FighterMoves.SLASH_MOVES.has(move):
			_key(clip, RIBBON, contact - lead, &"_arc", [true])
			_key(clip, RIBBON, contact + BladeTrail.TAIL_SECONDS, &"_arc", [false])
		_key(clip, BLOW, contact - UnarmedFighter.SWING_LEAD_SECONDS, &"_swing")
		_key(clip, BLOW, contact, &"_contact")
		_library.add_animation(key, clip)
	stop()
	play(key)


func _key(
	clip: Animation, track: int, seconds: float, method: StringName, args: Array = []
) -> void:
	clip.track_insert_key(track, maxf(seconds, 0.0), {"method": method, "args": args})


func _arc(enabled: bool) -> void:
	_fighter.arc_changed.emit(enabled)


func _swing() -> void:
	_fighter.swing_started.emit(_fighter.current_attack())


func _contact() -> void:
	var move: FighterMoves.Move = _fighter.current_move()
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	var advanced: float = _fighter.move_seconds()
	var poses: AnimationPlayer = _poses_of(move)
	var shown: float = poses.current_animation_position if poses != null else strike

	_fighter._move_seconds = strike
	_fighter._has_struck = true

	if poses != null:
		poses.seek(strike, true)

	_fighter.strike_reached.emit(move)
	poses = _poses_of(move)

	# Ao soltar a pose, a mistura para a guarda recua a lâmina em vez de cruzar o escudo.
	if _fighter.was_blocked and poses != null:
		poses.play(poses.current_animation, 0.0, -_fighter.animation_speed_of(move))

	if not HitFreeze.is_held(_fighter.runner) and _fighter.current_move() == move:
		_fighter._move_seconds = advanced

		# Nothing stopped him: his player of poses goes on by itself in this same frame. From the
		# strike it would show two frames in one, where the blade is fastest.
		if poses != null and not _fighter.was_blocked:
			poses.seek(minf(shown, strike))


## Who poses the hero, if he is in the clip of that blow (HitFreeze says why by name).
func _poses_of(move: FighterMoves.Move) -> AnimationPlayer:
	var runner: Node = _fighter.runner
	var poses: AnimationPlayer = (
		runner.call(&"pose_player")
		if runner != null and runner.has_method(&"pose_player")
		else null
	)

	if poses == null or poses.current_animation != String(_fighter.animation_of(move)):
		return null

	return poses
