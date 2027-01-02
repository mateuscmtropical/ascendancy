class_name BossShot
extends Camera3D
## The first time the hero comes into the hall of a boss who has one of these (shot in the
## BossCatalog), the camera leaves him, goes down the hall to the boss and comes back: of Aldric,
## how he rises from his throne, drives the great sword into the floor and walks away from it. From
## the door, 45 m off, all of that was a blue dot (owner, 2027-01-02: "não vi ele cravando a espada
## no chão"). Meanwhile the hero stands where he is; jump or dodge cuts it short, and who falls and
## comes again fights at once. Numbers of Claude, the owner chose none.

## Of the throne: when (s), then the eye and what it looks at in the place where the boss sits (m;
## x to his left, z ahead of him), and the angle of the lens (degrees). He drives the sword in at
## 2.4 s and sets out at 4.2 s; his feet and the floor it breaks stay over the bar of his health.
const FROM_THE_THRONE: Dictionary[String, Array] = {
	"times": [0.0, 1.1, 2.5, 3.7, 5.3],
	"eyes":
	[
		Vector3(-1.6, 1.7, 9.0),
		Vector3(-2.7, 1.0, 5.6),
		Vector3(-2.3, 0.75, 5.0),
		Vector3(-2.6, 0.95, 5.9),
		Vector3(-2.9, 1.4, 7.8),
	],
	"looks":
	[
		Vector3(0.0, 1.5, 0.0),
		Vector3(0.0, 1.15, 0.5),
		Vector3(0.0, 0.95, 1.0),
		Vector3(0.0, 1.1, 1.4),
		Vector3(0.0, 1.2, 2.6),
	],
	"lens": [50.0, 52.0, 54.0, 52.0, 52.0],
}
## How long it takes to go to him and to come back.
const GOES: float = 1.1
const RETURNS: float = 0.8
const SKIPS: Array[StringName] = [&"jump", &"dodge"]
## The black bars of the picture, each this share of the screen: the bar of his health and his name
## stay clear of the one below.
const BARS: float = 0.088
const BARS_SECONDS: float = 0.4
const SHAKE_DECAY: float = 1.7
const SHAKE_METRES: float = 0.09
## Two rates that never meet, across and up (rad/s).
const SHAKE_RATES: Vector2 = Vector2(41.0, 33.0)

## Who was already shown, by boss_id, since the game was opened.
static var seen: Dictionary[StringName, bool] = {}

var _boss: Boss
var _hero: PlayerController
var _usual: Camera3D
var _plan: Dictionary
var _seat: Transform3D
var _seconds: float = 0.0
var _shake: float = 0.0
var _was_listening: bool = false
var _bars: Array[ColorRect] = []


## The shot of that boss, if he has one, it is his first time and the screen is the hero's.
static func roll(fight: Node3D, boss: Boss, prey: Node3D) -> BossShot:
	var plan: Dictionary = BossCatalog.of(boss.boss_id).get("shot", {})
	var usual: Camera3D = fight.get_viewport().get_camera_3d()
	var shot: BossShot

	if plan.is_empty() or seen.has(boss.boss_id) or not prey is PlayerController:
		return null

	if usual == null or not prey.is_ancestor_of(usual):
		return null

	seen[boss.boss_id] = true
	shot = BossShot.new()
	shot.name = "BossShot"
	shot._boss = boss
	shot._hero = prey
	shot._usual = usual
	shot._plan = plan
	shot._seat = boss.global_transform.orthonormalized()
	fight.add_child(shot)

	return shot


func _ready() -> void:
	var screen: CanvasLayer = CanvasLayer.new()

	top_level = true
	far = _usual.far
	add_to_group(Destruction.SHAKE_GROUP)
	# Under the name and the health of the boss.
	screen.layer = 0
	add_child(screen)

	for side: int in 2:
		var bar: ColorRect = ColorRect.new()

		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		screen.add_child(bar)
		_bars.append(bar)

	_was_listening = _hero.is_input_enabled
	_hero.is_input_enabled = false
	_show_moment()
	make_current()


