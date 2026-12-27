class_name CameraImpulse
extends RefCounted
## The throw of the view when a blow lands: along the blow, never at random. It is furthest at the
## contact, swings and dies while the body is stopped on the blow and is back throw_settle_seconds
## after the stop ends. One at a time: of two blows in the same frame only the stronger is felt, and
## a weaker one never cuts a stronger still running. PlayerCamera adds offset() to its own place.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")

## Whose view is thrown.
var lens: Camera3D

var _way: Vector3 = Vector3.ZERO
var _metres: float = 0.0
var _hold_seconds: float = 0.0
var _seconds: float = INF


## A blow along `blow` (world) that stops the body for `stop_seconds` throws the view `metres` with
## it; the aim does not move.
func strike(blow: Vector3, metres: float, stop_seconds: float) -> void:
	if blow.is_zero_approx() or metres <= _metres * _strength_left():
		return

	_way = (lens.global_basis.inverse() * blow).normalized()
	_metres = metres
	_hold_seconds = maxf(stop_seconds, TUNING.throw_least_seconds)
	_seconds = 0.0


func is_running() -> bool:
	return _seconds < _hold_seconds + TUNING.throw_settle_seconds


## Real seconds, not those of a slowed world.
func advance(delta: float) -> void:
	_seconds += delta


## Where the view is now, from its place (m, view space).
func offset() -> Vector3:
	return _way * _metres * share_now()


## Part of the throw showing now: 1 at the contact, 0 at rest, negative on the way back.
func share_now() -> float:
	var hold: float = _seconds / maxf(_hold_seconds, 0.001)

	if not is_running():
		return 0.0

	if hold <= 1.0:
		return _swing(hold)

	return (
		_swing(1.0) * (1.0 - smoothstep(0.0, TUNING.throw_settle_seconds, _seconds - _hold_seconds))
	)


## Part of the throw's strength still in it, wherever the swing is now.
func _strength_left() -> float:
	if not is_running():
		return 0.0

	return exp(-TUNING.throw_damping * minf(_seconds / _hold_seconds, 1.0))


static func _swing(share: float) -> float:
	return exp(-TUNING.throw_damping * share) * cos(TAU * TUNING.throw_swings * share)


## The field of view that shows the body as if the lens had gone `metres` toward it: the arm holds
## the lens itself (SpringArm3D), so what goes in or out of the screen goes through the zoom.
static func fov_nearer(fov: float, metres: float, distance: float) -> float:
	var nearer: float = maxf(distance - metres, 0.1) / maxf(distance, 0.1)

	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * nearer))
