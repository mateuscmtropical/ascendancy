class_name BowSpell
extends QuickSpell
## Spirit Bow: a bow of light the hero calls to his left hand and keeps there. While it is out the
## sight is his alone (owner, 27/12: "a mira fica livre e tem um ponto de mira"): the lock lets go
## and does not catch, nothing turns the body to an enemy and no arrow curves; it goes to the point
## in the middle of the screen, over the shoulder.
##
## Picked in the wheel it only comes out. Then the left click (or the key of the starter spells) is
## the string: a tap is a quick arrow, held it draws, level by level, and letting go shoots. The
## right click eases a drawn string and, with nothing on it, puts the bow away; so do the key of the
## weapons, any other spell, a mount, the walls of the village and a fall. A roll or a jump does
## not.
##
## Drawn: II, the arrow goes through two bodies more. III, two more fly at each side of it. IV, the
## one in the middle calls a rain of arrows where it ends (ArrowRain). QuickCast keeps the time, the
## levels and the mana, as with every starter spell.

signal taken_out
signal put_away

const CALL: AudioStream = preload("res://art/audio/bow_call.wav")
const AWAY: AudioStream = preload("res://art/audio/bow_away.wav")
const LOOSE: AudioStream = preload("res://art/audio/bow_loose.tres")
const GREAT_LOOSE: AudioStream = preload("res://art/audio/bow_great_loose.wav")
const HUM: AudioStream = preload("res://art/audio/bow_draw.wav")
const LEVEL: AudioStream = preload("res://art/audio/bow_level.wav")
const CALL_DB: float = -4.0
const AWAY_DB: float = -8.0
const LOOSE_DB: float = -4.0
const GREAT_DB: float = 0.0
const CAST_ACTION: StringName = &"attack_punch"
const AWAY_ACTION: StringName = &"attack_kick"
const SIGHT_RADIUS: float = 0.05
## The grains it is made of when it comes and goes.
const CALL_GRAINS: float = 0.9
const HOLD_RATE: float = 7.0
## How far from the point the marks of the sight stand with the string loose (px).
const LOOSE_SIGHT: float = 9.0

@export_group("Arrow")
## How fast an arrow flies (m/s): quick enough to aim at a runner with hardly any lead.
@export var arrow_speed: float = 62.0
## The first arrow beside the middle one leaves this far from it (degrees); the next, twice that.
@export var side_degrees: float = 3.2

@export_group("Rain")
@export var rain_arrows: int = 16
@export var rain_height: float = 9.0
@export var rain_speed: float = 34.0
## From the end of the great arrow to the first of the rain, and to the last (s).
@export var rain_wait: float = 0.35
@export var rain_seconds: float = 1.3

@export_group("Body")
## From nothing to the bow in the hand, and back (s).
@export var grow_seconds: float = 0.35
## How fast the bow goes up to shoot and comes down after (1/s).
@export var raise_rate: float = 14.0
@export var lower_rate: float = 4.5
## A tap draws the string this far (0 to 1); a held one, to the end by the second level.
@export var tap_pull: float = 0.6
## How much of his pace is left while he draws.
@export var draw_pace: float = 0.6

@export_group("Sight")
## The camera comes closer and to the side with the bow out (m), and sees this much narrower with
## the string drawn (degrees).
@export var camera_closer: float = 2.0
@export var camera_side: float = 0.62
@export var camera_zoom_degrees: float = 13.0

var is_out: bool = false

var _bow: SpiritBow
var _pose: BowPose = BowPose.new()
var _was_armed: bool = false
## How much of the pose the arms have: a roll has them for itself.
var _held: float = 0.0
var _aim: float = 0.0
var _string: float = 0.0
var _hand_pull: float = 0.0
## The last shot still holds the arm up (s).
var _hold_left: float = 0.0
var _way: Vector3 = Vector3.FORWARD

@onready var _player: PlayerController = get_parent() as PlayerController
@onready var _cast: QuickCast = get_node_or_null(^"../QuickCast") as QuickCast


func _ready() -> void:
	super()
	set_process(false)
	is_free_aimed = true
	walk_pace = draw_pace

	if _player == null or _cast == null:
		return

	_cast.cast_started.connect(_on_cast_started)
	model.posed.connect(_follow_hand)
	model.body_built.connect(_on_body_built)
	(_player.get_node(^"SpellWheel") as SpellWheel).spell_chosen.connect(_on_spell_chosen)


