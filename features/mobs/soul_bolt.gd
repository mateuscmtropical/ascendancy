class_name SoulBolt
extends Node3D
## O fogo frio em volta do virote da arqueira viva (CreatureArrow): uma estrela na ponta, uma cauda
## larga por fora da fina, dois fios de brasas que se enrolam atrás e a luz que corre pelo chão e
## pelas paredes. Onde o virote para fora do herói, estala (ShotContact); nele, quem estala é o
## próprio virote. Só desenho. Números do Claude, dono não escolheu.

const SHAFT_WIDTH: float = 0.03
## [força, largura] de cada cauda; elas saem da ponta, e não do meio da haste.
const TAILS: Array[Vector2] = [Vector2(0.8, 0.055), Vector2(0.28, 0.17)]
const STAR_METRES: float = 0.85
const STAR_RAYS: float = 0.6
const STAR_TURN: float = 7.0
const LIGHT: float = 2.6
const LIGHT_REACH: float = 5.0
const GRAINS: int = 40
const GRAIN_SECONDS: float = 0.55
const GRAIN_METRES: float = 0.075
const RING: float = 0.13
const SPIN: float = 26.0
const WALL_SIZE: float = 0.55
const FADE_SECONDS: float = 0.18
const FLIGHT_SOUND: AudioStream = preload("res://art/audio/bolt_flight.wav")
const FLIGHT_CHANNEL: StringName = &"bolt_flight"
const FLIGHT_BUDGET_GAP: float = 0.08
const FLIGHT_DB: float = -9.0
const FLIGHT_UNIT_SIZE: float = 3.5
const FLIGHT_MAX_DISTANCE: float = 26.0

var tint: Color

var _arrow: CreatureArrow
var _star: MeshInstance3D
var _nose: Node3D = Node3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _winder: Node3D = Node3D.new()
var _seconds: float = 0.0
var _flight: AudioStreamPlayer3D


static func dress(arrow: CreatureArrow, color: Color) -> SoulBolt:
	var bolt: SoulBolt = SoulBolt.new()

	bolt.tint = color
	bolt._arrow = arrow
	arrow.tint = color
	arrow.streak_with(ShotStreak.new(Color(color, TAILS[0].x), SHAFT_WIDTH))
	arrow.add_child(bolt)

	return bolt


func _ready() -> void:
	_star = ShotBloom.flare(tint, STAR_METRES, STAR_RAYS)
	_nose.position = Vector3.BACK * CreatureArrow.HALF
	add_child(_nose)
	_nose.add_child(_star)

	for tail in TAILS:
		_nose.add_child(ShotStreak.new(Color(tint, tail.x), tail.y))

	_light.light_color = tint
	_light.light_energy = LIGHT
	_light.omni_range = LIGHT_REACH
	_light.shadow_enabled = false
	add_child(_light)
	add_child(_winder)

	for side: float in [-1.0, 1.0]:
		var trail: CPUParticles3D = ShotBloom.motes(tint, GRAINS, GRAIN_SECONDS, GRAIN_METRES)

		trail.one_shot = false
		trail.explosiveness = 0.0
		trail.position = Vector3.RIGHT * RING * side
		trail.spread = 180.0
		trail.initial_velocity_min = 0.1
		trail.initial_velocity_max = 0.7
		trail.gravity = Vector3.UP * 0.4
		_winder.add_child(trail)

	_start_flight()


func _start_flight() -> void:
	if not VoiceBudget.claim(FLIGHT_CHANNEL, FLIGHT_BUDGET_GAP):
		return

	_flight = AudioStreamPlayer3D.new()
	_flight.name = &"FlightSound"
	_flight.stream = (
		preload("res://art/audio/keep/bolt.tres")
		if _arrow != null and _arrow.from_keep
		else FLIGHT_SOUND
	)
	_flight.bus = Destruction.SOUND_BUS
	_flight.volume_db = FLIGHT_DB
	_flight.unit_size = FLIGHT_UNIT_SIZE
	_flight.max_distance = FLIGHT_MAX_DISTANCE
	_flight.autoplay = true
	add_child(_flight)


func _process(delta: float) -> void:
	_seconds += delta
	_winder.rotation.z = _seconds * SPIN
	_star.set_instance_shader_parameter(&"turn", _seconds * STAR_TURN)

	if not _arrow.is_physics_processing():
		_stop()


## O virote parou: a cauda e a estrela somem, as brasas ficam no ar e morrem sozinhas.
func _stop() -> void:
	var fade: Tween = create_tween()
	var tip: Vector3 = _nose.global_position

	set_process(false)
	_nose.queue_free()

	if is_instance_valid(_flight):
		_flight.stop()
		_flight.queue_free()
		_flight = null

	for trail: CPUParticles3D in _winder.get_children():
		trail.emitting = false

	if not get_parent().get_parent() is BoneAttachment3D:
		ShotContact.bloom(
			_arrow.get_parent(), tip, global_basis.z, tint, WALL_SIZE, ShotBloom.Kind.HARD
		)

	fade.tween_property(_light, "light_energy", 0.0, FADE_SECONDS)
	fade.tween_callback(_light.hide)
