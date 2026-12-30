class_name CameraRush
extends RefCounted
## The camera when the hero dashes: the view opens at once and closes again, and the pivot stays
## behind him, as in Genshin Impact, and catches up. Of PlayerCamera; still, it costs nothing.

const FOV_DEGREES: float = 9.0
const SECONDS: float = 0.55
## Shares of SECONDS at which the view is wide open and starts to close.
const OPENS: float = 0.16
const CLOSES: float = 0.4
## How much of what he covers the pivot does not, the farthest it stays (m), how fast it catches up
## (1/s) and where it is there.
const LAG_SHARE: float = 0.55
const LAG_LONGEST: float = 1.25
const LAG_PACE: float = 8.0
const LAG_LEAST: float = 0.004

## From the body to the pivot, in the world.
var lag: Vector3 = Vector3.ZERO

var _left: float = 0.0
var _was_at: Vector3 = Vector3.ZERO


func start(at: Vector3) -> void:
	_left = 1.0
	_was_at = at


func is_running() -> bool:
	return _left > 0.0 or lag != Vector3.ZERO


func advance(delta: float, at: Vector3) -> void:
	if _left > 0.0:
		_left = maxf(_left - delta / SECONDS, 0.0)
		lag -= Vector3(at.x - _was_at.x, 0.0, at.z - _was_at.z) * LAG_SHARE
		_was_at = at

	lag = lag.limit_length(LAG_LONGEST) * exp(-LAG_PACE * delta)

	if _left <= 0.0 and lag.length() < LAG_LEAST:
		lag = Vector3.ZERO


## Degrees the view is open now beyond the usual.
func fov() -> float:
	var gone: float = 1.0 - _left

	return FOV_DEGREES * smoothstep(0.0, OPENS, gone) * (1.0 - smoothstep(CLOSES, 1.0, gone))
