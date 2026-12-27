class_name VoltStorm
extends Node3D
## What goes on after the thunderbolt of the last level of Volt Snap: thin bolts come down round it
## one after the other, a wave of light runs out along the ground, and the ground goes on crackling
## with short arcs, fewer and smaller, until it dies out. Look only: the spell already hurt.

## The thin bolts: how many, how far (m) and how far apart (s).
const SIDE_BOLTS: int = 6
const SIDE_METRES: Vector2 = Vector2(0.9, 2.6)
const SIDE_SECONDS: float = 0.045
const SIDE_SIZE: float = 0.95
## The arcs on the ground: how many, for how long (s), how long each one is (m) and its size.
const CRACKLES: int = 16
const CRACKLE_SECONDS: float = 1.3
const CRACKLE_METRES: float = 1.3
const CRACKLE_SIZE: float = 0.7
const LIFT: float = 0.12

var _height: float = 10.0
var _radius: float = 3.0
var _seconds: float = 0.0
var _bolts: int = 0
var _crackles: int = 0


static func break_out(host: Node, ground: Vector3, height: float, radius: float) -> void:
	var storm: VoltStorm = VoltStorm.new()

	storm._height = height
	storm._radius = radius
	storm.position = ground
	host.get_tree().root.add_child(storm)
	VoltField.wave(storm, ground, radius)


func _process(delta: float) -> void:
	_seconds += delta

	while _bolts < SIDE_BOLTS and _seconds >= (_bolts + 1) * SIDE_SECONDS:
		_drop_bolt(_bolts)
		_bolts += 1

	# The gaps between the arcs open as it dies out.
	while (
		_crackles < CRACKLES
		and _seconds >= CRACKLE_SECONDS * pow(float(_crackles + 1) / CRACKLES, 1.5)
	):
		_crackle(float(_crackles) / CRACKLES)
		_crackles += 1

	if _crackles >= CRACKLES and _bolts >= SIDE_BOLTS:
		set_process(false)
		get_tree().create_timer(VoltField.WAVE_SECONDS, false).timeout.connect(queue_free)


func _drop_bolt(index: int) -> void:
	var away: float = lerpf(SIDE_METRES.x, SIDE_METRES.y, fposmod(index * 0.618, 1.0))
	var out: Vector3 = Vector3(away, 0.0, 0.0).rotated(Vector3.UP, index * 2.4)
	var foot: Vector3 = global_position + out

	VoltArc.flash(self, foot + Vector3.UP * _height - out * 0.6, foot, true, SIDE_SIZE, 3)


func _crackle(share: float) -> void:
	var from: Vector3 = _spot_near(global_position, _radius)

	VoltArc.flash(
		self, from, _spot_near(from, CRACKLE_METRES), false, CRACKLE_SIZE * (1.0 - 0.6 * share), 3
	)


func _spot_near(middle: Vector3, radius: float) -> Vector3:
	var out: Vector3 = Vector3(radius * sqrt(randf()), 0.0, 0.0).rotated(Vector3.UP, randf() * TAU)

	return Vector3(middle.x, global_position.y + LIFT, middle.z) + out
