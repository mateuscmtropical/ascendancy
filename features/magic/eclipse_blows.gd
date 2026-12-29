class_name EclipseBlows
extends RefCounted
## The blows of the sword of black fire, body and all: where hips, trunk, feet and hands are at each
## moment of each one. A blow is wound up long, struck in a blink and held where it ended, and the
## next one is wound up out of there. EclipsePose lays them on the skeleton.
##
## Times are in seconds from the strike (0). Lengths in metres, turns in radians. +X is his left, +Y
## up and +Z ahead. Hips and feet are on the ground he stands on; the hands and the way of the blade
## go with his chest: from the middle of his shoulders, turned as it is turned.

## CLEAVE, REAP, RISE and CRUSH follow one another. The coils are held while a blow is charged.
enum Blow {
	CLEAVE, REAP, RISE, CRUSH, THRUST, CRESCENT, SUNDER, COIL_THRUST, COIL_CRESCENT, COIL_SUNDER
}
## How a moment is reached: gathering, still as a drawn bow, thrown, straight through, dying out.
enum Way { GATHER, CREEP, THROW, THROUGH, SETTLE }

## The order of the taps, and what each stroke of a charge is.
const CHAIN: Array[Blow] = [Blow.CLEAVE, Blow.REAP, Blow.RISE, Blow.CRUSH]
const CHARGED: Array[Blow] = [Blow.CLEAVE, Blow.THRUST, Blow.CRESCENT, Blow.SUNDER]
const COILS: Array[Blow] = [Blow.COIL_THRUST, Blow.COIL_CRESCENT, Blow.COIL_SUNDER]
## From the press (or the letting go) to the strike, to the next blow and to the end (s).
const TIMES: Dictionary[Blow, Vector3] = {
	Blow.CLEAVE: Vector3(0.46, 0.8, 1.3),
	Blow.REAP: Vector3(0.44, 0.72, 1.2),
	Blow.RISE: Vector3(0.38, 0.66, 1.15),
	Blow.CRUSH: Vector3(0.62, 1.12, 1.6),
	Blow.THRUST: Vector3(0.3, 0.72, 1.1),
	Blow.CRESCENT: Vector3(0.34, 0.8, 1.2),
	Blow.SUNDER: Vector3(0.36, 1.0, 1.4),
}
## The farthest he goes with each to reach who he strikes (m), the share of it he goes with nobody
## there, and from which share of the winding up.
const STRIDES: Dictionary[Blow, float] = {
	Blow.CLEAVE: 1.05,
	Blow.REAP: 1.65,
	Blow.RISE: 1.65,
	Blow.CRUSH: 1.95,
	Blow.THRUST: 1.15,
	Blow.CRESCENT: 0.6,
	Blow.SUNDER: 0.7,
}
const ALONE: float = 0.6
const STRIDE_FROM: float = 0.45
## A coil goes on tightening for this long (s).
const TIGHT: float = 0.95
## From when to when the blade cuts the air (s).
const CUTS: Dictionary[Blow, Vector2] = {
	Blow.CLEAVE: Vector2(-0.10, 0.15),
	Blow.REAP: Vector2(-0.10, 0.15),
	Blow.RISE: Vector2(-0.10, 0.15),
	Blow.CRUSH: Vector2(-0.10, 0.0),
	Blow.THRUST: Vector2(-0.06, 0.0),
	Blow.CRESCENT: Vector2(-0.10, 0.15),
	Blow.SUNDER: Vector2(-0.10, 0.0),
}

static var _moments: Dictionary[Blow, Array] = {}


## One moment of a blow.
class Moment:
	extends RefCounted
	var at: float = 0.0
	var way: Way = Way.GATHER
	var hips: Vector3 = Vector3.ZERO
	## The whole body round itself, the chest over the hips, ahead, and to his left.
	var yaw: float = 0.0
	var twist: float = 0.0
	var lean: float = 0.0
	var side: float = 0.0
	var grip: Vector3 = Vector3.ZERO
	var edge: Vector3 = Vector3.UP
	var free: Vector3 = Vector3.ZERO
	## 1: the other hand is on the grip too.
	var both: float = 0.0
	## Of each foot: to his left, ahead, how far it is turned, and 1 if it steps there.
	var feet: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	## How far off the ground the feet that step are (m).
	var leap: float = 0.0

	func chest() -> Basis:
		return Basis(Vector3.UP, yaw + twist)

	## The way from here to there.
	func to(next: Moment, share: float) -> Moment:
		var now: Moment = Moment.new()

		now.hips = hips.lerp(next.hips, share)
		now.yaw = lerpf(yaw, next.yaw, share)
		now.twist = lerpf(twist, next.twist, share)
		now.lean = lerpf(lean, next.lean, share)
		now.side = lerpf(side, next.side, share)
		now.grip = grip.lerp(next.grip, share)
		now.edge = edge.normalized().slerp(next.edge.normalized(), share)
		now.free = free.lerp(next.free, share)
		now.both = lerpf(both, next.both, share)
		now.feet = next.feet
		now.leap = next.leap

		return now


static func prepare(rig: Skeleton3D) -> void:
	if _moments.is_empty():
		EclipseTaps.write(_moments, rig)
		EclipseCharges.write(_moments, rig)


static func moments(blow: Blow) -> Array:
	return _moments[blow]


## The last moment it holds (s).
static func held_until(blow: Blow) -> float:
	return moments(blow)[-1].at


## The blow at that time (s), between its own moments.
static func now(blow: Blow, clock: float) -> Moment:
	var all: Array = moments(blow)

	for index in all.size() - 1:
		var next: Moment = all[index + 1]
		var from: Moment = all[index]

		if clock <= next.at:
			return from.to(
				next, eased(next.way, clampf((clock - from.at) / (next.at - from.at), 0.0, 1.0))
			)

	return all[-1]


static func eased(way: Way, share: float) -> float:
	match way:
		Way.GATHER:
			return 1.0 - pow(1.0 - share, 2.6)
		Way.THROW:
			return pow(share, 1.9)
		Way.SETTLE:
			return 1.0 - pow(1.0 - share, 3.4)

	return share


## hand: the grip, the way of the blade and the other hand, which is on the grip too if left out.
static func at(
	when: float, way: Way, hips: Vector3, body: Vector4, hand: Array[Vector3], feet: Array[Vector4]
) -> Moment:
	var moment: Moment = Moment.new()

	moment.at = when
	moment.way = way
	moment.hips = hips
	moment.yaw = body.x
	moment.twist = body.y
	moment.lean = body.z
	moment.side = body.w
	moment.grip = hand[0]
	moment.edge = hand[1].normalized()
	moment.free = hand[2] if hand.size() > 2 else Vector3(0.4, -0.3, 0.1)
	moment.both = float(hand.size() < 3)
	moment.feet = feet

	return moment


## The coil drawn on from there until TIGHT: turned further, bent further, the sword farther back.
static func tight(moment: Moment, hips: Vector3, lean: float, pull: Vector3) -> Moment:
	var last: Moment = later(moment, TIGHT)

	last.way = Way.CREEP
	last.hips += hips
	last.lean += lean
	last.yaw *= 1.16
	last.twist *= 1.22
	last.grip += pull

	return last


## The same moment at another time.
static func later(moment: Moment, when: float) -> Moment:
	var copy: Moment = moment.to(moment, 0.0)

	copy.at = when
	copy.way = Way.GATHER

	return copy
