class_name QuickGesture
extends RefCounted
## What the body does in one cast of a starter spell (QuickSpell.gesture), and when.

var clip: StringName
## From the press (or from letting go of a charge) to the spell leaving the hand.
var strike_seconds: float
## From the same moment to the next cast.
var chain_seconds: float
## The whole of it, with nothing after.
var seconds: float
## How far (m) the body steps into it: below 0, what the numbers of the spell say.
var step_metres: float = -1.0
## The share of the way to the strike from which it steps, all at once (0: from the press, fast and
## then slower).
var step_from: float = 0.0
## It steps no nearer than this (m) to who it is aimed at, middle to middle.
var keeps_off: float = 0.0


func _init(of_clip: StringName, strike: float, chain: float, whole: float) -> void:
	clip = of_clip
	strike_seconds = strike
	chain_seconds = chain
	seconds = whole


## How much of the step is behind him at that share of the way to the strike.
func strode(share: float) -> float:
	if step_from > 0.0:
		return smoothstep(step_from, 1.0, share)

	return 1.0 - (1.0 - share) * (1.0 - share)
