class_name KnightSwordPost
extends Node3D
## The great sword of the forsworn knight away from him (owner, 2027-01-01: "Ele levanta do trono,
## finca a espada grande no chão e vai andando. Ai na segunda fase ele chama a espada e ela vai
## sozinha pra mão dele. Não reto e direto, tem que ter efeito e movimento"): he drives it into the
## floor before his throne and it stays there, smouldering blue, for the whole first phase. Called,
## it shakes, tears itself out of the stone, comes down the hall end over end, trailing its fire,
## goes round him and slams into his open hand. It goes by the clips he plays (KnightModel), so it
## is never late for the hand, wherever the two are. Studied on the axe that comes back to Kratos
## (God of War). Drawing only. Numbers of Claude, the owner chose none.

## Something to be heard of it, by the names of KnightVoice.
signal cued(what: StringName)

const FLIGHT: AudioStream = preload("res://art/audio/knight/knight_flight.tres")
## Of the clip of the call (tools_src/knight_throne.py), in seconds: from when it shakes, when it is
## out of the floor and when it is in his hand.
const SHAKES: float = 0.75
const RIPS: float = 34.0 / 30.0
const CAUGHT: float = 76.0 / 30.0
## He takes it up over his head and brings it down: the point is on the floor then.
const FALLS: float = 103.0 / 30.0
## How much of its fire burns on it while it waits, and how long it takes to come down to it.
const SMOULDER: float = 0.45
const COOLS: float = 2.2
## How far (rad) it is thrown about before it comes out, and how often (rad/s).
const SHAKE_TURN: float = 0.05
const SHAKE_RATE: float = 71.0
## Of its way: until here it only goes up, so high (m); and until there it comes to him, as near as
## this (m) and so high over where he stands. The rest of it is round him.
const LIFTS: float = 0.24
const LIFT: float = 2.1
const COMES: float = 0.68
const RING: float = 2.5
const RING_HEIGHT: float = 2.5
## It goes round him at least this far (rad), most of it at the end, and turns end over end so many
## times.
const LEAST_ROUND: float = 3.9
const ROUND_POWER: float = 2.3
const TURNS: float = 5.0
## Where it turns about, as a share of the way from its grip to its point.
const BALANCE: float = 0.33
## How wide (m) the floor breaks and burns where it goes in, where it comes out and under him as he
## has it.
const DRIVEN_SIZE: float = 6.5
const DRIVEN_PYRE: float = 3.4
const DRIVEN_CRATER: float = 0.95
const RIPPED_PYRE: float = 3.8
const CAUGHT_SIZE: float = 5.0
const DUST: float = 2.0
const SHAKE: float = 200.0
const TIE_WIDTH: float = 0.06
const TIE_SECONDS: float = 0.4
const PALM: int = 40
const PALM_SECONDS: float = 0.5
const FLIGHT_DB: float = 2.0
const FLIGHT_SIZE: float = 12.0

var _model: KnightModel
var _arms: KnightArms
## Its middle, from its grip.
var _middle: Vector3
var _tip: Vector3
## How it stood when it was called, and where its point was.
var _stood: Transform3D
var _is_up: bool = false
var _palm: KnightShards = KnightShards.embers(PALM, PALM_SECONDS, KnightPower.FIRE)
var _flight: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _crater: KnightCrater


func _init(model: KnightModel, arms: KnightArms, sword: Node3D) -> void:
	name = "KnightSwordPost"
	top_level = true
	_model = model
	_arms = arms
	_tip = (sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false) as Node3D).position
	_middle = _tip * BALANCE


func _ready() -> void:
	_palm.top_level = true
	_palm.emitting = false
	_palm.thrown(Vector3.UP, 180.0, Vector2(0.4, 1.9), -1.5, 1.0)
	_flight.stream = FLIGHT
	_flight.bus = CreatureVoice.BUS
	_flight.volume_db = FLIGHT_DB
	_flight.unit_size = FLIGHT_SIZE
	add_child(_palm)
	add_child(_flight)


## It is in the floor, where his hands have it now.
func drive_in() -> void:
	var spot: Vector3
	var ahead: Vector3 = _model.global_basis.z.normalized()

	_arms.leave_sword(self)
	_arms.smoulder = 1.0
	create_tween().tween_property(_arms, ^"smoulder", SMOULDER, COOLS).set_ease(Tween.EASE_IN)
	spot = _under()
	KnightImpact.strike(self, spot, ahead, DRIVEN_SIZE, KnightPower.FIRE)
	KnightPyre.burst(self, spot, ahead, DRIVEN_PYRE)
	KnightDust.raise(self, spot, DUST)
	_crater = KnightCrater.open(self, spot, DRIVEN_CRATER, INF)
	Destruction.shake_cameras(spot, SHAKE, self)
	cued.emit(&"plant")


