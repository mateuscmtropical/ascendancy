class_name StepDust
extends Node3D
## A little dust where the hero's foot comes down in a run or a lunge, on earth and grass (as in
## Breath of the Wild: every step of the run raises some). Two bursts that take turns, never made
## again. Drawing only. Numbers of Claude, the owner did not choose them.

const PUFFS: int = 5
const PUFF_SECONDS: float = 0.5
const PUFF_SIZE: float = 0.34
## Slower than this (m/s) a step raises nothing.
const MIN_SPEED: float = 4.0
const DUSTY: Array[GroundSurface.Kind] = [GroundSurface.Kind.DIRT, GroundSurface.Kind.GRASS]

var _bursts: Array[CPUParticles3D] = []
var _next: int = 0
var _hero: CharacterBody3D
var _model: CharacterModel
var _feet: Footwork
var _probe: RayCast3D


func _ready() -> void:
	var footsteps: FootstepPlayer = get_parent().get_node_or_null(^"Footsteps") as FootstepPlayer

	name = &"StepDust"
	_hero = get_parent() as CharacterBody3D
	_model = _hero.get_node_or_null(^"CharacterModel") as CharacterModel
	_probe = _hero.get_node_or_null(^"Footsteps/GroundProbe") as RayCast3D

	for index in 2:
		_bursts.append(_burst())
		add_child(_bursts[index])

	if footsteps != null:
		footsteps.stepped.connect(func() -> void: raise_at(_hero.global_position))

	if _model != null:
		_model.body_built.connect(_bind_feet)
		_bind_feet()


func _bind_feet() -> void:
	if _model != null and _model._body != null and not is_instance_valid(_feet):
		_feet = HeroFeet.of(_model)
		_feet.landed.connect(raise_at)


## Dust at point (world), thrown behind the way of the run.
func raise_at(point: Vector3) -> void:
	var probe: RayCast3D = _probe
	var speed: Vector3 = Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)
	var burst: CPUParticles3D = _bursts[_next]

	if probe == null:
		probe = _hero.get_node_or_null(^"Footsteps/GroundProbe") as RayCast3D
		_probe = probe

	if speed.length() < MIN_SPEED or probe == null:
		return

	if not DUSTY.has(GroundSurface.of(probe.get_collider())):
		return

	_next = 1 - _next
	burst.global_position = Vector3(point.x, _hero.global_position.y + PUFF_SIZE * 0.2, point.z)
	burst.direction = (Vector3.UP * 0.7 - speed.normalized()).normalized()
	burst.restart()


## Poeira de pouso (mesmo de um pulo parado) em terra ou grama, pela velocidade de queda.
func land_at(point: Vector3, fall_speed: float) -> void:
	if fall_speed < 3.5 or _probe == null:
		return

	if not DUSTY.has(GroundSurface.of(_probe.get_collider())):
		return

	var burst: CPUParticles3D = _bursts[_next]

	_next = 1 - _next
	burst.global_position = Vector3(point.x, _hero.global_position.y + PUFF_SIZE * 0.16, point.z)
	burst.direction = Vector3.UP
	burst.restart()


## Poeira de freada / pivô de 180° jogada à frente do escorregão em terra ou grama.
func skid_at(point: Vector3, travel: Vector3) -> void:
	var flat: Vector3 = Vector3(travel.x, 0.0, travel.z)

	if flat.length() < MIN_SPEED or _probe == null:
		return

	if not DUSTY.has(GroundSurface.of(_probe.get_collider())):
		return

	var burst: CPUParticles3D = _bursts[_next]

	_next = 1 - _next
	burst.global_position = Vector3(point.x, _hero.global_position.y + PUFF_SIZE * 0.18, point.z)
	burst.direction = (Vector3.UP * 0.55 + flat.normalized()).normalized()
	burst.restart()


static func _burst() -> CPUParticles3D:
	var burst: CPUParticles3D = CPUParticles3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	var grows: Curve = Curve.new()
	var thins: Gradient = Gradient.new()

	mesh.size = Vector2.ONE * PUFF_SIZE
	grows.max_value = 1.6
	grows.add_point(Vector2(0.0, 0.5))
	grows.add_point(Vector2(1.0, 1.6))
	thins.set_color(0, Color(1.0, 1.0, 1.0, 0.7))
	thins.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	burst.top_level = true
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = PUFFS
	burst.lifetime = PUFF_SECONDS
	burst.local_coords = false
	burst.mesh = mesh
	burst.material_override = FallDust.look()
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.spread = 35.0
	burst.initial_velocity_min = 0.5
	burst.initial_velocity_max = 1.3
	burst.gravity = Vector3.UP * 0.2
	burst.damping_min = 1.0
	burst.damping_max = 2.0
	burst.angle_min = -180.0
	burst.angle_max = 180.0
	burst.scale_amount_curve = grows
	burst.color_ramp = thins

	return burst
