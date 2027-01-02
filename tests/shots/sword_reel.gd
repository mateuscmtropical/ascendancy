extends Node3D
## The three combos of the one-handed sword, the one with both hands on the hilt, and the cuts of
## both on the run, out of a dodge and held, filmed by the keys the player has, on the bare clearing
## of the creatures' fights, to be seen side by side with another version of the game: every take
## starts from the same spot with the same presses. Record with --write-movie and --fixed-fps 60;
## prints "CUES take first_frame last_frame", of each blow "MOVE name frame" and "HIT name frame",
## and "STRIDE clip frame" when the clip of a step starts over.
## Argument: --takes=<name,name>. Two weapons (`PAIRS`) have takes of their own (`PAIR_TAKES`),
## asked as `swords_combo`, or `swords_combo_back` for another view (`VIEWS`).

const GROVE_GROUND: Color = Color(0.3, 0.4, 0.2)
const SWORD: StringName = &"espada_curta"
const BUCKLER: StringName = &"broquel"
const LONG_SWORD: StringName = &"oathbreaker"
## One press each so many seconds asks for the twelve cuts of the three combos.
const PRESS_SECONDS: float = 0.2
## The same with two weapons, until all the blows of their chain are given.
const PAIR_PRESS_SECONDS: float = 0.1
const TAP_SECONDS: float = 0.05
const FIRST_PRESS: float = 0.3
const DRAW_SECONDS: float = 1.6
const REST_SECONDS: float = 1.0
const CAMERA_FOLLOW: float = 6.0
const LOOK_HEIGHT: float = 0.95
const VIEW: float = 32.0
## Of each take: seconds, last press of the combo (none, no combo), where the camera stands from him
## (to his left, up, ahead; none, the camera of the game), metres to a target that never strikes, a
## key held, his two hands (or both on one hilt), and the other keys: when, which, and whether it
## goes down or up (a tap when it does not say).
const TAKES: Dictionary[String, Dictionary] = {
	"side": {"seconds": 7.6, "until": 6.4, "camera": Vector3(-4.3, 1.15, 0.5)},
	"front": {"seconds": 7.6, "until": 6.4, "camera": Vector3(1.7, 1.2, 4.1)},
	"target": {"seconds": 7.6, "until": 6.4, "camera": Vector3(-4.5, 1.2, 0.8), "away": 1.5},
	"run":
	{"seconds": 6.4, "until": 4.6, "camera": Vector3(-4.8, 1.2, 0.6), "held": &"move_forward"},
	"run_front":
	{"seconds": 4.4, "until": 2.8, "camera": Vector3(-2.2, 1.2, 4.2), "held": &"move_forward"},
	"game": {"seconds": 7.6, "until": 6.4, "away": 1.6},
	"free": {"seconds": 7.6, "until": 6.4, "camera": Vector3(-4.3, 1.15, 0.5), "left": &""},
	"dual": {"seconds": 7.6, "until": 6.4, "camera": Vector3(-4.3, 1.15, 0.5), "left": SWORD},
	"long": {"seconds": 7.6, "until": 6.4, "camera": Vector3(-4.8, 1.3, 0.6), "right": LONG_SWORD},
	"taps":
	{
		"seconds": 6.4,
		"camera": Vector3(-4.3, 1.15, 0.5),
		"keys": [[0.3, &"attack_punch"], [2.4, &"attack_punch"], [4.5, &"attack_punch"]],
	},
	"both": {"seconds": 5.4, "until": 3.4, "camera": Vector3(-4.3, 1.15, 0.5), "both": true},
	"both_front": {"seconds": 5.4, "until": 3.4, "camera": Vector3(1.7, 1.2, 4.1), "both": true},
	"both_target":
	{"seconds": 5.4, "until": 3.4, "camera": Vector3(-4.5, 1.2, 0.8), "away": 1.5, "both": true},
	"both_long":
	{
		"seconds": 5.4,
		"until": 3.4,
		"camera": Vector3(-4.8, 1.3, 0.6),
		"right": LONG_SWORD,
		"both": true
	},
	"both_sprint":
	{
		"seconds": 3.6,
		"camera": Vector3(-4.8, 1.2, 0.6),
		"both": true,
		"keys":
		[
			[0.2, &"sprint", true],
			[0.2, &"move_forward", true],
			[1.4, &"attack_punch"],
			[1.7, &"move_forward", false],
			[1.7, &"sprint", false],
			[2.0, &"attack_punch"],
		],
	},
	"both_dodge":
	{
		"seconds": 3.6,
		"camera": Vector3(-4.8, 1.2, 0.6),
		"both": true,
		"keys":
		[
			[0.2, &"move_forward", true],
			[0.8, &"dodge"],
			[1.2, &"attack_punch"],
			[1.5, &"move_forward", false],
			[1.7, &"attack_punch"],
		],
	},
	"both_held":
	{
		"seconds": 3.6,
		"camera": Vector3(-4.5, 1.2, 0.6),
		"both": true,
		"keys": [[0.3, &"attack_punch", true], [1.8, &"attack_punch", false]],
	},
	"sprint":
	{
		"seconds": 7.0,
		"camera": Vector3(-4.8, 1.2, 0.6),
		"keys":
		[
			[0.2, &"sprint", true],
			[0.2, &"move_forward", true],
			[1.4, &"attack_punch"],
			[1.7, &"move_forward", false],
			[3.4, &"move_forward", true],
			[4.6, &"attack_punch"],
			[4.9, &"move_forward", false],
			[5.0, &"attack_punch"],
			[5.3, &"attack_punch"],
			[5.6, &"attack_punch"],
			[6.0, &"sprint", false],
		],
	},
	"dodge":
	{
		"seconds": 5.6,
		"camera": Vector3(-4.8, 1.2, 0.6),
		"keys":
		[
			[0.2, &"move_forward", true],
			[0.8, &"dodge"],
			[1.2, &"attack_punch"],
			[1.5, &"move_forward", false],
			[3.0, &"move_forward", true],
			[3.6, &"dodge"],
			[4.0, &"attack_punch"],
			[4.2, &"move_forward", false],
			[4.4, &"attack_punch"],
			[4.7, &"attack_punch"],
		],
	},
	"held":
	{
		"seconds": 6.4,
		"camera": Vector3(-4.5, 1.2, 0.6),
		"keys":
		[
			[0.3, &"attack_punch", true],
			[1.8, &"attack_punch", false],
			[3.4, &"move_forward", true],
			[3.8, &"attack_punch", true],
			[4.4, &"move_forward", false],
			[5.2, &"attack_punch", false],
		],
	},
}

