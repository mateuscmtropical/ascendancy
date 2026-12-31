class_name BowSpell
extends ConjuredWeapon
## Spirit Bow: a bow of lightning, taller than its archer's reach, that he calls to his left hand
## and shoots as the weapon he holds until he undoes it (ConjuredWeapon has the calling, the key and
## the mana). While it is out the sight is his alone (owner, 27/12: "a mira fica livre e tem um
## ponto de mira"): the lock lets go and does not catch, nothing turns the body to an enemy and no
## arrow curves; it goes to the point in the middle of the screen, over the shoulder.
##
## The left click is the string: a tap is a quick arrow, held it draws, level by level, stronger
## and dearer all the while, and letting go shoots. The right click eases a drawn string. The whole
## body shoots, each arrow of a chain in another way (BowDance).
##
## Drawn: II, the arrow goes through two bodies more. III, two more fly at each side of it. IV, the
## one in the middle calls a rain of arrows (ArrowRain) over the first body it meets, or where it
## ends. QuickCast keeps the time and the levels, as with every starter spell.

const CALL: AudioStream = preload("res://art/audio/bow_call.wav")
const AWAY: AudioStream = preload("res://art/audio/bow_away.wav")
const LOOSE: AudioStream = preload("res://art/audio/bow_loose.tres")
const GREAT_LOOSE: AudioStream = preload("res://art/audio/bow_great_loose.wav")
const HUM: AudioStream = preload("res://art/audio/bow_draw.wav")
const LEVEL: AudioStream = preload("res://art/audio/bow_level.wav")
const CALL_DB: float = 0.0
const AWAY_DB: float = -4.0
const LOOSE_DB: float = -4.0
const GREAT_DB: float = 0.0
const SIGHT_RADIUS: float = 0.05
const HOLD_RATE: float = 9.0
## How far from the point the marks of the sight stand with the string loose (px).
const LOOSE_SIGHT: float = 9.0
const DRAW_CLIP: StringName = &"bow/Bow_Draw"
## From the third level on he holds the string down on one knee.
const DEEP_CLIP: StringName = &"bow/Bow_Deep"
## The call: until when (share of it) the light only gathers, before the bow opens out of the hand.
const GATHER_SHARE: float = 0.68
const GATHER_METRES: float = 1.7
const CALL_FLASH: float = 1.0
const CALL_JOLT: float = 0.3
## The flash of an arrow leaving, from the first level to the last.
const LOOSE_FLASH: Vector2 = Vector2(0.5, 1.35)
## The string is back in this long, and the hand is thrown open in this long (s).
const FLING_SECONDS: float = 0.09

@export_group("Arrow")
## How fast an arrow flies (m/s): quick enough to aim at a runner with hardly any lead.
@export var arrow_speed: float = 62.0
## The first arrow beside the middle one leaves this far from it (degrees); the next, twice that.
@export var side_degrees: float = 3.2
## What each of those hurts, against the middle one.
@export var side_share: float = 0.6

@export_group("Rain")
@export var rain_arrows: int = 30
@export var rain_height: float = 9.0
@export var rain_speed: float = 34.0
## From the end of the great arrow to the first of the rain, and to the last (s).
@export var rain_wait: float = 0.35
@export var rain_seconds: float = 1.3

@export_group("Body")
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

var _bow: SpiritBow
var _pose: BowPose = BowPose.new()
var _gathered: SpellDust
var _dance: BowDance
## Since the gesture of now began (s).
var _dance_for: float = INF
## The arrow of this gesture is gone.
var _is_loosed: bool = false
var _has_opened: bool = false
## How much of the pose the arms have: a roll has them for itself.
var _held: float = 0.0
var _aim: float = 0.0
var _string: float = 0.0
var _hand_pull: float = 0.0
## The last shot still holds the arm up (s).
var _hold_left: float = 0.0
var _way: Vector3 = Vector3.FORWARD


func _ready() -> void:
	super()
	is_free_aimed = true
	walk_pace = draw_pace

	if _player == null or _cast == null:
		return

	model.posed.connect(_follow_hand)
	model.body_built.connect(_on_body_built)


## Every arrow of it is the same: no chain that hits harder.
func is_finisher() -> bool:
	return false


