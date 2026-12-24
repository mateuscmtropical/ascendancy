class_name Duel
extends Node3D
## One lesson of the fight, filmed: the hero against one or more creatures on a flat ground, played
## through the same input events as the game and timed by what the creature does (never by frames
## counted by hand), so the same lesson films the same moment before and after a change. Prints one
## line DUEL per thing that happened, with the game time, to measure the film by.
## Arguments after --: --lesson=<name of LESSONS> [--creature=<name of CreatureFight>]
## [--count=N] [--view=side|front|game] [--early=<s>] (how long before the strike the hero answers)
## [--right=<item>] [--grip=2] (both hands on the hilt).
## Record with --fixed-fps 60 --write-movie; it closes by itself.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const SLASH: StringName = &"attack_punch"
const SHIELD: StringName = &"attack_kick"
const DODGE: StringName = &"dodge"
const GROUND_STRETCH: float = 4.0
const SETTLE_SECONDS: float = 1.0
const DRAW_SECONDS: float = 1.2
const TURN_SECONDS: float = 0.35
const END_SECONDS: float = 1.4
## Nothing waits for a creature longer than this.
const PATIENCE_SECONDS: float = 12.0
const PRESS_GAP: float = 0.24
const CUTS: int = 4
const HEAVY_HOLD: float = 0.4
const STRIKE_DISTANCE: float = 1.6
const WAIT_DISTANCE: float = 5.0
## Where the creature of the aside lesson stands, from the hero's front (degrees).
const ASIDE_DEGREES: float = 55.0
const SEED: int = 1100
const VIEW_OFFSETS: Dictionary[String, Vector3] = {
	"side": Vector3(4.6, 1.5, -0.7),
	"front": Vector3(2.6, 1.6, -3.6),
}
const VIEW_FIELD: float = 34.0
const LOOK_HEIGHT: float = 1.0

var _arguments: Dictionary[String, String] = {}
var _seconds: float = 0.0
var _creatures: Array[Creature] = []
var _view: Camera3D
var _lessons: Dictionary[String, Callable] = {
	"combo": _teach_combo,
	"heavy": _teach_heavy,
	"guard": _teach_guard,
	"dodge": _teach_dodge,
	"aside": _teach_aside,
	"stagger": _teach_stagger,
	"kill": _teach_kill,
}

@onready var _player: PlayerController = $Player
@onready var _fighter: UnarmedFighter = $Player/UnarmedFighter
@onready var _hands: WeaponHands = $Player/WeaponHands


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	($Ground as Node3D).scale = Vector3.ONE * GROUND_STRETCH

	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	_set_view(_arguments.get("--view", "side"))
	_listen()
	_play.call_deferred()


func _physics_process(delta: float) -> void:
	_seconds += delta

	if _view != null:
		_view.global_position = _player.global_position + VIEW_OFFSETS[_arguments["--view"]]
		_view.look_at(_player.global_position + Vector3(0.0, LOOK_HEIGHT, -0.7))


func _play() -> void:
	var lesson: String = _arguments.get("--lesson", "combo")

	await _wait(SETTLE_SECONDS)
	_take_weapon()
	_press(&"toggle_weapon", true)
	_press(&"toggle_weapon", false)
	await _wait(DRAW_SECONDS)
	await _face_front()

	if _arguments.get("--grip", "1") == "2":
		_hands.call(&"_set_grip", true, false)

	await _lessons[lesson].call()
	await _wait(END_SECONDS)
	get_tree().quit()


## The hero is born with his back to the lesson: a step forward turns him.
func _face_front() -> void:
	Input.action_press(&"move_forward")
	await _wait(TURN_SECONDS)
	Input.action_release(&"move_forward")
	await _wait(TURN_SECONDS)


## The whole combo on a creature that stands and takes it.
func _teach_combo() -> void:
	_spawn(Vector3.FORWARD * STRIKE_DISTANCE, false)
	await _wait(0.3)
	await _cut(CUTS)
	await _wait(1.6)


func _teach_heavy() -> void:
	_spawn(Vector3.FORWARD * STRIKE_DISTANCE, false)
	await _wait(0.3)
	_press(SLASH, true)
	await _wait(HEAVY_HOLD)
	_press(SLASH, false)
	await _wait(1.8)


## The shield goes up just before the blow lands, and the hero answers.
func _teach_guard() -> void:
	_spawn(Vector3.FORWARD * WAIT_DISTANCE, true)
	await _strike_is_near()
	_press(SHIELD, true)
	await _wait(0.4)
	_press(SHIELD, false)
	await _cut(2)
	await _wait(1.2)


