class_name BlackFire
extends Node3D
## What black fire sheds: tongues of it (black_flame.gdshader), embers of ash light and flecks of
## soot. They live in the world, not on the body, so that a step or a swing leaves them behind. What
## stays where it was lit burns whole too, from its root (black_hearth.gdshader). AURA
## comes off who holds the sword, BLADE off the sword, BURN off who was cut and GROUND is left on
## the floor.

enum Kind { AURA, BLADE, BURN, GROUND }

const FLAME: Shader = preload("res://art/shaders/black_flame.gdshader")
const EMBER: Shader = preload("res://art/shaders/black_ember.gdshader")
const HEARTH: Shader = preload("res://art/shaders/black_hearth.gdshader")
const NOISE: Texture2D = preload("res://art/vfx/black_fire_noise.tres")
## The fire itself, 48 frames that go round (black_flames.gdshaderinc).
const FIRE: TextureLayered = preload("res://art/vfx/flipbooks/black_fire.png")
## Of each kind: tongues and embers alive at once.
const COUNT: Array[Vector2i] = [Vector2i(1, 22), Vector2i(3, 16), Vector2i(12, 22), Vector2i(4, 10)]
## The rooted fire of the kinds that have one: how wide it is, how high it burns, how tall what
## burns is and how far behind its middle the fire stands (m).
const ROOTED: Dictionary[Kind, Vector4] = {
	Kind.BURN: Vector4(0.42, 0.85, 1.45, 0.22),
	Kind.GROUND: Vector4(0.62, 0.95, 0.0, 0.0),
}
## Of each kind: how tall a tongue is (m) and how long it lives (s).
const LICK: Array[Vector2] = [
	Vector2(0.32, 0.8), Vector2(0.24, 0.45), Vector2(0.62, 0.9), Vector2(0.7, 1.1)
]
## Of each kind: the ring it comes out of, radius outside and inside, height and its middle (m).
const RING: Array[Vector4] = [
	Vector4(0.4, 0.22, 1.25, 0.72),
	Vector4(0.05, 0.0, 1.02, 0.84),
	Vector4(0.34, 0.16, 1.35, 0.78),
	Vector4(0.4, 0.0, 0.04, 0.08)
]
## The aura stands this far behind him (m).
const BEHIND: float = 0.16
## The ash light of its few sparks, young and old, and of a burst on what stands around.
const HOT: Color = Color(2.6, 2.55, 2.9)
const LIGHT: Color = Color(0.74, 0.74, 0.9)
const DEEP: Color = Color(0.3, 0.3, 0.38)
const FLASH_ENERGY: float = 1.4
const FLASH_REACH: float = 7.0
const FLASH_SECONDS: float = 0.4

static var _tongue: Mesh
static var _cinder: Mesh
static var _rooted: Mesh
static var _drifts: Dictionary[Vector2i, ParticleProcessMaterial] = {}

var _parts: Array[GPUParticles3D] = []
var _hearth: MeshInstance3D


func _init(kind: Kind = Kind.AURA) -> void:
	_shape()

	for part in 2:
		var fire: GPUParticles3D = _emitter(part)

		fire.amount = COUNT[kind][part]
		fire.lifetime = LICK[kind].y * [1.0, 1.7][part]
		fire.process_material = _drift(kind, part)
		fire.position = Vector3(0.0, RING[kind].w, -BEHIND if kind == Kind.AURA else 0.0)
		fire.set_instance_shader_parameter(&"size", LICK[kind].x)
		_parts.append(fire)
		add_child(fire)

	if ROOTED.has(kind):
		_hearth = MeshInstance3D.new()
		_hearth.mesh = _rooted
		_hearth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The shader turns and lays the sheet.
		_hearth.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3.0, 3.5, 3.0))
		_hearth.set_instance_shader_parameter(&"shape", ROOTED[kind])
		add_child(_hearth)


## 0 puts it out; over 1 it burns higher.
func stoke(heat: float) -> void:
	for part in _parts:
		part.amount_ratio = clampf(heat, 0.05, 1.0)
		part.emitting = heat > 0.01
		part.set_instance_shader_parameter(&"heat", clampf(heat, 0.0, 2.0))

	if _hearth != null:
		_hearth.visible = heat > 0.01
		_hearth.set_instance_shader_parameter(&"heat", clampf(heat, 0.0, 2.0))


## Leaves its sparks alone: the flames are another's (BlackMantle).
func strip() -> void:
	_parts[0].hide()

	if _hearth != null:
		_hearth.queue_free()
		_hearth = null


## Its tongues go with who burns, and do not stay where he was.
func cling() -> void:
	_parts[0].local_coords = true


## Opens the window over a body standing at feet, for what burns between it and the eye.
func clear_of(feet: Vector3, share: float) -> void:
	for part in _parts:
		part.set_instance_shader_parameter(&"body", Vector4(feet.x, feet.y, feet.z, share))


