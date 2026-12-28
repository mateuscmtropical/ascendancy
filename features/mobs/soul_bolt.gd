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

var tint: Color

var _arrow: CreatureArrow
var _star: MeshInstance3D
var _nose: Node3D = Node3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _winder: Node3D = Node3D.new()
var _seconds: float = 0.0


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

	for trail: CPUParticles3D in _winder.get_children():
		trail.emitting = false

	if not get_parent().get_parent() is BoneAttachment3D:
		ShotContact.bloom(
			_arrow.get_parent(), tip, global_basis.z, tint, WALL_SIZE, ShotBloom.Kind.HARD
		)

	fade.tween_property(_light, "light_energy", 0.0, FADE_SECONDS)
	fade.tween_callback(_light.hide)
