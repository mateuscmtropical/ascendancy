extends "res://tests/shots/eclipse_reel.gd"
## The chain of taps of the sword of black fire on one enemy, as by a player who does not stop.
## --from=side, three, front or player says where it is seen from, --only=1 to 3 is a held blow and
## --empty leaves nobody there. --only=7 is him jumping.

const FROM: Dictionary[String, Array] = {
	"side": [-PI * 0.5, 7.0, 1.5, 2.95, 42.0, 0.98],
	"three": [-2.25, 5.2, 1.75, 1.35, 43.0, 0.95],
	"front": [-0.7, 5.6, 1.5, 1.2, 40.0, 1.0],
}

var _eye: String = "side"


func _run() -> void:
	_eye = _arguments.get("--from", "side")
	await super()


func _summon(_angle: float) -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	_caption.get_parent().hide()
	await _click_slice(wheel.spells.find(_sword))
	await _wait(2.6)
	_set_eye()
	await _wait(0.3)


func _part(level: int) -> void:
	if level == 7:
		await _jumps()

		return

	if not _arguments.has("--empty"):
		_rival()

	await _wait(0.5)
	print("combo starts at frame ", Engine.get_frames_drawn())

	if level > 0:
		await _hold_attack(level)
		await _wait(2.4)

		return

	await _chain()
	await _wait(2.4)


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
