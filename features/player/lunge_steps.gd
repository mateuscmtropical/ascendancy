class_name LungeSteps
extends RefCounted
## The steps of a blow struck from where he stands, whose body lunges at the enemy (BlowStep): the
## back foot gathers as the blow starts, then the front one goes out and lands with the blade, each
## of them where the body will be by then. One at a time, so nothing hops; the feet the clip lifts
## by itself (SwordFlow) are the clip's, and one left out of reach drags on its toes (Footwork).
## Numbers of Claude, the owner did not choose them.

## The back foot gathers in this part of the way to the strike; the front one has the rest.
const GATHER_SHARE: float = 0.4
## No step takes longer than this (s), nor less than the other.
const LONGEST: float = 0.2
const SHORTEST: float = 0.06
## A foot that the strike would find nearer than this (m) to its place stays: front and back.
const FRONT_NEAR: float = 0.06
const BACK_NEAR: float = 0.14

var is_on: bool = false
## What the body still has to go until the strike (m, in the world), and how long (s) that is from
## now and from the start of the blow.
var ahead: Vector3 = Vector3.ZERO
var seconds: float = 0.0
var whole: float = 0.0
## The feet (0 left, 1 right) the clip lifts in this blow.
var own: Array = []


## How long (s) a step of that foot that starts now takes; 0, it stays. away: how far (m) from its
## place the strike would find it.
func step_of(side: int, is_front: bool, away: float) -> float:
	var left_to_gather: float = seconds - whole * (1.0 - GATHER_SHARE)

	if own.has(side) or away < (FRONT_NEAR if is_front else BACK_NEAR):
		return 0.0

	if not is_front:
		return clampf(left_to_gather, SHORTEST, LONGEST) if left_to_gather > 0.0 else 0.0

	return seconds if left_to_gather <= 0.0 and seconds > SHORTEST and seconds <= LONGEST else 0.0