func is_heavy() -> bool:
	return level > 1


## A held string gives more than its level: up to the next one, bit by bit.
func energy_now() -> float:
	return _between(
		maxf(held_seconds, power.charge_seconds),
		func(of_level: QuickSpellNumbers) -> float: return of_level.energy
	)


func on_thrown() -> void:
	_begin_dance(BowDance.of_level(level) if held_seconds > 0.0 else BowDance.of_chain(step))


func gesture() -> QuickGesture:
	if _dance == null:
		return BowDance.of_chain(step).gesture

	return _dance.gesture


func charge_clips() -> Array[StringName]:
	return [DRAW_CLIP, DRAW_CLIP, DEEP_CLIP]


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
	if _bow != null and _bow.is_inside_tree() and is_out and _has_opened:
		return _bow.global_position

	return super()


## The point of the sight covers whoever is under it, and creatures have no body the ray of the
## camera could find: seen from the camera, the first thing on the way to that point.
func aim_at(point: Vector3) -> void:
	var camera: Camera3D = _lens()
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


## The camera of the sight.
func _lens() -> Camera3D:
	if _cast == null or _cast.caster.camera == null:
		return get_viewport().get_camera_3d()

	return _cast.caster.camera.lens()


func _prepare() -> void:
	EffectPrewarm.keep(SpiritBow.sample(numbers.color), self)
	EffectPrewarm.keep(MagicArrow.sample(numbers.color), self)
	EffectPrewarm.keep(BowFlash.sample(numbers.color), self)


## The weapons go to their places and he winds up over his two fists while light runs into them.
func _come_out() -> void:
	var lock: TargetLock = _player.get_node_or_null(^"TargetLock") as TargetLock

	if lock != null:
		lock.is_off = true

	if _bow == null:
		_bow = SpiritBow.new()
		_bow.top_level = true
		add_child(_bow)

	_has_opened = false
	_bow.undone = 0.0
	_bow.grown = 0.0
	_bow.paint(numbers.color, 0)
	_way = front()
	_join_skeleton()
	_begin_dance(BowDance.call_out(call_seconds, call_gesture_seconds))
	_cast.caster.flick(self, _dance.gesture.clip, call_seconds * GATHER_SHARE, call_gesture_seconds)
	_gathered = SpellDust.new()
	_gathered.top_level = true
	add_child(_gathered)
	_play(CALL, super.hand_point(), CALL_DB)


## It breaks: every piece of it burns away and flies off.
func _go_away() -> void:
	var lock: TargetLock = _player.get_node_or_null(^"TargetLock") as TargetLock
	var at: Vector3 = _bow.global_position

	if lock != null:
		lock.is_off = false

	_drop_gathered()
	_bow.rest()
	_wheel()._crosshair.is_kept = false

	if not _has_to_go():
		_begin_dance(BowDance.put_down(undo_seconds))
		_cast.caster.flick(self, _dance.gesture.clip, INF, undo_seconds)

	if not _has_opened:
		return

	_play(AWAY, at, AWAY_DB)
	BowFlash.burst(self, at, _bow.global_basis.y, numbers.color, 0.6, 180.0)

	for side: float in [-1.0, 1.0]:
		SpellDust.scatter(
			self,
			_bow.global_transform * BowShape.spine(0.6, side),
			Vector3.UP,
			numbers.color,
			1.0,
			dust
		)


func _show_out(delta: float) -> void:
	var is_drawing: bool = _is_drawing()
	var rolls: bool = _cast.dodge.is_rolling()
	var can_aim: bool = _dance == null or _dance.can_aim(_dance_for)

	_dance_for += delta
	_hold_left = maxf(_hold_left - delta, 0.0)
	_show_call()
	_bow.undone = undone_share()
	_bow.faint = _faintness() if is_out else 0.0
	_aim = _eased(_aim, float(is_whole() and can_aim and (is_drawing or _hold_left > 0.0)), delta)
	_string = _pull_now() if is_drawing and is_whole() else 0.0
	_bow.pull = _string * smoothstep(0.5, 0.95, _aim)
	_bow.charge = charge_ratio() if _cast.is_charging() and is_drawing else 0.0
	_bow.advance(delta)
	# He does not carry it until it is there: the call has the arms.
	_held = move_toward(_held, float(is_out and _carries() and not rolls), delta * HOLD_RATE)
	_hand_pull = maxf(_bow.pull, _hand_pull if _is_loosed else 0.0)
	_pose.held = smoothstep(0.0, 1.0, _held)
	_pose.aim = _aim
	_pose.pull = _hand_pull
	_pose.flung = move_toward(_pose.flung, float(_is_loosed), delta / FLING_SECONDS)
	_pose.way = _way
	_turn_body()
	_frame_sight()
	_keep_pose_last()


