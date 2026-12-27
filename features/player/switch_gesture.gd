class_name SwitchGesture
extends RefCounted
## The gesture of drawing, sheathing or changing grip (WeaponHands): how long until the hand takes
## the weapon, when it changes place (`grabbed`), how long until the clip ends, and the knees that
## bend into the reach.

signal grabbed

## A mão entra no gesto de sacar ou guardar sem tranco (0,08 s cortava o braço para o cabo).
const BLEND_SECONDS: float = 0.15
## Drawing and sheathing standing, the knees bend into the reach, deepest at the grab, and
## straighten as the gesture settles (blind review of 2026-12-13: legs frozen, only the arms
## worked; Elden Ring's equip and unequip bend the knees and turn the trunk). BodyAccents.knee_dip
## at the deepest, and the walking speed (m/s) at which none is left. Número do Claude, o dono não
## escolheu.
const DIP: float = 0.8
const DIP_FADE_SPEED: float = 1.5

var _model: CharacterModel
## Quanto falta para a mão chegar no cabo e para o clipe acabar (melee/Draw ou melee/Sheathe).
var _grab_seconds_left: float = -1.0
var _clip_seconds_left: float = -1.0
var _clip_seconds: float = 1.0
var _grab_seconds: float = 0.0
var _has_grabbed: bool = true


func start(model: CharacterModel, clip: StringName, grab_seconds: float) -> void:
	_model = model
	_grab_seconds = grab_seconds
	_grab_seconds_left = grab_seconds
	_has_grabbed = false
	_clip_seconds_left = _model.animation_length(clip)
	_clip_seconds = maxf(_clip_seconds_left, 0.001)
	_model.play_upper_body(clip, 1.0, _model.draw_blend, 0.0, true)


func is_running() -> bool:
	return _clip_seconds_left > 0.0


func is_reaching() -> bool:
	return not _has_grabbed


## The rest of the clip is dropped (a blow cuts into it).
func stop() -> void:
	_clip_seconds_left = 0.0
	_model.stop_upper_body()


func advance(delta: float, ground_speed: float) -> void:
	_grab_seconds_left -= delta
	_clip_seconds_left -= delta

	# The body shows the pose of the frame before, so the hand is seen on the hilt one frame after the
	# grab second. Taken at that second, give or take a rounding hair, the hand was 5 to 15 cm short on
	# some days and right on others (test_back_draw, 24/12); half a frame past it, it is there always.
	if not _has_grabbed and _grab_seconds_left <= -0.5 * delta:
		_has_grabbed = true
		grabbed.emit()
	elif not is_running():
		_model.stop_upper_body()

	_model.gesture_dip = (
		dip(_clip_seconds - _clip_seconds_left, _grab_seconds, _clip_seconds)
		* clampf(1.0 - ground_speed / DIP_FADE_SPEED, 0.0, 1.0)
	)


## The knees' bend (BodyAccents.knee_dip) `elapsed` seconds into a gesture of `length` seconds whose
## hand takes the weapon at `grab`: down into the reach, deepest at the grab, back up by the end.
static func dip(elapsed: float, grab: float, length: float) -> float:
	if elapsed >= length or elapsed <= 0.0:
		return 0.0

	if elapsed < grab:
		return DIP * smoothstep(0.0, grab, elapsed)

	return DIP * (1.0 - smoothstep(grab, length, elapsed))
