extends SpellStage

var _lens: Camera3D = Camera3D.new()
var _motion: EclipseMotion
var _spell: QuickSpell
var _ahead: Vector3


func _run() -> void:
	_build_floor()
	await _wait(0.7)
	_get_ready()
	_learn(20)
	_spell = QuickSpell.new()
	_spell.model = _player.get_node("CharacterModel")
	_spell.aim_from = _spell.model
	_spell.numbers = load("res://features/magic/eclipse.tres")
	_player.add_child(_spell)
	_motion = EclipseMotion.new()
	_spell.add_child(_motion)
	_motion.setup(_spell.model)
	_ahead = _spell.front()
	_far_point = _home + _ahead * 30
	add_child(_lens)
	_lens.current = true
	_lens.fov = 36
	_see(0.35, 3.8, 1.15)
	_motion.summon()
	await _wait(2.0)
	for kind in 4:
		await _take(kind)
	get_tree().quit()


func _see(angle: float, distance: float, height: float) -> void:
	_lens.global_position = (
		_player.global_position + _ahead.rotated(Vector3.UP, angle) * distance + Vector3.UP * height
	)
	_lens.look_at(_player.global_position + Vector3.UP * 1.04)


func _take(kind: BlackFireHit.Stroke) -> void:
	_send(Creature.Species.BANDIT, 3 if kind == 2 else 1, 2 if kind == 0 else 4, false)
	for mob in _creatures:
		mob.set_physics_process(false)
		mob.look_at(_player.global_position, Vector3.UP, true)
	_see(-2.15, 6.5, 2.25)
	_lens.look_at(_player.global_position + Vector3.UP * 1.15 + _ahead * 2)
	_spell.level = kind + 1
	_motion.coil(float(kind) / 3.0, 0)
	_motion.pose.stroke = kind
	for index in 28:
		_motion.pose.wind = smoothstep(0.0, 26.0, index)
		await get_tree().physics_frame
	await _wait(0.35)
	for index in 16:
		_motion.swing(kind, index / 16.0)
		await get_tree().physics_frame
	_motion.land(kind)
	BlackFireHit.launch(_spell, kind, _ahead)
	await _wait(1.3)
	await _clear()