func _strike(from: Vector3, way: Vector3) -> void:
	var is_great: bool = level > 2
	var right: Vector3 = way.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(way).normalized()
	var share: float = float(level - 1) / maxi(level_count() - 1, 1)
	var tip: Vector3 = from + way * 0.5

	_is_loosed = true
	_hand_pull = maxf(_string, tap_pull)
	_hold_left = _dance.hold_seconds if _dance != null else 0.4
	_bow.paint(power.color, level)
	_bow.loose()
	BowFlash.burst(self, tip, way, power.color, lerpf(LOOSE_FLASH.x, LOOSE_FLASH.y, share))

	for index in power.count:
		@warning_ignore("integer_division")
		var place: int = (index + 1) / 2
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var aside: float = deg_to_rad(side_degrees) * place * side

		MagicArrow.from_bow(self, index == 0).loose(from, way.rotated(up, aside))

	_play(GREAT_LOOSE if is_great else LOOSE, from, GREAT_DB if is_great else LOOSE_DB)


## Light runs from the ground and the body to the fists; then the bow opens out of the left one,
## grip first, and the string snaps tight with a flash.
func _show_call() -> void:
	var share: float = made_share()
	var grown: float = clampf((share - GATHER_SHARE) / (1.0 - GATHER_SHARE), 0.0, 1.0)

	if not is_out:
		return

	if _gathered != null:
		var palm: Vector3 = _palm()

		_gathered.global_position = palm
		_gathered.gather(
			_out_for * 1.6,
			_player.global_position + Vector3.UP * 0.2 - palm,
			GATHER_METRES,
			numbers.color,
			dust
		)

	_bow.grown = grown

	if _has_opened or grown <= 0.0:
		return

	_has_opened = true
	_drop_gathered()
	_bow.loose()
	_bow.rest()
	_cast.caster.jolt(CALL_JOLT)
	BowFlash.burst(self, _palm(), Vector3.UP, numbers.color, CALL_FLASH, 180.0)
	SpellDust.scatter(self, _palm(), Vector3.UP, numbers.color, 1.4, dust).mark(1.6)
	_wheel()._crosshair.is_kept = true


## Between the two fists.
func _palm() -> Vector3:
	return super.hand_point()


func _drop_gathered() -> void:
	if _gathered != null:
		_gathered.queue_free()
		_gathered = null


## The arms are the pose's from the end of the call on, and until the bow is gone.
func _carries() -> bool:
	return _out_for >= call_gesture_seconds * 0.62 or _is_drawing()


func _is_drawing() -> bool:
	return _cast.is_casting_of(self) and (_cast.is_charging() or _cast.is_winding_up())


func _begin_dance(dance: BowDance) -> void:
	_dance = dance
	_dance_for = 0.0
	_is_loosed = false


## The turns of the gesture. Over his head only when nothing else moves him.
func _turn_body() -> void:
	var stands: bool = Vector2(_player.velocity.x, _player.velocity.z).length() < 0.4
	var is_free: bool = is_out and not _cast.dodge.is_rolling()

	_pose.tilt = _dance.tilt(_dance_for) if is_free else Vector2.ZERO
	_pose.spin = BowDance.turned(_dance.spin, _dance_for) if is_free else 0.0
	_pose.flip = BowDance.turned(_dance.flip, _dance_for) if is_free and stands else 0.0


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


func _vanish() -> void:
	var camera: PlayerCamera = _cast.caster.camera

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


func _exit_tree() -> void:
	super()

	if is_instance_valid(_pose) and _pose.get_parent() == null:
		_pose.free()