## Before the fighter and the hands: with the bow out the two buttons are its own.
func _input(event: InputEvent) -> void:
	if not is_out or not _player.is_input_enabled or _wheel_is_busy():
		return

	if event.is_action_pressed(WeaponHands.TOGGLE_ACTION):
		put_it_away(false)

		return

	if event.is_action_pressed(CAST_ACTION):
		_cast.pick(self)
		_cast.ask(CAST_ACTION)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(AWAY_ACTION) and not _cast.is_charging():
		put_it_away()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var is_drawing: bool = _cast.is_charging() or _cast.is_winding_up()

	if is_out and _has_to_go():
		put_it_away(false)

	_hold_left = maxf(_hold_left - delta, 0.0)
	_bow.grown = move_toward(_bow.grown, float(is_out), delta / grow_seconds)
	_aim = _eased(_aim, float(is_out and (is_drawing or _hold_left > 0.0)), delta)
	_string = _pull_now() if is_drawing else 0.0
	_hand_pull = maxf(_string, _hand_pull - delta * 2.2)
	_bow.pull = _string
	_bow.advance(delta)
	_held = move_toward(_held, _bow.grown * float(not _cast.dodge.is_rolling()), delta * HOLD_RATE)
	_pose.held = smoothstep(0.0, 1.0, _held)
	_pose.aim = _aim
	_pose.pull = _hand_pull
	_pose.way = _way
	_frame_sight()
	_keep_pose_last()

	if not is_out and _bow.grown <= 0.0:
		_let_go()


## The bow comes to the hand; the weapons go back to their places.
func take_out() -> void:
	var hands: WeaponHands = _player.get_node_or_null(^"WeaponHands") as WeaponHands
	var lock: TargetLock = _player.get_node_or_null(^"TargetLock") as TargetLock

	if is_out:
		return

	is_out = true
	_was_armed = hands != null and hands.is_armed()

	if hands != null:
		hands.set_armed(false)

	if lock != null:
		lock.is_off = true

	if _bow == null:
		_bow = SpiritBow.new()
		_bow.top_level = true
		add_child(_bow)

	_bow.paint(numbers.color, 0)
	_way = front()
	_join_skeleton()
	set_process(true)
	_play(CALL, hand_point(), CALL_DB)
	SpellDust.scatter(self, hand_point(), Vector3.UP, numbers.color, CALL_GRAINS, dust)
	_wheel()._crosshair.is_kept = true
	taken_out.emit()


## It goes out like a lamp. gives_back: the weapons he had in his hands come back to them.
func put_it_away(gives_back: bool = true) -> void:
	var hands: WeaponHands = _player.get_node_or_null(^"WeaponHands") as WeaponHands
	var lock: TargetLock = _player.get_node_or_null(^"TargetLock") as TargetLock

	if not is_out:
		return

	is_out = false

	if _cast.is_charging() or _cast.is_winding_up():
		_cast.give_up()

	if hands != null and gives_back and _was_armed:
		hands.set_armed(true)

	if lock != null:
		lock.is_off = false

	_bow.rest()
	_play(AWAY, hand_point(), AWAY_DB)
	SpellDust.scatter(self, hand_point(), Vector3.UP, numbers.color, CALL_GRAINS * 0.7, dust)
	_wheel()._crosshair.is_kept = false
	put_away.emit()


## Picked, or asked for again after it was put away: it comes out and shoots nothing.
func comes_out() -> bool:
	if is_out:
		return false

	take_out()

	return true


## Every arrow of it is the same: no chain and no big third one.
func is_finisher() -> bool:
	return false


func charge_look() -> ChargeLook:
	var look: ChargeLook = ChargeLook.new()

	look.hum = HUM
	look.level_sound = LEVEL

	return look


func show_charge(is_held: bool) -> void:
	if is_held and _bow != null:
		_bow.paint(level_color(level_now()), level_now())


func level_color(of_level: int) -> Color:
	return numbers.at(of_level).color


## The arrow leaves from the bow.
func hand_point() -> Vector3:
	if _bow != null and _bow.is_inside_tree() and is_out:
		return _bow.global_position

	return super()


## The point of the sight covers whoever is under it, and creatures have no body the ray of the
## camera could find: seen from the camera, the first thing on the way to that point.
func aim_at(point: Vector3) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var from: Vector3
	var way: Vector3
	var hit: Dictionary

	super(point)

	if camera == null or not point.is_finite():
		return

	way = camera.global_position.direction_to(point)
	from = (
		camera.global_position
		+ (
			way
			* maxf(
				(caster().global_position + Vector3.UP - camera.global_position).dot(way) + 0.3, 0.0
			)
		)
	)
	hit = FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, point, SIGHT_RADIUS, caster()
	)
	aim_target = hit.get("position", point)


