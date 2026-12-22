class_name ArmorSpells
extends Node3D
## O orbe da armadura maga: lento e aceso, voa reto até onde o herói estava ao soltar (dá para sair
## da frente, rolar ou erguer o escudo), estoura na primeira parede e acerta pelo grupo world_impact
## como a flecha do goblin (CreatureArrow). E o brilho da cura, na maga e em quem ela cura.

const SPEED: float = 13.0
const HIT_RADIUS: float = 0.9
const ORB_RADIUS: float = 0.17
const HAND_HEIGHT: float = 1.35
const CHEST_HEIGHT: float = 1.0
const COLOR: Color = Color(0.35, 0.62, 1.0)
const MEND_COLOR: Color = Color(0.4, 1.0, 0.7)
const GLOW: float = 4.0
const MEND_LIGHT: float = 2.5
const MEND_REACH: float = 4.0

static var _orb: SphereMesh

var caster: Node3D
var energy: float = 0.0
var target: Vector3


static func loose(from_caster: Creature, blow_energy: float) -> ArmorSpells:
	var orb: ArmorSpells = ArmorSpells.new()

	orb.caster = from_caster
	orb.energy = blow_energy
	orb.target = from_caster.prey.global_position + Vector3.UP * CHEST_HEIGHT
	orb.position = (
		from_caster.global_position + Vector3.UP * HAND_HEIGHT + from_caster.global_basis.z * 0.7
	)
	from_caster.get_parent().add_child(orb)

	return orb


## O brilho da cura em volta de quem conjura ou recebe, por seconds.
static func glow_on(creature: Creature, seconds: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fade: Tween

	light.light_color = MEND_COLOR
	light.omni_range = MEND_REACH
	light.light_energy = 0.0
	light.position = Vector3.UP * HAND_HEIGHT
	creature.add_child(light)
	fade = light.create_tween()
	fade.tween_property(light, "light_energy", MEND_LIGHT, seconds * 0.7)
	fade.tween_property(light, "light_energy", 0.0, seconds * 0.3)
	fade.tween_callback(light.queue_free)


func _ready() -> void:
	var shown: MeshInstance3D = MeshInstance3D.new()

	if _orb == null:
		var look: StandardMaterial3D = StandardMaterial3D.new()

		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.albedo_color = COLOR * GLOW
		_orb = SphereMesh.new()
		_orb.radius = ORB_RADIUS
		_orb.height = ORB_RADIUS * 2.0
		_orb.radial_segments = 12
		_orb.rings = 6
		_orb.material = look

	shown.mesh = _orb
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


func _physics_process(delta: float) -> void:
	var to_target: Vector3 = target - global_position
	var step: Vector3 = to_target.limit_length(SPEED * delta)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position, global_position + step, Destruction.WORLD_LAYER
	)

	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		queue_free()

		return

	global_position += step

	if to_target.length() <= SPEED * delta:
		_land(to_target.normalized())


func _land(direction: Vector3) -> void:
	if is_instance_valid(caster):
		Destruction.strike(Impact.new(target, direction, HIT_RADIUS, energy), caster)

	queue_free()
