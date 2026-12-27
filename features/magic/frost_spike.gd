class_name FrostSpike
extends Node3D
## One tooth of ice of FrostSpell: waits its turn, breaks out of the ground, hurts and chills who
## stands there, stays a moment and cracks back down. The cluster of crystals is one mesh made in
## code and shared by all; the cold air at its foot is a few puffs.

const RISE_SECONDS: float = 0.09
const STAY_SECONDS: float = 0.9
const MELT_SECONDS: float = 0.35
const LIFE_AFTER: float = 0.6
const HEIGHT: float = 1.5
## Crystals of the cluster: lean (x, z), height share, radius (m).
const CRYSTALS: Array[Vector4] = [
	Vector4(0.0, 0.0, 1.0, 0.2),
	Vector4(0.5, 0.15, 0.62, 0.14),
	Vector4(-0.42, 0.3, 0.7, 0.15),
	Vector4(-0.1, -0.55, 0.52, 0.13),
	Vector4(0.25, 0.6, 0.42, 0.11),
]
const SIDES: int = 6
const SHOULDER: float = 0.68
const HIT_HEIGHT: float = 0.7
const MIST_PUFFS: int = 7
const MIST_COLOR: Color = Color(0.72, 0.88, 1.0, 0.4)
const SHADER: Shader = preload("res://art/shaders/frost_ice.gdshader")
const BREAK: AudioStream = preload("res://art/audio/frost_break.tres")
const BREAK_DB: float = -14.0

static var _shared_mesh: ArrayMesh
static var _mist_material: StandardMaterial3D

var spell: FrostSpell

var _way: Vector3 = Vector3.FORWARD
var _whole: Impact
var _ice: MeshInstance3D = MeshInstance3D.new()
var _mist: CPUParticles3D


static func rise(
	from_spell: FrostSpell, spot: Vector3, way: Vector3, wait: float, whole: Impact
) -> FrostSpike:
	var spike: FrostSpike = _build()

	spike.spell = from_spell
	spike._way = way
	spike._whole = whole
	spike.position = spot
	spike.rotation.y = spot.x * 5.0 + spot.z * 3.0
	from_spell.get_tree().root.add_child(spike)
	spike._run(wait)

	return spike


static func sample() -> FrostSpike:
	return _build()


static func _build() -> FrostSpike:
	var spike: FrostSpike = FrostSpike.new()

	spike._ice.mesh = _cluster()
	spike._mist = _cold_air()
	spike.add_child(spike._ice)
	spike.add_child(spike._mist)

	return spike


func live_caster() -> Node3D:
	return spell.caster() if is_instance_valid(spell) else null


func _run(wait: float) -> void:
	var motion: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	_ice.visible = false
	motion.tween_interval(maxf(wait, 0.001))
	motion.tween_callback(_break_out)
	motion.tween_method(_grow, 0.0, 1.0, RISE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	motion.tween_interval(STAY_SECONDS)
	motion.tween_callback(_crack)
	motion.tween_method(_melt, 0.0, 1.0, MELT_SECONDS)
	motion.tween_callback(_ice.hide)
	motion.tween_interval(LIFE_AFTER)
	motion.tween_callback(queue_free)


func _break_out() -> void:
	_ice.visible = true
	_mist.restart()

	if not is_instance_valid(spell):
		return

	var numbers: QuickSpellNumbers = spell.numbers
	var origin: Vector3 = global_position + Vector3.UP * HIT_HEIGHT
	var impact: Impact = Impact.new(origin, _way, numbers.radius, numbers.energy)

	impact.is_spell = true
	impact.whole = _whole
	Destruction.strike(impact, self)

	for creature in SpellTouch.living_near(global_position, numbers.radius, get_tree()):
		SpellTouch.chill(creature, numbers.chill_pace, numbers.chill_seconds)


func _grow(share: float) -> void:
	_ice.scale = Vector3(lerpf(0.6, 1.0, share), maxf(share, 0.01), lerpf(0.6, 1.0, share))


func _crack() -> void:
	SpellTouch.play(BREAK, global_position, BREAK_DB, self)


func _melt(share: float) -> void:
	_ice.position.y = -HEIGHT * share * share
	_ice.set_instance_shader_parameter(&"melted", share)


## Six-sided crystals with a pointed top, each leaning its own way; hard normals, so the light
## breaks on the faces.
static func _cluster() -> ArrayMesh:
	if _shared_mesh != null:
		return _shared_mesh

	var tool: SurfaceTool = SurfaceTool.new()
	var material: ShaderMaterial = ShaderMaterial.new()

	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for face in CRYSTALS.size() * SIDES:
		@warning_ignore("integer_division")
		_add_face(tool, CRYSTALS[face / SIDES], face % SIDES)

	material.shader = SHADER
	tool.set_material(material)
	_shared_mesh = tool.commit()

	return _shared_mesh


static func _add_face(tool: SurfaceTool, crystal: Vector4, side: int) -> void:
	var top: Vector3 = Vector3(crystal.x, 1.0, crystal.y).normalized() * HEIGHT * crystal.z
	var foot: Vector3 = Vector3(crystal.x, 0.0, crystal.y) * 0.35 - Vector3.UP * 0.15
	var here: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * side / SIDES) * crystal.w
	var next: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (side + 1) / SIDES) * crystal.w
	var shoulder: Vector3 = foot.lerp(foot + top, SHOULDER)
	var tip: Vector3 = foot + top
	var ring: Array[Vector3] = [
		foot + here, foot + next, shoulder + here * 0.8, shoulder + next * 0.8
	]

	_add_triangle(tool, [ring[0], ring[2], ring[1]])
	_add_triangle(tool, [ring[1], ring[2], ring[3]])
	_add_triangle(tool, [ring[2], tip, ring[3]])


static func _add_triangle(tool: SurfaceTool, corners: Array[Vector3]) -> void:
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()

	for corner in corners:
		tool.set_normal(normal)
		tool.set_uv(Vector2(0.0, corner.y / HEIGHT))
		tool.add_vertex(corner)


static func _cold_air() -> CPUParticles3D:
	var air: CPUParticles3D = CPUParticles3D.new()
	var puff: QuadMesh = QuadMesh.new()

	if _mist_material == null:
		_mist_material = StandardMaterial3D.new()
		_mist_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mist_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mist_material.vertex_color_use_as_albedo = true
		_mist_material.proximity_fade_enabled = true
		_mist_material.proximity_fade_distance = 0.4
		_mist_material.albedo_texture = _soft_spot()

	puff.material = _mist_material
	air.mesh = puff
	air.emitting = false
	air.one_shot = true
	air.explosiveness = 0.9
	air.amount = MIST_PUFFS
	air.lifetime = 0.8
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	air.emission_sphere_radius = 0.35
	air.direction = Vector3.UP
	air.spread = 75.0
	air.initial_velocity_min = 0.6
	air.initial_velocity_max = 1.5
	air.damping_min = 1.5
	air.damping_max = 2.5
	air.gravity = Vector3(0.0, 0.25, 0.0)
	air.scale_amount_min = 0.5
	air.scale_amount_max = 1.0
	air.color = MIST_COLOR
	air.color_ramp = _thinning()

	return air


static func _thinning() -> Gradient:
	var ramp: Gradient = Gradient.new()

	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))

	return ramp


static func _soft_spot() -> GradientTexture2D:
	var spot: GradientTexture2D = GradientTexture2D.new()

	spot.gradient = _thinning()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	spot.width = 64
	spot.height = 64

	return spot