## The weapon of the right hand and that of the left one; none, both hands are on the first one.
const PAIRS: Dictionary[String, Array] = {
	"swords": [&"espada_curta", &"espada_curta"],
	"daggers": [&"adaga", &"adaga"],
	"spears": [&"lanca", &"lanca"],
	"axes": [&"machado", &"machado"],
	"maces": [&"maca", &"maca"],
	"clubs": [&"clava", &"clava"],
	"greats": [&"oathbreaker", &"oathbreaker"],
	"mixed": [&"machado", &"adaga"],
	"great": [&"oathbreaker", &""],
}
## Where the camera stands from him, by the last word of a take of two weapons, how far ahead of him
## it looks and how closely it follows: the last three, right before him, beside him and behind him,
## as if tied to him, to be seen beside a film of a man taken from there.
const VIEWS: Dictionary[String, Array] = {
	"front": [Vector3(-2.2, 1.4, 4.7), 0.35, CAMERA_FOLLOW],
	"back": [Vector3(-1.9, 1.9, -4.8), 0.5, CAMERA_FOLLOW],
	"face": [Vector3(0.0, 1.35, 4.4), 0.0, INF],
	"side": [Vector3(-4.4, 1.2, 0.15), 0.15, INF],
	"behind": [Vector3(0.0, 1.6, -4.4), 0.0, INF],
}
## As in `TAKES`, with the button that strikes with both (with the left one, if they are of two
## kinds) or `button`; `rounds`, the combo so many times over; `behind`, he starts so many metres
## back: the clearing ends 12 m ahead of him.
const PAIR_TAKES: Dictionary[String, Dictionary] = {
	"stand": {"seconds": 4.0},
	"locked": {"seconds": 4.0, "away": 4.0},
	"combo": {"seconds": 4.2, "rounds": 1},
	"right": {"seconds": 5.4, "rounds": 1, "button": &"attack_punch"},
	"loop": {"seconds": 6.6, "rounds": 2},
	"held":
	{
		"seconds": 3.4,
		"keys": [[0.3, WeaponHands.BLOCK_ACTION, true], [1.6, WeaponHands.BLOCK_ACTION, false]]
	},
	"sprint":
	{
		"seconds": 3.2,
		"keys":
		[
			[0.2, &"sprint", true],
			[0.2, &"move_forward", true],
			[1.4, WeaponHands.BLOCK_ACTION],
			[1.7, &"move_forward", false],
			[1.7, &"sprint", false],
		],
	},
	"dodge":
	{
		"seconds": 3.2,
		"keys":
		[
			[0.2, &"move_forward", true],
			[0.8, &"dodge"],
			[1.2, WeaponHands.BLOCK_ACTION],
			[1.5, &"move_forward", false],
		],
	},
	"pace":
	{
		"seconds": 9.4,
		"behind": 10.0,
		"keys":
		[
			[1.4, &"walk", true],
			[1.4, &"move_forward", true],
			[3.8, &"walk", false],
			[6.0, &"sprint", true],
			[7.8, &"sprint", false],
			[7.8, &"move_forward", false],
		],
	},
	"round":
	{
		"seconds": 10.2,
		"away": 7.5,
		"keys":
		[
			[1.4, &"walk", true],
			[1.4, &"move_left", true],
			[3.2, &"move_left", false],
			[3.2, &"move_right", true],
			[5.0, &"walk", false],
			[6.2, &"move_right", false],
			[6.2, &"move_left", true],
			[7.4, &"move_left", false],
			[7.4, &"walk", true],
			[7.4, &"move_back", true],
			[8.8, &"move_back", false],
			[8.8, &"walk", false],
		],
	},
}

