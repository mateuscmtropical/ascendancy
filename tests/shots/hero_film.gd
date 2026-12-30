class_name HeroFilm
extends Node3D
## The hero filmed frame by frame on one sheet, to judge the movement and not a pose: a script of
## keys goes through the same input events as the game, the clock is fixed, and every --step seconds
## one picture enters the sheet with its time. Prints one line FILM per blow, strike and picture
## (speed, stance, blow), so a jump or a sliding foot has a number.
## Arguments after --: --out=<sheet.png> --keys="0.5:+move_forward 1.2:+attack_punch ..." (+ holds,
## - lets go, * taps) --from=<s> --until=<s> [--step=0.05] [--columns=8] [--view=side|three|back|
## front] [--right=<item>] [--off=<item>] [--without=<item>] [--unarmed]
## [--grip=2] [--foe=<m>] (a creature that only
## stands there, that far ahead) [--lock] (on that creature)
## [--foe-kind=<name of Creature.Species>] [--boss=<id>] [--far=<times the view>]
## [--hits="1.0:0:20 ..."] (a blow taken: when, from how many degrees to his left, damage)
## [--fight] [--seed=<n>] (it fights him and is the one
## filmed; it never kills him) [--phase=<n>] (a boss that has already come that far)
## [--wear=<item,item>] (apparel for an unarmed combo, e.g. gauntlets and boots).
## Run with --fixed-fps 60 --resolution 420x420.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const LEAD_IN_SECONDS: float = 1.0
const DRAW_SECONDS: float = 1.3
const TAP_SECONDS: float = 0.05
const VIEW_FIELD: float = 34.0
const LOOK_HEIGHT: float = 1.0
const VIEW_OFFSETS: Dictionary[String, Vector3] = {
	"side": Vector3(4.8, 1.3, 0.0),
	"three": Vector3(3.4, 1.7, -3.4),
	"back": Vector3(0.8, 2.2, 4.6),
	"front": Vector3(-0.6, 1.5, -4.8),
}
const GROUND_STRETCH: float = 8.0
const STRIPE_COUNT: int = 160
const STRIPE_SIZE: Vector3 = Vector3(40.0, 0.004, 0.05)
const STRIPE_COLOR: Color = Color(0.486, 0.494, 0.596)
const HERO_HEALTH: float = 100000.0
const FEET: Array[StringName] = [&"foot_l", &"foot_r"]

var _arguments: Dictionary[String, String] = {}
var _keys: Array[Array] = []
var _hits: Array[Vector3] = []
var _pictures: Array[Image] = []
var _seconds: float = -INF
## Who the camera follows: the hero, or the foe that fights him (--fight).
var _watched: Node3D
var _view: Camera3D = Camera3D.new()
var _stamp: Label = Label.new()

@onready var _player: PlayerController = $Player
@onready var _fighter: UnarmedFighter = $Player/UnarmedFighter
@onready var _model: CharacterModel = $Player/CharacterModel


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	($Ground as Node3D).scale = Vector3.ONE * GROUND_STRETCH
	_stripe_ground()

	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	for key in _arguments.get("--keys", "").split(" ", false):
		_read_key(key)

	for hit in _arguments.get("--hits", "").split(" ", false):
		var parts: PackedFloat64Array = hit.split_floats(":")

		_hits.append(Vector3(parts[0], parts[1], parts[2]))

	_keys.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])
	_view.fov = VIEW_FIELD
	add_child(_view)
	_view.make_current()
	_stamp.add_theme_font_size_override(&"font_size", 22)
	_stamp.add_theme_color_override(&"font_color", Color.BLACK)
	_stamp.position = Vector2(6.0, 330.0)
	add_child(_stamp)
	_fighter.move_started.connect(
		func(move: UnarmedFighter.Move) -> void: _say("blow " + UnarmedFighter.Move.keys()[move])
	)
	_fighter.strike_reached.connect(func(_move: int) -> void: _say("strike"))
	_watched = _player
	_get_ready.call_deferred()


func _process(delta: float) -> void:
	_view.global_position = (
		_watched.global_position
		+ VIEW_OFFSETS[_arguments.get("--view", "side")] * _arguments.get("--far", "1").to_float()
	)
	_view.look_at(_watched.global_position + Vector3.UP * LOOK_HEIGHT)
	_seconds += delta

	while not _keys.is_empty() and _seconds >= _keys[0][0]:
		var key: Array = _keys.pop_front()

		_press(key[1], key[2])

	while not _hits.is_empty() and _seconds >= _hits[0].x:
		var way: Vector3 = _model.global_basis.z.rotated(Vector3.UP, deg_to_rad(_hits[0].y))

		(_player.get_node(^"PlayerStagger") as PlayerStagger).start(_hits[0].z, -way)
		_hits.remove_at(0)

	_stamp.text = "%.2f %s" % [maxf(_seconds, 0.0), _blow_name()]


## A key written "0.5:+move_forward"; a tap is a press and a release.
func _read_key(key: String) -> void:
	var at: float = key.get_slice(":", 0).to_float()
	var action: String = key.get_slice(":", 1)
	var how: String = action.left(1)

	_keys.append([at, StringName(action.substr(1)), how != "-"])

	if how == "*":
		_keys.append([at + TAP_SECONDS, StringName(action.substr(1)), false])


