extends "res://tests/shots/eclipse_reel.gd"
## Stills of who holds the sword of black fire, to judge the body and the fists: called with
## --close=folder. The calling step by step, standing from all round and from under, each hand from
## close by, then walking, running and sprinting.

## Of the calling: at which age of the pose (s).
const CALLING: Array[float] = [0.3, 0.7, 1.0, 1.25, 1.5, 1.72, 1.95]
## Angle round him, distance, height of the eye, what it looks at (m) and how wide it sees.
const ROUND: Dictionary[String, Array] = {
	"parado_frente": [0.0, 3.3, 1.05, 1.05, 40.0],
	"parado_baixo": [0.42, 2.7, 0.42, 1.12, 46.0],
	"parado_direita": [-1.35, 3.3, 1.2, 1.0, 40.0],
	"parado_tres_quartos": [-0.6, 3.2, 1.2, 1.05, 40.0],
	"parado_costas": [PI, 3.4, 1.4, 1.0, 40.0],
}
const HAND: Dictionary[String, Vector3] = {
	"punho_fora": Vector3(-1.45, 0.72, 0.12),
	"punho_frente": Vector3(-0.25, 0.72, 0.1),
	"punho_tres_quartos": Vector3(-0.8, 0.66, 0.24),
	"punho_costas": Vector3(-2.6, 0.75, 0.2),
}


func _summon(angle: float) -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	_caption.get_parent().hide()
	(_player.get_node("VitalsHud") as CanvasLayer).hide()
	_view(angle, 3.3, 1.35, 0.0, 34.0)
	await _click_slice(wheel.spells.find(_sword))

	for index in CALLING.size():
		while _sword._motion == null or _sword._motion.pose.age < CALLING[index]:
			await get_tree().process_frame

		_view(0.2, 3.1, 1.2, 0.0, 38.0, 1.1)
		await _still("ativacao_%d" % index)

		if index in [1, 2]:
			_near(_middle(), 0.35, 0.95, 0.3)
			await _still("maos_%d" % index)

		_view(angle, 3.3, 1.35, 0.0, 34.0)

	await _wait(1.6)


func _from_close_by() -> void:
	for called: String in ROUND:
		var at: Array = ROUND[called]

		_view(at[0], at[1], at[2], 0.0, at[4], at[3])
		await _still(called)

	_see_as_player()
	await _still("parado_jogador")

	for called: String in HAND:
		_near(_hand(WeaponHands.MAIN_BONE), HAND[called].x, HAND[called].y, HAND[called].z)
		await _still(called)

	_near(_hand(WeaponHands.OFF_BONE), 1.2, 0.72, 0.1)
	await _still("esquerda_fora")
	_near(_hand(WeaponHands.OFF_BONE), 0.2, 0.72, 0.1)
	await _still("esquerda_frente")
	_player.global_position -= _ahead * 7.0
	_send_action(&"walk", true)
	_send_action(&"move_forward", true)
	await _on_the_move("andando", 50)
	_player.global_position -= _ahead * 3.0
	_send_action(&"walk", false)
	await _on_the_move("correndo", 40)
	_player.global_position -= _ahead * 9.0
	_send_action(&"sprint", true)
	await _on_the_move("disparado", 40)


## From ahead, from the side and from behind, half a stride between them.
func _on_the_move(called: String, first: int) -> void:
	for index in 4:
		for frame in first if index == 0 else 13:
			await get_tree().physics_frame

		_view([0.4, -1.4, PI - 0.4, 0.15][index], 3.6, 1.25, 0.0, 42.0, 0.98)
		await _still("%s_%d" % [called, index])


func _hand(bone: StringName) -> Vector3:
	return (_player.get_node("CharacterModel") as CharacterModel).hand_point(bone)


func _middle() -> Vector3:
	return (_hand(WeaponHands.MAIN_BONE) + _hand(WeaponHands.OFF_BONE)) * 0.5


func _near(aim: Vector3, angle: float, distance: float, over: float) -> void:
	_view(angle, distance, 1.0, 0.0, 40.0)
	_lens.global_position = (aim + _ahead.rotated(Vector3.UP, angle) * distance + Vector3.UP * over)
	_lens.look_at(aim)


## Two frames, for the sheets of fire to be laid for the new eye.
func _still(called: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_arguments["--close"], called])