## The roll leaves just before the blow lands, and the hero answers.
func _teach_dodge() -> void:
	_spawn(Vector3.FORWARD * WAIT_DISTANCE, true)
	await _strike_is_near()
	Input.action_press(&"move_left")
	Input.action_press(DODGE)
	await _wait(0.1)
	Input.action_release(DODGE)
	Input.action_release(&"move_left")
	await _wait(0.3)
	await _cut(2)
	await _wait(1.6)


## No lock: the creature stands to one side and the hero only presses the button.
func _teach_aside() -> void:
	var side: float = -deg_to_rad(ASIDE_DEGREES)

	_spawn((Vector3.FORWARD * STRIKE_DISTANCE).rotated(Vector3.UP, side), false)
	await _wait(0.3)
	await _cut(3)
	await _wait(1.2)


## The hero takes the blow and presses the cut in the middle of the stagger.
func _teach_stagger() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat") as PlayerCombat

	_spawn(Vector3.FORWARD * WAIT_DISTANCE, true)
	await combat.hurt
	await _wait(0.08)
	await _cut(1)
	await _wait(1.6)


## The last blow of a creature almost dead.
func _teach_kill() -> void:
	var creature: Creature = _spawn(Vector3.FORWARD * STRIKE_DISTANCE, false)

	creature.vitals.take_damage(creature.vitals.value(Vitals.Pool.HEALTH) - 40.0)
	await _wait(0.3)
	await _cut(2)
	await _wait(2.4)


func _cut(times: int) -> void:
	for _time in times:
		_press(SLASH, true)
		await _wait(0.05)
		_press(SLASH, false)
		await _wait(PRESS_GAP - 0.05)


## Until a creature is about to land its blow (--early seconds before, or 0.1 s).
func _strike_is_near() -> void:
	var early: float = float(_arguments.get("--early", "0.1"))
	var patience: float = _seconds + PATIENCE_SECONDS

	while _seconds < patience:
		var striker: Creature = _striker()

		if striker != null and striker._windup <= early:
			_say("answers %.3f s before the strike" % striker._windup)

			return

		await get_tree().physics_frame


func _striker() -> Creature:
	for creature in _creatures:
		if is_instance_valid(creature) and creature.is_winding_up():
			return creature

	return null


## is_awake false: a creature that only stands there and takes the blows.
func _spawn(spot: Vector3, is_awake: bool) -> Creature:
	var first: Creature
	var count: int = int(_arguments.get("--count", "1"))
	var pack: Array[Creature] = []

	for index in count:
		var creature: Creature = Creature.new()

		creature.species = CreatureFight.SPECIES_BY_NAME[_arguments.get("--creature", "goblin")]
		creature.position = spot.rotated(Vector3.UP, TAU * index / count) + _player.global_position
		creature.position.y = 0.0
		creature.prey = _player if is_awake else null
		creature.group = pack
		creature.seed_random(SEED + index)
		pack.append(creature)
		creature.died.connect(func(_dead: Creature) -> void: _say("creature died"))
		creature.vitals.changed.connect(_on_creature_changed.bind(creature))
		add_child(creature)
		creature.look_at(_player.global_position, Vector3.UP, true)
		_creatures.append(creature)

		if is_awake:
			creature.alert()

	first = pack[0]

	return first


func _on_creature_changed(creature: Creature) -> void:
	_say("creature at %.0f life" % creature.vitals.value(Vitals.Pool.HEALTH))


func _take_weapon() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var weapon: StringName = _arguments.get("--right", "")

	if weapon != &"":
		inventory.add_item(weapon, 1)
		inventory.equip(weapon, ItemCatalog.Slot.MAIN_HAND)


func _listen() -> void:
	var feel: BlowFeel = _player.get_node("BlowFeel") as BlowFeel
	var combat: PlayerCombat = _player.get_node("PlayerCombat") as PlayerCombat

	_fighter.move_started.connect(
		func(move: UnarmedFighter.Move) -> void:
			_say("move %s starts" % UnarmedFighter.Move.keys()[move])
	)
	_fighter.strike_reached.connect(func(_move: int) -> void: _say("strike"))
	feel.blow_felt.connect(
		func(stop: float, shake: float) -> void: _say("felt: stop %.3f shake %.2f" % [stop, shake])
	)
	combat.hurt.connect(
		func(damage: float, _from: Vector3) -> void: _say("hero hurt %.1f" % damage)
	)


func _set_view(view: String) -> void:
	_arguments["--view"] = view

	if not VIEW_OFFSETS.has(view):
		_player.make_camera_current()

		return

	_view = Camera3D.new()
	_view.fov = VIEW_FIELD
	add_child(_view)
	_view.make_current()


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)

	if is_pressed:
		_say("press %s" % action)


func _say(what: String) -> void:
	print("DUEL %.3f %s" % [_seconds, what])


## Game seconds: the hit stop holds the lesson with the world.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout
