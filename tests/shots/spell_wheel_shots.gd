extends SpellStage
## The wheel of spells in the game, opened by the key and pointed with the mouse, one still for each
## state: ready, without mana, locked, legendary and nothing pointed at. -- --out=DIR [--world]

## Name of the still, Intelligence he has, share of his mana and which one he points at (-1: none).
const STATES: Array[Array] = [
	["1_aberta", 17, 0.62, -1],
	["2_bola_de_fogo", 17, 0.62, 2],
	["3_eclipse", 17, 0.62, 9],
	["4_sem_mana", 17, 0.62, 3],
	["5_bloqueada", 11, 0.62, 0],
	["6_quase_sem_mana", 21, 0.1, 6],
]


func _run() -> void:
	var out: String = _arguments["--out"]

	if _arguments.has("--world"):
		await _open_world()
	else:
		_build_floor()
		await _wait(0.4)

	_get_ready()

	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var vitals: Vitals = _player.get_node("Vitals")

	_far_point = _player.global_position - _player.global_basis.z * 30.0
	_caption.get_parent().hide()
	_send(Creature.Species.BANDIT, 3, 5.5, false)

	for creature in _creatures:
		creature.set_physics_process(false)

	_player.make_camera_current()
	await _wait(1.0)

	for state in STATES:
		_learn(state[1])
		vitals.refill()
		vitals.recall(Vitals.Pool.MANA, vitals.maximum(Vitals.Pool.MANA) * state[2])
		_send_action(SpellWheel.WHEEL_ACTION, true)
		await _wait(SpellWheel.OPEN_HOLD_SECONDS + 0.1)

		if state[3] >= 0:
			_point_at(state[3])

		await _wait(0.35)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, state[0]])
		print("SNAP ", state[0], " open ", wheel.is_open, " lit ", wheel.selected_index)
		_send_action(SpellWheel.WHEEL_ACTION, false)
		await _wait(0.2)

	get_tree().quit()