func _get_ready() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	await _wait(LEAD_IN_SECONDS)

	if _arguments.has("--without"):
		inventory.unequip(StringName(_arguments["--without"]))

	for item_name: String in _arguments.get("--wear", "").split(",", false):
		var item: StringName = StringName(item_name)

		inventory.add_item(item, 1)
		inventory.equip(item)

	for hand: Array in [
		["--right", ItemCatalog.Slot.MAIN_HAND], ["--off", ItemCatalog.Slot.OFF_HAND]
	]:
		if _arguments.has(hand[0]):
			inventory.add_item(StringName(_arguments[hand[0]]), 1)
			inventory.equip(StringName(_arguments[hand[0]]), hand[1])

	_model.global_basis = Basis.IDENTITY.rotated(Vector3.UP, PI)

	if not _arguments.has("--unarmed"):
		_press(&"toggle_weapon", true)
		_press(&"toggle_weapon", false)
		await _wait(DRAW_SECONDS)

	if _arguments.get("--grip", "1") == "2":
		_player.get_node(^"WeaponHands").call(&"_set_grip", true, false)
		await _wait(DRAW_SECONDS)

	if _arguments.has("--foe"):
		_stand_a_foe(_arguments["--foe"].to_float())

	_seconds = 0.0
	_film()


func _film() -> void:
	var step: float = _arguments.get("--step", "0.05").to_float()
	var next: float = _arguments.get("--from", "0").to_float()
	var until: float = _arguments.get("--until", "2").to_float()

	while next <= until:
		await RenderingServer.frame_post_draw

		if _seconds < next:
			continue

		_pictures.append(get_viewport().get_texture().get_image())
		_measure()
		next += step

	_paste()
	get_tree().quit()


func _measure() -> void:
	var skeleton: Skeleton3D = _model.skeleton()
	var feet: String = ""

	for bone in FEET:
		var foot: Vector3 = (
			skeleton.global_transform
			* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		)

		feet += " %s(%.2f %.2f %.2f)" % [String(bone).right(1), foot.x, foot.y, foot.z]

	_say(
		(
			"at (%.2f %.2f %.2f) speed %.2f stance %s clip %s%s"
			% [
				_player.global_position.x,
				_player.global_position.y,
				_player.global_position.z,
				Vector2(_player.velocity.x, _player.velocity.z).length(),
				PlayerController.Stance.keys()[_player._stance],
				_model.current_animation(),
				feet
			]
		)
	)


func _paste() -> void:
	var columns: int = _arguments.get("--columns", "8").to_int()
	var size: Vector2i = _pictures[0].get_size()
	var rows: int = ceili(float(_pictures.size()) / columns)
	var sheet: Image = Image.create(
		size.x * columns, size.y * rows, false, _pictures[0].get_format()
	)

	for index in _pictures.size():
		@warning_ignore("integer_division")
		var corner: Vector2i = Vector2i(index % columns, index / columns) * size

		sheet.blit_rect(_pictures[index], Rect2i(Vector2i.ZERO, size), corner)

	sheet.save_png(_arguments["--out"])


func _stand_a_foe(ahead: float) -> void:
	var boss_id: String = _arguments.get("--boss", "")
	var foe: Creature = Creature.new() if boss_id.is_empty() else Boss.new(StringName(boss_id))

	if boss_id.is_empty():
		foe.species = Creature.Species[_arguments.get("--foe-kind", "goblin").to_upper()]

	foe.home = _player.global_position + Vector3.FORWARD * ahead
	foe.position = _player.global_position + Vector3.FORWARD * ahead
	foe.group = [foe]
	foe.seed_random(_arguments.get("--seed", "1").to_int())
	foe.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child(foe)
	foe.look_at(_player.global_position, Vector3.UP, true)

	if _arguments.has("--fight"):
		foe.prey = _player
		_watched = foe

		if foe is Boss:
			(foe as Boss).rouse()

		(_player.get_node(^"PlayerCombat") as PlayerCombat).vitals.set_base_maximum(
			Vitals.Pool.HEALTH, HERO_HEALTH
		)

		for phase in range(1, _arguments.get("--phase", "1").to_int()):
			BossVow.start(foe)

	if _arguments.has("--lock"):
		_player.get_node(^"TargetLock").call(
			&"_lock_on", foe.find_children("*", "CreatureBody", true, false)[0]
		)


func _blow_name() -> String:
	if _watched is Boss:
		return (_watched as Boss).current_move()

	if _watched is Creature:
		return (_watched as Creature)._artist.current()

	return UnarmedFighter.Move.keys()[_fighter.current_move()] if _fighter.is_attacking() else ""


## The game reads some keys as events and others as held actions: both see them.
func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _say(what: String) -> void:
	print("FILM %.3f %s" % [_seconds, what])


func _stripe_ground() -> void:
	var stripe_mesh: BoxMesh = BoxMesh.new()
	var stripe_material: StandardMaterial3D = StandardMaterial3D.new()

	stripe_material.albedo_color = STRIPE_COLOR
	stripe_mesh.size = STRIPE_SIZE
	stripe_mesh.material = stripe_material

	for index in STRIPE_COUNT:
		var stripe: MeshInstance3D = MeshInstance3D.new()

		stripe.mesh = stripe_mesh
		stripe.position.z = STRIPE_COUNT / 2.0 - index
		add_child(stripe)


## Game seconds: the hit stop holds the film with the world.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout
