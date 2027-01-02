extends GutTest
## Clicking fast is not holding the button: with either one, at any pace and on a computer that
## chokes, a row of clicks gives the light blows of the combo and never the charged one, which
## belongs to a button held. Every frame is given by hand, as the engine gives it: what happened
## during a frame arrives at the start of the next, then the ticks it owes, then _process.

# gdlint: disable=constant-name
const Move = UnarmedFighter.Move
# gdlint: enable=constant-name
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOTH: StringName = WeaponHands.BLOCK_ACTION
const RIGHT: StringName = &"attack_punch"
const TICK: float = 1.0 / 60.0
## The engine gives no more ticks than these in one frame.
const MOST_TICKS: int = 8
## How long (s) each frame lasts, over and over.
const FRAMES: Dictionary[String, Array] = {
	"60 a second": [1.0 / 60.0],
	"30 a second": [1.0 / 30.0],
	"20 a second": [0.05],
	"10 a second": [0.1],
	"a hitch now and then": [0.017, 0.017, 0.2, 0.05, 0.017],
	"one hitch after the other": [0.017, 0.15, 0.05, 0.3, 0.033],
}
const CLICKS_A_SECOND: Array[float] = [2.5, 3.0, 4.0, 5.0, 7.0, 10.0]
## A finger that clicks rests on the button for half of the time, but no longer than this (s).
const LONGEST_CLICK: float = 0.16
const SECONDS: float = 1.8

var _player: PlayerController
var _hands: WeaponHands
var _fighter: UnarmedFighter
var _started: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_hands = _player.get_node("WeaponHands")
	_fighter = _player.get_node("UnarmedFighter")
	_fighter.move_started.connect(func(move: UnarmedFighter.Move) -> void: _started.append(move))
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(BOTH)
	Input.action_release(RIGHT)


func test_clicking_fast_with_two_swords_never_charges_the_blow() -> void:
	await _hold(&"espada_curta", &"espada_curta")
	_assert_clicks_stay_light(BOTH)


func test_clicking_fast_with_two_daggers_never_charges_the_blow() -> void:
	await _hold(&"adaga", &"adaga")
	_assert_clicks_stay_light(BOTH)


func test_clicking_fast_with_two_maces_never_charges_the_blow() -> void:
	await _hold(&"maca", &"maca")
	_assert_clicks_stay_light(BOTH)


func test_clicking_fast_with_one_sword_never_charges_the_cut() -> void:
	await _hold(&"espada_curta", &"")
	_assert_clicks_stay_light(RIGHT)


## At the pace of the blows a finger rests on the button for almost as long as a hold.
func test_slow_clicks_in_a_row_stay_light() -> void:
	await _hold(&"espada_curta", &"espada_curta")

	for frames: String in FRAMES:
		_play(BOTH, [0.05, 0.15, 0.45, 0.67, 0.85, 1.07, 1.25, 1.47], frames)

		assert_eq(_charged(), 0, "%s: %s" % [frames, _names()])


func test_the_button_held_still_charges_the_blow() -> void:
	await _hold(&"espada_curta", &"espada_curta")

	for frames: String in FRAMES:
		_play(BOTH, [0.05, 1.5], frames)

		assert_eq(_started, [Move.TWIN_CROSS, Move.TWIN_HEAVY_CUT], frames)


func test_a_click_and_then_the_button_held_charges_the_second_blow() -> void:
	await _hold(&"espada_curta", &"espada_curta")

	for frames: String in ["60 a second", "30 a second", "20 a second"]:
		_play(BOTH, [0.05, 0.13, 0.4, 1.5], frames)

		assert_eq(_started, [Move.TWIN_CROSS, Move.TWIN_RETURN, Move.TWIN_HEAVY_CUT], frames)


## The daggers strike so soon that a hold has little time to show.
func test_two_daggers_still_charge_in_a_combo() -> void:
	await _hold(&"adaga", &"adaga")

	for frames: String in ["60 a second", "30 a second"]:
		_play(BOTH, [0.05, 0.13, 0.4, 1.5], frames)

		assert_eq(_started, [Move.TWIN_SCISSOR, Move.TWIN_OPEN, Move.TWIN_HEAVY_THRUST], frames)


## The window or another screen may eat the release: only the state of the button tells it is up.
func test_a_click_whose_release_was_lost_stays_light() -> void:
	await _hold(&"espada_curta", &"espada_curta")

	for frames: String in FRAMES:
		for late: float in [0.0, 0.03, 0.06, 0.09]:
			_play(BOTH, [0.05 + late, 0.15 + late], frames, false)

			assert_eq(_started, [Move.TWIN_CROSS], "%s, %.2f s later" % [frames, late])


func _assert_clicks_stay_light(action: StringName) -> void:
	for frames: String in FRAMES:
		for clicks: float in CLICKS_A_SECOND:
			for late: float in [0.0, 0.03, 0.06, 0.09]:
				var times: Array[float] = []

				for click in floori((SECONDS - 0.3) * clicks):
					times.append(0.02 + late + click / clicks)
					times.append(times[-1] + minf(0.5 / clicks, LONGEST_CLICK))

				_play(action, times, frames)

				assert_eq(
					_charged(), 0, "%s, %.1f clicks a second: %s" % [frames, clicks, _names()]
				)


## The button goes down and up at times (s), in frames of FRAMES; a release not is_heard leaves
## only the state of the button.
func _play(action: StringName, times: Array[float], frames: String, is_heard: bool = true) -> void:
	var now: float = 0.0
	var owed: float = 0.0
	var next: int = 0
	var frame: int = 0

	_rest()

	while now < SECONDS:
		var length: float = FRAMES[frames][frame % FRAMES[frames].size()]

		frame += 1
		now += length
		owed += length

		while next < times.size() and times[next] <= now:
			_send(action, next % 2 == 0, is_heard)
			next += 1

		for tick in mini(floori(owed / TICK + 0.001), MOST_TICKS):
			_player._physics_process(TICK)

		owed = fmod(owed + 0.001 * TICK, TICK)
		_hands._process(length)


## Back to the first blow of the combo, with the button up for a good while.
func _rest() -> void:
	_send(BOTH, false)
	_send(RIGHT, false)
	_fighter.cancel()

	for tick in 180:
		_player._physics_process(TICK)

	_hands._process(TICK)
	_started.clear()


func _send(action: StringName, is_down: bool, is_heard: bool = true) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_down

	if is_down:
		Input.action_press(action)
	else:
		Input.action_release(action)

	if is_down or is_heard:
		_hands.take_input(event, true)


func _charged() -> int:
	return (
		_started.filter(func(move: Move) -> bool: return FighterMoves.HEAVY_MOVES.has(move)).size()
	)


func _names() -> String:
	return ", ".join(_started.map(func(move: int) -> String: return Move.keys()[move]))


## The weapons in his hands; from here on every frame is given by hand.
func _hold(main: StringName, off: StringName) -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	inventory.unequip(&"broquel")
	inventory.unequip(&"espada_curta")
	inventory.add_item(main, 1)
	inventory.equip(main)

	if off != &"":
		inventory.add_item(off, 1)
		inventory.equip(off, ItemCatalog.Slot.OFF_HAND)

	_hands.set_armed(true)
	await wait_physics_frames(3)
	_player.set_physics_process(false)
	_hands.set_process(false)
	_fighter.vitals = null