var _take: Dictionary = {}
var _focus: Vector3
var _seconds: float = 0.0
var _next_press: float = 0.0
## Blows still to ask for, in the takes of a combo of two weapons.
var _blows_left: int = 0
var _target: Creature
var _lens: Camera3D = Camera3D.new()
var _home: Vector3
var _player: PlayerController
var _model: CharacterModel
## How far the clip of his was at the last frame.
var _phase: float = 0.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage: Node3D = preload("res://tests/shots/creature_fight.tscn").instantiate()
	var ground: StandardMaterial3D = StandardMaterial3D.new()
	var asked: PackedStringArray = []

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--takes="):
			asked = argument.trim_prefix("--takes=").split(",")

	stage.set_script(null)
	ground.albedo_color = GROVE_GROUND
	(stage.get_node(^"Ground") as MeshInstance3D).material_override = ground
	DuskGrove.plant(stage, true)
	add_child(stage)
	add_child(_lens)
	_lens.fov = VIEW
	_player = stage.get_node(^"Player")
	_model = _player.get_node(^"CharacterModel")
	_home = _player.global_position
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	_listen_to(_player.find_children("*", "UnarmedFighter", true, false)[0] as UnarmedFighter)

	for take in TAKES if asked.is_empty() else asked:
		await _film(take)

	get_tree().quit()


func _listen_to(fighter: UnarmedFighter) -> void:
	fighter.move_started.connect(
		func(move: FighterMoves.Move) -> void:
			_blows_left -= 1
			_print_blow(move, "MOVE")
	)
	fighter.strike_reached.connect(_print_blow.bind("HIT"))


func _print_blow(move: FighterMoves.Move, what: String) -> void:
	print("%s %s %d" % [what, FighterMoves.Move.keys()[move], Engine.get_process_frames()])


## What is filmed by that name, one weapon's or two's.
func _asked(take: String) -> Dictionary:
	var words: PackedStringArray = take.split("_")

	if take in TAKES or words[0] not in PAIRS:
		return TAKES[take]

	var asked: Dictionary = PAIR_TAKES[words[1]].duplicate()
	var view: String = words[2] if words.size() > 2 else "front"

	asked["right"] = PAIRS[words[0]][0]
	asked["left"] = PAIRS[words[0]][1]

	if asked["left"] == &"":
		asked["button"] = &"attack_punch"

	asked["blows"] = asked.get("rounds", 0) * _blows_of(asked)

	if view != "game":
		asked["camera"] = VIEWS[view][0]
		asked["ahead"] = VIEWS[view][1]
		asked["follow"] = VIEWS[view][2]

	return asked


## How many blows the combo of its button has: of both weapons, or of the one it strikes with.
func _blows_of(take: Dictionary) -> int:
	var right: FighterMoves.Moveset = ItemCatalog.moveset_of(take["right"])
	var left: FighterMoves.Moveset = ItemCatalog.moveset_of(take["left"])

	if take["left"] == &"":
		return FighterMoves.GREAT_CHAIN_BY_MOVESET[right].size()

	if take.has("button"):
		return FighterMoves.CHAIN_BY_MOVESET[right].size()

	if right == left:
		return FighterMoves.TWIN_CHAIN_BY_MOVESET[right].size()

	return FighterMoves.CHAIN_BY_MOVESET[left].size()