## For a larger or a smaller body.
func resize(share: float) -> void:
	scale = Vector3.ONE * share

	for part in _parts:
		part.set_instance_shader_parameter(&"size", LICK[Kind.BURN].x * share)


## Comes off a longer edge, with as many more licks.
func spread_over(length: float, share: float) -> void:
	for index in _parts.size():
		var way: ParticleProcessMaterial = _parts[index].process_material.duplicate()

		way.emission_ring_height = length
		_parts[index].process_material = way
		_parts[index].position = Vector3.ZERO
		_parts[index].amount = ceili(_parts[index].amount * maxf(length * 0.7, 1.0))
		_parts[index].set_instance_shader_parameter(&"size", share)


## who: the body the window opens over, so that his own burst does not bury him.
static func burst(host: Node3D, point: Vector3, size: float, who: Node3D = null) -> void:
	var feet: Vector3 = who.global_position if who != null else Vector3.ZERO
	var body: Vector4 = Vector4(feet.x, feet.y, feet.z, float(who != null))

	_shape()

	for part in 2:
		var shower: GPUParticles3D = _emitter(part)
		var way: ParticleProcessMaterial = _drift(Kind.BLADE, part).duplicate()

		way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		way.emission_sphere_radius = 0.12 * size
		way.spread = 180.0
		way.initial_velocity_min = [0.8, 2.0][part] * size
		way.initial_velocity_max = [3.4, 6.0][part] * size
		way.damping_min = [5.0, 1.0][part]
		way.damping_max = [8.0, 3.0][part]
		way.gravity = Vector3.UP * [2.0, -3.0][part]
		shower.amount = roundi([9, 34][part] * size)
		shower.lifetime = [0.6, 0.9][part]
		shower.one_shot = true
		shower.explosiveness = 0.95
		shower.process_material = way
		shower.top_level = true
		shower.set_instance_shader_parameter(&"size", 0.36 * sqrt(size))
		shower.set_instance_shader_parameter(&"body", body)
		shower.finished.connect(shower.queue_free)
		host.add_child(shower)
		shower.global_position = point
		shower.restart()

	_flash(host, point, size)


static func _emitter(part: int) -> GPUParticles3D:
	var fire: GPUParticles3D = GPUParticles3D.new()

	fire.draw_pass_1 = [_tongue, _cinder][part]
	fire.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)

	return fire


## How one part of a kind moves: 0 the tongues, 1 the embers.
static func _drift(kind: Kind, part: int) -> ParticleProcessMaterial:
	var key: Vector2i = Vector2i(kind, part)
	var way: ParticleProcessMaterial

	if _drifts.has(key):
		return _drifts[key]

	way = ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	way.emission_ring_axis = Vector3.UP
	way.emission_ring_radius = RING[kind].x
	way.emission_ring_inner_radius = RING[kind].y
	way.emission_ring_height = RING[kind].z
	way.direction = Vector3.UP
	way.spread = [25.0, 35.0][part]
	way.initial_velocity_min = [0.05, 0.5][part]
	way.initial_velocity_max = [0.25, 1.4][part]
	# The fire climbs, whatever way the sword points.
	way.gravity = Vector3.UP * [0.5, 1.1][part]
	way.turbulence_enabled = true
	way.turbulence_noise_strength = [0.2, 1.1][part]
	way.turbulence_noise_scale = 2.4
	way.turbulence_influence_min = 0.04
	way.turbulence_influence_max = 0.14
	way.anim_offset_max = 1.0

	if part == 1:
		way.scale_min = 0.012
		way.scale_max = 0.024
		way.color_ramp = _cooling()
	else:
		way.scale_min = 0.6
		way.scale_max = 1.15

	_drifts[key] = way

	return way


static func _cooling() -> GradientTexture1D:
	var ramp: GradientTexture1D = GradientTexture1D.new()

	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
	ramp.gradient.colors = PackedColorArray([HOT, LIGHT, DEEP, Color(DEEP, 0.0)])
	ramp.use_hdr = true

	return ramp


static func _shape() -> void:
	if _tongue != null:
		return

	_tongue = _sheet(FLAME, 6, 0)
	_cinder = _sheet(EMBER, 0, 1)
	_rooted = _sheet(HEARTH, 0, 0)


static func _sheet(shader: Shader, bends: int, priority: int) -> Mesh:
	var sheet: PlaneMesh = PlaneMesh.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader
	look.render_priority = priority

	if shader != EMBER:
		look.set_shader_parameter(&"fire", FIRE)

	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2.ONE
	sheet.subdivide_depth = bends
	sheet.material = look

	return sheet


## The light of a burst on what stands around it.
static func _flash(host: Node3D, point: Vector3, size: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fade: Tween

	light.light_color = LIGHT
	light.light_energy = FLASH_ENERGY * size
	light.omni_range = FLASH_REACH
	light.top_level = true
	host.add_child(light)
	light.global_position = point
	fade = light.create_tween()
	(
		fade
		. tween_property(light, "light_energy", 0.0, FLASH_SECONDS)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	fade.tween_callback(light.queue_free)
