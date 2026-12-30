class_name ChargeLook
extends RefCounted
## What a starter spell shows and sounds like while it is held in the hand (ChargeSigns). Each spell
## builds its own (QuickSpell.charge_look).

## What circles the hand, its size (m) and how many of it at each level, from the first.
var mote: Mesh
var mote_size: float = 0.2
var motes: PackedInt32Array = []
## The wind closes round the body.
var gathers_wind: bool = false
## Grains drawn from the body to the hand (SpellDust); the lightning has its own.
var has_dust: bool = true
## A light in the hand and rings on the ground, in the colour of the level.
var has_light: bool = true
## Heard all the while, and at each level reached.
var hum: AudioStream
var level_sound: AudioStream
## How loud the hum is, from the first instant to the last level (dB), and how much its note rises.
var hum_db: Vector2 = Vector2(-26.0, -8.0)
var hum_pitch: Vector2 = Vector2(0.9, 1.3)
## A sound of its own for each level past the first, instead of the same one a fifth higher.
var level_sounds: Array[AudioStream] = []
var level_sounds_db: float = 0.0


func motes_at(level: int) -> int:
	return motes[clampi(level, 1, motes.size()) - 1] if not motes.is_empty() else 0
