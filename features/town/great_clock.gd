class_name GreatClock
extends Node3D
## The clock of the Great Glasshouse: four faces that tell the hour of the game's day, a train of
## brass wheels and a pendulum of nine metres down the well of the stair, and a bell that strikes
## every STRIKE_HOURS hours. The sun rises at six. Numbers are Claude's, the owner chose none.

signal struck(hour: int)

const BELL_MODELS: String = "res://art/spirewick/%s.gltf"
const VOICE: AudioStream = preload("res://art/audio/church_bell.wav")
const SUNRISE_HOUR: float = 6.0
const HOURS: float = 24.0
const FACES: int = 4
## From the axis of the tower to the plane of the hands.
const FACE_OUT: float = 4.24
const PENDULUM_DROP: float = 1.5
const PENDULUM_SECONDS: float = 6.0
const PENDULUM_SWING: float = 7.0
## Where each wheel hangs from the clock's middle, its size and turns per minute.
const WHEELS: Array[Array] = [
	[Vector3(0.0, 0.0, 0.0), 1.25, 1.0],
	[Vector3(1.35, 1.35, 0.0), 0.7, -1.8],
	[Vector3(-1.2, 1.2, 0.2), 0.5, -2.5],
	[Vector3(0.35, 2.2, 0.2), 0.42, 3.0],
]
const WORKS_SEEN: float = 60.0
const STRIKE_HOURS: int = 3
const STROKES: int = 3
const STROKE_SECONDS: float = 2.6
const HEARD_TO: float = 320.0

var bell: Node3D
var pendulum: Node3D

var _day_night: DayNightCycle
var _hour_hands: Array[Node3D] = []
var _minute_hands: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _last_hour: int = -1
var _seconds: float = 0.0


func _init(day_night: DayNightCycle) -> void:
	name = "GreatClock"
	_day_night = day_night
	position = GlasshouseSite.spots_of("clock_tower", "clock")[0]

	for face in FACES:
		var facing: Node3D = Node3D.new()

		facing.name = "Face%d" % face
		facing.rotation.y = TAU * face / FACES
		add_child(facing)
		_hour_hands.append(_raise("clock_hour", facing, Vector3(0.0, 0.0, FACE_OUT)))
		_minute_hands.append(_raise("clock_minute", facing, Vector3(0.0, 0.0, FACE_OUT + 0.08)))

	for wheel in WHEELS:
		var turned: Node3D = _raise("clock_gear", self, wheel[0], WORKS_SEEN)

		turned.scale = Vector3.ONE * wheel[1]
		_wheels.append(turned)

	pendulum = _raise("clock_pendulum", self, Vector3.DOWN * PENDULUM_DROP, WORKS_SEEN)
	_hang_bell()
	set_hands(hour_of(day_night))


func _process(delta: float) -> void:
	var hour: float = hour_of(_day_night)

	_seconds += delta
	set_hands(hour)
	pendulum.rotation_degrees.z = PENDULUM_SWING * sin(TAU * _seconds / PENDULUM_SECONDS)

	for index in _wheels.size():
		_wheels[index].rotation.z = TAU * _seconds / 60.0 * float(WHEELS[index][2])

	if floori(hour) == _last_hour:
		return

	if _last_hour >= 0 and floori(hour) % STRIKE_HOURS == 0:
		_strike(floori(hour))

	_last_hour = floori(hour)


## Hour of the game's day, 0 to 24.
static func hour_of(day_night: DayNightCycle) -> float:
	var share: float = 0.25 if day_night == null else day_night.time_of_day()

	return fposmod(SUNRISE_HOUR + share * HOURS, HOURS)


func set_hands(hour: float) -> void:
	for hand in _hour_hands:
		hand.rotation.z = -TAU * hour / 12.0

	for hand in _minute_hands:
		hand.rotation.z = -TAU * fposmod(hour, 1.0)


func _raise(piece: String, parent: Node3D, at: Vector3, seen_to: float = 0.0) -> Node3D:
	var built: Node3D = BuiltPiece.raise(GreatGlasshouse.MODELS, piece, false, seen_to)

	built.position = at
	parent.add_child(built)

	return built


func _hang_bell() -> void:
	bell = BuiltPiece.raise(BELL_MODELS, "bell")
	bell.name = "Bell"
	bell.position = GlasshouseSite.spots_of("clock_tower", "bell")[0] - position
	_voice.stream = VOICE
	_voice.pitch_scale = 0.94
	_voice.max_distance = HEARD_TO
	_voice.unit_size = 30.0
	_voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	bell.add_child(_voice)
	add_child(bell)


func _strike(hour: int) -> void:
	var peal: Tween = create_tween()

	struck.emit(hour)

	for stroke in STROKES:
		peal.tween_callback(_voice.play)
		peal.tween_property(bell, ^"rotation_degrees:x", 16.0, STROKE_SECONDS * 0.25)
		peal.tween_property(bell, ^"rotation_degrees:x", -16.0, STROKE_SECONDS * 0.5)
		peal.tween_property(bell, ^"rotation_degrees:x", 0.0, STROKE_SECONDS * 0.25)
