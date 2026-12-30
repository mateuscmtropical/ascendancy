class_name SpireVespers
extends Node3D
## Every evening, when the windows of the Spire are lit, its great bell tolls, and the wolves of the
## range of the Alpha answer one after the other from far off. Only for who is near enough to hear
## the bell. The howls are composed (tools_src/compose_wolf_howls.py). Numbers are Claude's.

signal tolled
signal answered

const HOWLS: Array[AudioStream] = [
	preload("res://art/audio/creatures/wolf_howl_far_1.wav"),
	preload("res://art/audio/creatures/wolf_howl_far_2.wav"),
	preload("res://art/audio/creatures/wolf_howl_far_3.wav"),
]
## Shares of the day (SkyClock: sunset is 0.5) at which it tolls.
const HOURS: Array[float] = [0.54, 0.75]
const STROKES: int = 3
const HEARD_FROM: float = 420.0
## From the last stroke to the first howl, and from one howl to the next.
const SILENCE: float = 2.5
const APART: Vector2 = Vector2(1.6, 3.4)
## The Alpha's range (x, z), and how far from who listens the howls sound, spread round that way.
const RANGE_AT: Vector2 = Vector2(-1700.0, -4080.0)
const AWAY: float = 150.0
const SPREAD: float = 0.5
const LOUD: float = 55.0

var _day_night: DayNightCycle
var _listener: Node3D
var _toll: Callable
var _last: float = -1.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## toll: (strokes) -> seconds the bell takes.
func _init(day_night: DayNightCycle, listener: Node3D, toll: Callable) -> void:
	name = "Vespers"
	_day_night = day_night
	_listener = listener
	_toll = toll
	_dice.seed = 23


func _process(_delta: float) -> void:
	if _day_night != null:
		pass_to(_day_night.time_of_day())


## The clock went from the last time seen to `now` (a jump of the clock tolls nothing).
func pass_to(now: float) -> void:
	var before: float = _last

	_last = now

	if before < 0.0 or now - before > 0.05:
		return

	for hour in HOURS:
		if before < hour and now >= hour and _is_heard():
			_ring()


func _is_heard() -> bool:
	return _listener.global_position.distance_to(global_position) < HEARD_FROM


func _ring() -> void:
	var answer: Tween = create_tween()

	tolled.emit()
	answer.tween_interval(float(_toll.call(STROKES)) + SILENCE)

	for howl in HOWLS:
		answer.tween_callback(_howl.bind(howl))
		answer.tween_interval(_dice.randf_range(APART.x, APART.y))

	answer.tween_callback(answered.emit)


func _howl(sound: AudioStream) -> void:
	var here: Vector3 = _listener.global_position
	var way: Vector2 = Vector2(here.x, here.z).direction_to(RANGE_AT).rotated(
		_dice.randf_range(-SPREAD, SPREAD)
	)
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = sound
	voice.pitch_scale = _dice.randf_range(0.94, 1.06)
	voice.unit_size = LOUD
	voice.max_distance = AWAY * 3.0
	voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	voice.finished.connect(voice.queue_free)
	voice.top_level = true
	add_child(voice)
	voice.global_position = here + Vector3(way.x, 0.15, way.y) * AWAY
	voice.play()
