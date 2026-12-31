class_name ClipSteps
extends RefCounted
## The feet the clip itself takes off the ground (Footwork): a hop, a kick, a roll, a cut that
## steps. Such a foot goes where the clip takes it; how far it stood from there wears off on the
## way, so it comes down where the clip puts it and has no other step to take.
## Numbers of Claude, the owner did not choose them.

## A foot held this high (m) over where it rests is off the ground.
const LIFTED: float = 0.12
## How fast (per second) what it stood away from the clip's place wears off; it takes LEAVING
## seconds to go that fast, or a foot far behind would leave the ground with a jerk.
const FOLLOW: float = 22.0
const LEAVING: float = 0.06

var is_on: bool = false
var lifted: float = LIFTED
var follow: float = FOLLOW
## No foot goes faster than this (m/s), however late it is: it lands later (its own steps too).
var fastest: float = INF

## Where the clip had each foot in the frame before, on the ground it stands on.
var _was: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## How long (s) each foot has been in the air.
var _aloft: Array[float] = [0.0, 0.0]


## The clip holds the foot of side, height (m) over where it rests, in the air.
func is_up(side: int, height: float, size: float) -> bool:
	var is_lifted: bool = is_on and height > lifted * size

	if not is_lifted:
		_aloft[side] = 0.0

	return is_lifted


## Where the foot of side goes now, out of planted, where it was; wanted, the clip's place for it.
## All in the world but surface, the ground they stand on.
func go(
	side: int, planted: Transform3D, wanted: Transform3D, surface: Transform3D, delta: float
) -> Transform3D:
	var was: Transform3D = (surface * _was[side]).orthonormalized()
	var kept: float
	var turn: float
	var way: Vector3

	_aloft[side] += delta
	kept = exp(-follow * minf(_aloft[side] / LEAVING, 1.0) * delta)
	turn = angle_difference(LegReach.yaw(was), LegReach.yaw(planted)) * kept
	way = wanted.origin + (planted.origin - was.origin) * kept - planted.origin

	return Transform3D(
		Basis(Vector3.UP, turn) * wanted.basis, planted.origin + way.limit_length(fastest * delta)
	)


## The clip has the foot of side there (on the ground it stands on) in this frame.
func note(side: int, wanted: Transform3D) -> void:
	_was[side] = wanted