func _film(take: String) -> void:
	var asked: Dictionary = _asked(take)
	var first: int

	await _stand_ready(asked)
	first = Engine.get_process_frames()
	_seconds = 0.0
	_next_press = FIRST_PRESS if asked.has("until") or asked.get("blows", 0) > 0 else INF
	_blows_left = asked.get("blows", 0)
	_take = asked

	if asked.has("held"):
		_press(asked["held"], true)

	await get_tree().create_timer(asked["seconds"]).timeout
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
	_take = {}

	if _target != null:
		(_player.get_node(^"TargetLock") as TargetLock).release()
		_target.queue_free()
		_target = null


## On his spot, facing the same way, with those hands, the guard up and the camera in its place.
func _stand_ready(take: Dictionary) -> void:
	var hands: WeaponHands = _player.get_node(^"WeaponHands")
	var inventory: Inventory = _player.get_node(^"Inventory")
	var is_both: bool = take.get("both", false)
	var right: StringName = take.get("right", SWORD)
	var left: StringName = &"" if is_both else take.get("left", BUCKLER)

	_player.velocity = Vector3.ZERO
	_player.global_position = _home + Vector3.FORWARD * take.get("behind", 0.0)
	_model.rotation.y = 0.0
	(_player.get_node(^"CameraYaw") as Node3D).rotation.y = PI
	hands.set_armed(false)

	for slot: ItemCatalog.Slot in [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND]:
		inventory.unequip(inventory.equipped_in(slot))

	for hand: Array in [[right, ItemCatalog.Slot.MAIN_HAND], [left, ItemCatalog.Slot.OFF_HAND]]:
		if hand[0] != &"":
			inventory.add_item(hand[0], 1)
			inventory.equip(hand[0], hand[1])

	hands.set_armed(true)
	await get_tree().create_timer(DRAW_SECONDS).timeout

	if is_both:
		_tap(WeaponHands.BLOCK_ACTION)

	if take.has("away"):
		_stand_a_target(take["away"])

	if take.has("camera"):
		_place_camera(take, 1.0)
		_lens.make_current()
	else:
		_player.make_camera_current()

	await get_tree().create_timer(REST_SECONDS).timeout


func _stand_a_target(away: float) -> void:
	_target = Creature.new()
	_target.species = Creature.Species.BANDIT_CHIEF
	_target.position = _home + Vector3.BACK * away
	_target.group = [_target]
	_target.ground = func(_x: float, _z: float) -> float: return 0.0
	_target.seed_random(5)
	add_child(_target)
	_target.look_at(_home, Vector3.UP, true)
	_target._cooldown = 99.0
	_player.get_node(^"TargetLock").call(
		&"_lock_on", _target.find_children("*", "CreatureBody", true, false)[0]
	)


func _process(delta: float) -> void:
	if _take.is_empty():
		return

	if _take.has("camera"):
		_place_camera(_take, 1.0 - exp(-_take.get("follow", CAMERA_FOLLOW) * delta))

	if _model.animation_phase() < _phase - 0.5:
		print("STRIDE %s %d" % [_model.current_animation(), Engine.get_process_frames()])

	_phase = _model.animation_phase()


func _physics_process(delta: float) -> void:
	if _take.is_empty():
		return

	_seconds += delta

	if _target != null:
		_target.vitals.refill()

	for key: Array in _take.get("keys", []):
		if key[0] <= _seconds and key[0] > _seconds - delta:
			var button: StringName = key[1]

			if button == WeaponHands.BLOCK_ACTION:
				button = _take.get("button", button)

			if key.size() > 2:
				_press(button, key[2])
			else:
				_tap(button)

	if _seconds >= _next_press:
		_mash()


## The next press of the combo, or the key held let go when it is over.
func _mash() -> void:
	var is_a_pair: bool = _take.get("blows", 0) > 0
	var is_over: bool = _blows_left <= 0 if is_a_pair else _next_press > float(_take["until"])

	_next_press += PAIR_PRESS_SECONDS if is_a_pair else PRESS_SECONDS

	if not is_over:
		_tap(_take.get("button", WeaponHands.BLOCK_ACTION if is_a_pair else &"attack_punch"))
		return

	_next_press = INF

	if _take.has("held"):
		_press(_take["held"], false)


func _place_camera(take: Dictionary, share: float) -> void:
	var offset: Vector3 = take["camera"]
	var ahead: float = take.get("ahead", offset.z if offset.z < 1.0 else 0.3)

	_focus = _focus.lerp(_player.global_position, share)
	_lens.global_position = _focus + offset
	_lens.look_at(_focus + Vector3(0.0, LOOK_HEIGHT, ahead))


func _tap(action: StringName) -> void:
	_press(action, true)
	get_tree().create_timer(TAP_SECONDS).timeout.connect(_press.bind(action, false))


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
