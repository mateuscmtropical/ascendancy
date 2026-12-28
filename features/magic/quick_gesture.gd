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


func _init(of_clip: StringName, strike: float, chain: float, whole: float) -> void:
	clip = of_clip
	strike_seconds = strike
	chain_seconds = chain
	seconds = whole
