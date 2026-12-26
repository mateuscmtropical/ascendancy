extends AnimationPlayer
## Uma faixa de eventos por golpe, compartilhada entre as pegadas. Avanço manual no tempo
## do clipe para que a física receba o acerto antes de trocar de golpe, mesmo em quadro longo.

var _library: AnimationLibrary = AnimationLibrary.new()
var _fighter: UnarmedFighter


func _init() -> void:
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	root_node = ^"."
	add_animation_library(&"", _library)


func begin(move: FighterMoves.Move) -> void:
	_fighter = get_parent()
	var key: StringName = str(move)
	if not _library.has_animation(key):
		var clip: Animation = Animation.new()
		var track: int = clip.add_track(Animation.TYPE_METHOD)
		var contact: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		clip.length = MoveTimes.LENGTH_SECONDS_BY_MOVE[move]
		clip.track_set_path(track, ^".")
		if FighterMoves.SLASH_MOVES.has(move):
			_key(clip, contact - BladeTrail.LEAD_SECONDS, &"_arc", [true])
			_key(clip, contact + BladeTrail.TAIL_SECONDS, &"_arc", [false])
		_key(clip, contact - UnarmedFighter.SWING_LEAD_SECONDS, &"_swing")
		_key(clip, contact, &"_contact")
		_library.add_animation(key, clip)
	stop()
	play(key)


func _key(clip: Animation, seconds: float, method: StringName, args: Array = []) -> void:
	clip.track_insert_key(0, maxf(seconds, 0.0), {"method": method, "args": args})


func _arc(enabled: bool) -> void:
	_fighter.arc_changed.emit(enabled)


func _swing() -> void:
	_fighter.swing_started.emit(_fighter.current_attack())


func _contact() -> void:
	var move: FighterMoves.Move = _fighter.current_move()
	var advanced: float = _fighter.move_seconds()
	_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	_fighter._has_struck = true
	if _fighter.runner is PlayerController:
		var model: CharacterModel = (_fighter.runner as PlayerController)._model
		if model.current_animation() == _fighter.animation_of(move):
			model._animation_player.seek(MoveTimes.STRIKE_SECONDS_BY_MOVE[move], true)
	_fighter.strike_reached.emit(move)
	# Ao soltar a pose, a mistura para a guarda recua a lâmina em vez de cruzar o escudo.
	if _fighter.was_blocked and _fighter.runner is PlayerController:
		var player: AnimationPlayer = (_fighter.runner as PlayerController)._model._animation_player
		if player.current_animation == _fighter.animation_of(move):
			player.play(player.current_animation, 0.0, -_fighter.animation_speed_of(move))
	if not HitFreeze.is_held(_fighter.runner) and _fighter.current_move() == move:
		_fighter._move_seconds = advanced
