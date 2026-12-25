class_name SporeCloud
extends Node3D
## A nuvem de esporos da Murkcap: fica onde nasceu, rala aos poucos e morde a vida de quem respira
## dentro dela, devagar, sem empurrar e sem matar. Fogo a queima: ela estoura de uma vez e fere
## todos em volta, a dona também. Referência: os cogumelos venenosos de Dark Souls. Números do
## Claude.

const SECONDS: float = 4.0
const RADIUS: float = 1.9
const BITE: float = 0.022
const BITE_EVERY: float = 0.5
const SPARES: float = 0.06
const HEIGHT: float = 2.0
const COLOR: Color = Color(0.95, 0.62, 0.22, 0.55)
const PUFFS: int = 22
const BURST_ENERGY: float = 46.0
## No escuro ela acende o ar de leve: enquanto morde, tem de se ver.
const GLIMMER: float = 0.3
const LIGHT: float = 1.1

static var _look: StandardMaterial3D

var prey: Node3D
var radius: float = RADIUS
## O fogo já a pegou: vai estourar.
var is_lit: bool = false

var _left: float = SECONDS
var _bite: float = BITE_EVERY


static func lay(author: Creature, spot: Vector3) -> SporeCloud:
	var cloud: SporeCloud = SporeCloud.new()

	cloud.prey = author.prey
	cloud.radius = RADIUS * author.size
	cloud.top_level = true
	cloud.position = spot
	author.get_parent().add_child(cloud)

	return cloud


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_child(_puffs())
	_shed_light()


func _physics_process(delta: float) -> void:
	_left -= delta
	_bite -= delta

	if _left <= 0.0:
		queue_free()
	elif _bite <= 0.0:
		_bite = BITE_EVERY
		_gnaw()


## O estouro de uma magia de fogo a acende.
func take_world_impact(impact: Impact, _context: Node3D) -> void:
	var reach: float = radius + maxf(impact.blast_radius, impact.radius)

	if impact.blast_radius <= 0.0 or is_lit:
		return

	if impact.origin.distance_to(global_position) <= reach:
		is_lit = true
		_blow_up.call_deferred()


func _blow_up() -> void:
	FallDust.burst(get_parent(), global_position, 1.8)
	Destruction.strike(
		Impact.new(global_position + Vector3.UP, Vector3.UP, radius, BURST_ENERGY), self
	)
	queue_free()


func holds(spot: Vector3) -> bool:
	var offset: Vector3 = spot - global_position

	return Vector2(offset.x, offset.z).length() < radius and absf(offset.y) < HEIGHT


func _gnaw() -> void:
	var combat: PlayerCombat

	if not is_instance_valid(prey) or not holds(prey.global_position):
		return

	combat = prey.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if combat != null and combat.vitals.share(Vitals.Pool.HEALTH) > SPARES:
		combat.vitals.take_damage(combat.vitals.maximum(Vitals.Pool.HEALTH) * BITE)


func _shed_light() -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fading: Tween = create_tween()

	light.light_color = Color(COLOR, 1.0)
	light.omni_range = radius * 2.0
	light.shadow_enabled = false
	light.position.y = 0.9
	light.light_energy = 0.0
	add_child(light)
	fading.tween_property(light, "light_energy", LIGHT, 0.3)
	fading.tween_interval(SECONDS - 0.9)
	fading.tween_property(light, "light_energy", 0.0, 0.6)


static func _spores() -> StandardMaterial3D:
	if _look == null:
		_look = FallDust.look().duplicate()
		_look.emission = Color(COLOR, 1.0) * GLIMMER

	return _look


func _puffs() -> CPUParticles3D:
	var puffs: CPUParticles3D = CPUParticles3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	var life: Curve = Curve.new()
	var thin: Gradient = Gradient.new()

	life.add_point(Vector2(0.0, 0.35))
	life.add_point(Vector2(0.25, 1.0))
	life.add_point(Vector2(1.0, 0.9))
	thin.set_color(0, Color(COLOR, 0.0))
	thin.set_color(1, Color(COLOR, 0.0))
	thin.add_point(0.12, COLOR)
	thin.add_point(0.88, Color(COLOR, COLOR.a * 0.8))
	mesh.size = Vector2.ONE * radius * 1.1
	puffs.mesh = mesh
	puffs.material_override = _spores()
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.amount = PUFFS
	puffs.lifetime = SECONDS
	puffs.one_shot = true
	puffs.explosiveness = 0.92
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = radius * 0.6
	puffs.position.y = 0.7
	puffs.direction = Vector3.UP
	puffs.spread = 180.0
	puffs.initial_velocity_max = 0.5
	puffs.gravity = Vector3.UP * 0.05
	puffs.angle_min = -180.0
	puffs.angle_max = 180.0
	puffs.angular_velocity_min = -14.0
	puffs.angular_velocity_max = 14.0
	puffs.scale_amount_curve = life
	puffs.color_ramp = thin
	puffs.emitting = true

	return puffs
