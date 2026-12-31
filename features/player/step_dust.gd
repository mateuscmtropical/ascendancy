class_name StepDust
extends Node3D
## A little dust where the hero's foot comes down in a run or a lunge, on earth and grass (as in
## Breath of the Wild: every step of the run raises some). Two bursts that take turns, never made
## again. Drawing only. Numbers of Claude, the owner did not choose them.

const PUFFS: int = 5
const PUFF_SECONDS: float = 0.5
const PUFF_SIZE: float = 0.34
const SKID_PUFFS: int = 60
const SKID_SECONDS: float = 0.6
## Metres over which its puffs thin where they meet the ground: born under the sole, over the length
## of the other dusts there was nothing of them to see.
const SKID_MELT: float = 0.12
## Slower than this (m/s) a step raises nothing.
const MIN_SPEED: float = 4.0
const DUSTY: Array[GroundSurface.Kind] = [GroundSurface.Kind.DIRT, GroundSurface.Kind.GRASS]

var _bursts: Array[CPUParticles3D] = []
## What a foot that skids drags out of the ground, for as long as it does.
var _trail: CPUParticles3D
var _footsteps: FootstepPlayer
var _was_scraping: bool = false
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

	_trail = _skid()
	add_child(_trail)
	_footsteps = footsteps

	if footsteps != null:
		footsteps.stepped.connect(func() -> void: raise_at(_hero.global_position))

	if _model != null:
		_model.body_built.connect(_bind_feet)
		_bind_feet()


func _bind_feet() -> void:
	if _model != null and _model._body != null and not is_instance_valid(_feet):
		_feet = HeroFeet.of(_model)
		_feet.landed.connect(raise_at)


## The front foot of a brake or of a turn back digs into the ground (MoveShift): a step is heard and
## the dust runs ahead of it.
func scrape(shift: MoveShift) -> void:
	var is_scraping: bool = shift.is_scraping() and _hero.is_on_floor()
	var is_new: bool = is_scraping and not _was_scraping
	var speed: Vector3 = Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)

	_was_scraping = is_scraping

	if is_new and _footsteps != null:
		_footsteps.step()

	if not is_scraping or not _is_dusty():
		_trail.emitting = false

		return

	var foot: Vector3 = shift.front_foot()

	_trail.global_position = Vector3(foot.x, _hero.global_position.y + PUFF_SIZE * 0.2, foot.z)
	_trail.direction = (speed.normalized() + Vector3.UP * 0.7).normalized()
	_trail.emitting = true


## Dust at point (world), thrown behind the way of the run.
func raise_at(point: Vector3) -> void:
	var speed: Vector3 = Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)
	var burst: CPUParticles3D = _bursts[_next]

	if speed.length() < MIN_SPEED or not _is_dusty():
		return

	_next = 1 - _next
	burst.global_position = Vector3(point.x, _hero.global_position.y + PUFF_SIZE * 0.2, point.z)
	burst.direction = (Vector3.UP * 0.7 - speed.normalized()).normalized()
	burst.restart()


func _is_dusty() -> bool:
	if _probe == null:
		_probe = _hero.get_node_or_null(^"Footsteps/GroundProbe") as RayCast3D

	return _probe != null and DUSTY.has(GroundSurface.of(_probe.get_collider()))


static func _skid() -> CPUParticles3D:
	var trail: CPUParticles3D = _burst()
	var look: StandardMaterial3D = FallDust.look().duplicate()

	# a puff not born yet, or already gone, has no size: without this the billboard gives it back the
	# whole one, black, under the foot
	look.billboard_keep_scale = true
	look.proximity_fade_distance = SKID_MELT
	trail.material_override = look
	trail.name = &"Skid"
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.amount = SKID_PUFFS
	trail.lifetime = SKID_SECONDS
	trail.spread = 50.0
	trail.initial_velocity_max = 2.4
	trail.scale_amount_min = 0.9
	trail.scale_amount_max = 1.7

	return trail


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