func _prepare() -> void:
	EffectPrewarm.keep(SpiritBow.sample(numbers.color), self)
	EffectPrewarm.keep(MagicArrow.sample(numbers.color), self)


func _strike(from: Vector3, way: Vector3) -> void:
	var is_great: bool = level > 2
	var right: Vector3 = way.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(way).normalized()

	_hold_left = 0.45
	_bow.paint(power.color, level)
	_bow.loose()

	for index in power.count:
		@warning_ignore("integer_division")
		var place: int = (index + 1) / 2
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var aside: float = deg_to_rad(side_degrees) * place * side

		MagicArrow.from_bow(self, index == 0).loose(from, way.rotated(up, aside))

	_play(GREAT_LOOSE if is_great else LOOSE, from, GREAT_DB if is_great else LOOSE_DB)


## How far the string is drawn now: a tap a part of the way, held on to the end.
func _pull_now() -> float:
	var full: float = maxf(numbers.at(2).charge_seconds, 0.1)
	var tap: float = clampf(_cast.wind_up_share(), 0.0, 1.0) * tap_pull

	if level > 1:
		return 1.0

	if not _cast.is_charging():
		return tap

	return lerpf(tap_pull, 1.0, smoothstep(0.0, full, held_seconds))


func _eased(value: float, goal: float, delta: float) -> float:
	var rate: float = raise_rate if goal > value else lower_rate

	return move_toward(lerpf(value, goal, 1.0 - exp(-rate * delta)), goal, delta * 0.2)


func _has_to_go() -> bool:
	return (
		_player.is_riding()
		or _player.is_flying
		or PlayerCombat.is_at_peace(_player)
		or PlayerCombat.is_fallen(_player)
	)


## The bow and the sight look where the camera looks, drawn or not.
func _frame_sight() -> void:
	var camera: PlayerCamera = _cast.caster.camera
	var share: float = _bow.grown * float(is_out)

	if camera == null:
		return

	aim_at(camera.aim_point())
	_way = way_from(_player.global_position + Vector3.UP * 1.35)

	if is_out:
		_wheel()._crosshair.spread = LOOSE_SIGHT * (1.0 - _string)

	camera.shot_frame = Vector3(
		camera_closer * share, camera_side * share, camera_zoom_degrees * _string * share
	)


func _follow_hand() -> void:
	if _bow != null and _bow.visible:
		_bow.global_transform = BowPose.bow_transform(model.skeleton())


## The last of the modifiers, in the skeleton of now (it changes with the body).
func _join_skeleton() -> void:
	var skeleton: Skeleton3D = model.skeleton()

	if not is_instance_valid(_pose):
		_pose = BowPose.new()

	if _pose.get_parent() != skeleton:
		if _pose.get_parent() != null:
			_pose.get_parent().remove_child(_pose)

		skeleton.add_child(_pose)

	_keep_pose_last()


## Over the gestures of the trunk, that may have come to the skeleton after it.
func _keep_pose_last() -> void:
	var skeleton: Node = _pose.get_parent()

	if skeleton != null and _pose.get_index() != skeleton.get_child_count() - 1:
		skeleton.move_child(_pose, -1)


func _let_go() -> void:
	var camera: PlayerCamera = _cast.caster.camera

	set_process(false)
	_bow.visible = false
	_aim = 0.0

	_held = 0.0

	if is_instance_valid(_pose) and _pose.get_parent() != null:
		_pose.get_parent().remove_child(_pose)

	if camera != null:
		camera.shot_frame = Vector3.ZERO


## Another body, another skeleton: the pose went with the old one.
func _on_body_built() -> void:
	if is_processing():
		_join_skeleton()


func _on_cast_started(spell: QuickSpell) -> void:
	if spell != self:
		put_it_away(false)


func _on_spell_chosen(index: int) -> void:
	if _wheel().spells[index] != self:
		put_it_away()


func _wheel() -> SpellWheel:
	return _player.get_node(^"SpellWheel") as SpellWheel


func _wheel_is_busy() -> bool:
	return _wheel().is_busy()


func _exit_tree() -> void:
	if is_instance_valid(_pose) and _pose.get_parent() == null:
		_pose.free()