## The moment `seconds` of the clip of the call; before it, where that clip was a frame ago.
func answer(before: float, seconds: float) -> void:
	var share: float = (seconds - RIPS) / (CAUGHT - RIPS)
	var hand: Transform3D = _arms.place_in_hand()

	_palm.global_position = hand.origin
	_palm.emitting = seconds > SHAKES and seconds < CAUGHT

	if KnightWake.passes(SHAKES, before, seconds):
		_stood = global_transform
		cued.emit(&"call")

	if share < 0.0:
		_shake(seconds)
	elif share < 1.0:
		if not _is_up:
			_rip(hand)

		_arms.smoulder = 1.0
		global_transform = _on_the_way(share, hand)


## It is in his hand, or he was stopped before it was.
func rest(is_caught: bool) -> void:
	_palm.emitting = false
	_flight.stop()
	_is_up = false
	_arms.is_loose = false

	if not is_caught:
		return

	var spot: Vector3 = _floor_under(_model.global_position)
	var impact: KnightImpact = KnightImpact.strike(
		self, spot, _model.global_basis.z, CAUGHT_SIZE, KnightPower.FIRE, 0.0
	)

	impact.shaft.hide()
	KnightDust.raise(self, spot, DUST)
	Destruction.shake_cameras(spot, SHAKE, self)
	cued.emit(&"catch")


## It strains at the stone, harder and harder.
func _shake(seconds: float) -> void:
	var pull: float = clampf((seconds - SHAKES) / (RIPS - SHAKES), 0.0, 1.0)

	if pull <= 0.0 or not _arms.is_sword_left():
		return

	var foot: Vector3 = _stood * _tip
	var turn: float = SHAKE_TURN * pull
	var shaken: Basis = Basis(Vector3.RIGHT, turn * sin(seconds * SHAKE_RATE))

	shaken *= Basis(Vector3.BACK, turn * sin(seconds * SHAKE_RATE * 1.37 + 1.0))
	_arms.smoulder = lerpf(SMOULDER, 1.0, pull)
	global_transform = Transform3D(shaken, foot) * Transform3D(Basis(), -foot) * _stood


func _rip(hand: Transform3D) -> void:
	_is_up = true

	if not _arms.is_sword_left():
		_arms.leave_sword(self)
		_stood = global_transform
	else:
		var spot: Vector3 = _under()

		global_transform = _stood
		KnightPyre.burst(self, spot, _model.global_basis.z, RIPPED_PYRE)
		KnightDust.raise(self, spot, DUST)
		KnightCrater.open(self, spot, DRIVEN_CRATER * 1.25)
		Destruction.shake_cameras(spot, SHAKE, self)

	if _crater != null:
		_crater.queue_free()
		_crater = null

	KnightBolt.strike(
		self, hand.origin, global_transform * _middle, TIE_WIDTH, TIE_SECONDS, KnightPower.BLUE
	)
	_arms.is_loose = true
	_flight.play()
	cued.emit(&"rip")


## Where it is when that share of its way is gone: up, then to him in a bow, then round him and
## into the hand, where it is exactly as he holds it.
func _on_the_way(share: float, hand: Transform3D) -> Transform3D:
	var way: float = clampf((share - LIFTS * 0.6) / (1.0 - LIFTS * 0.6), 0.0, 1.0)
	var hub: Vector3 = _model.global_position
	var from: Vector3 = _stood * _middle - hub
	var to: Vector3 = hand * _middle - hub
	var comes: float = smoothstep(0.0, COMES, way)
	var lands: float = smoothstep(COMES, 1.0, way)
	var start: float = atan2(from.x, from.z)
	var sweep: float = fposmod(atan2(to.x, to.z) - start, TAU)
	var far: float = lerpf(Vector2(from.x, from.z).length(), RING, comes)
	var spot: Vector3
	var spun: Quaternion = (
		hand.basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, -TAU * TURNS * (1.0 - way))
	)

	if sweep < LEAST_ROUND:
		sweep += TAU

	from.y += LIFT * ease(minf(share / LIFTS, 1.0), 0.45)
	far = lerpf(far, Vector2(to.x, to.z).length(), lands)
	start += sweep * way ** ROUND_POWER
	spot = Vector3(sin(start) * far, lerpf(from.y, RING_HEIGHT, comes), cos(start) * far)
	spot.y = lerpf(spot.y, to.y, lands)
	spun = _stood.basis.get_rotation_quaternion().slerp(spun, smoothstep(0.0, 0.4, way))

	var turned: Basis = Basis(spun).scaled_local(_stood.basis.get_scale())

	return Transform3D(turned, hub + spot - turned * _middle)


## The floor where its point is.
func _under() -> Vector3:
	return _floor_under(global_transform * _tip)


func _floor_under(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _model.global_position.y - _model.risen, spot.z)