func _process(delta: float) -> void:
	_seconds += delta
	_shake = maxf(_shake - SHAKE_DECAY * delta, 0.0)

	if _seconds >= length() or not _boss.is_fighting() or PlayerCombat.is_fallen(_hero):
		finish()

		return

	_show_moment()


func _input(event: InputEvent) -> void:
	for action in SKIPS:
		if event.is_action_pressed(action) and not event.is_echo():
			get_viewport().set_input_as_handled()
			finish()

			return


func _exit_tree() -> void:
	_give_back()


func length() -> float:
	return _plan["times"][-1] + RETURNS


## From 0 to 1, added to what still shakes: what it is near of shakes it, not the hero.
func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.0)


func finish() -> void:
	_give_back()
	queue_free()


## The screen and the keys are the hero's again.
func _give_back() -> void:
	if _usual == null:
		return

	if is_instance_valid(_usual) and is_current():
		_usual.make_current()

	if is_instance_valid(_hero) and _was_listening:
		_hero.is_input_enabled = true

	_usual = null


func _show_moment() -> void:
	var share: float = share_at(_seconds)
	var eye: Transform3D = place_at(_seconds)
	var usual: Transform3D = _usual.global_transform
	var thrown: float = _shake * _shake * SHAKE_METRES
	var wide: float = minf(_seconds, length() - _seconds) / BARS_SECONDS

	global_transform = Transform3D(
		Basis(
			usual.basis.get_rotation_quaternion().slerp(eye.basis.get_rotation_quaternion(), share)
		),
		usual.origin.lerp(eye.origin, share)
	)
	fov = lerpf(_usual.fov, _along("lens", _seconds), share)
	h_offset = sin(_seconds * SHAKE_RATES.x) * thrown
	v_offset = sin(_seconds * SHAKE_RATES.y) * thrown
	_open_bars(BARS * smoothstep(0.0, 1.0, wide))


## How much of the picture is the boss's, and not the hero's.
func share_at(seconds: float) -> float:
	return minf(
		smoothstep(0.0, GOES, seconds), 1.0 - smoothstep(length() - RETURNS, length(), seconds)
	)


## Where the eye of the shot is at that second, in the world.
func place_at(seconds: float) -> Transform3D:
	var eye: Vector3 = _seat * (_along("eyes", seconds) as Vector3)

	return Transform3D(Basis.IDENTITY, eye).looking_at(
		_seat * (_along("looks", seconds) as Vector3)
	)


## The value of the plan there, going through each of them without a stop.
func _along(what: String, seconds: float) -> Variant:
	var times: Array = _plan["times"]
	var values: Array = _plan[what]
	var last: int = times.size() - 1
	var index: int = clampi(times.bsearch(seconds, false) - 1, 0, last - 1)
	var share: float = clampf(inverse_lerp(times[index], times[index + 1], seconds), 0.0, 1.0)
	var before: int = maxi(index - 1, 0)
	var after: int = mini(index + 2, last)
	var span: float = times[index + 1] - times[index]
	var leaves: Variant = (
		(values[index + 1] - values[before]) * (span / (times[index + 1] - times[before]))
	)
	var arrives: Variant = (values[after] - values[index]) * (span / (times[after] - times[index]))
	var squared: float = share * share
	var cubed: float = squared * share

	return (
		values[index] * (2.0 * cubed - 3.0 * squared + 1.0)
		+ leaves * (cubed - 2.0 * squared + share)
		+ values[index + 1] * (3.0 * squared - 2.0 * cubed)
		+ arrives * (cubed - squared)
	)


func _open_bars(high: float) -> void:
	_bars[0].anchor_bottom = high
	_bars[1].anchor_top = 1.0 - high
