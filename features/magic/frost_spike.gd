class_name FrostSpike
extends Node3D
## One tooth of ice of FrostSpell: waits its turn, breaks out of the ground, hurts and chills who
## stands there (strikes), stays a moment, cracks and goes back down, and leaves a patch of frost on
## the ground that thaws by itself. The cluster of crystals is one mesh made in code and shared by
## all; the cold air at its foot is a few puffs. The one in the middle of the crown freezes solid
## everybody round it (freezes); those of the ring only stand there.

const RISE_SECONDS: float = 0.09
const STAY_SECONDS: float = 0.9
const COOL_SECONDS: float = 0.35
const MELT_SECONDS: float = 0.35
const HEIGHT: float = 1.5
## Crystals of the cluster: lean (x, z), height share, radius (m).
const CRYSTALS: Array[Vector4] = [
	Vector4(0.0, 0.0, 1.0, 0.2),
	Vector4(0.5, 0.15, 0.62, 0.14),
	Vector4(-0.42, 0.3, 0.7, 0.15),
	Vector4(-0.1, -0.55, 0.52, 0.13),
	Vector4(0.25, 0.6, 0.42, 0.11),
	Vector4(0.85, -0.5, 0.36, 0.09),
	Vector4(-0.9, -0.25, 0.33, 0.085),
	Vector4(-0.55, 0.95, 0.28, 0.075),
	Vector4(0.6, 0.95, 0.24, 0.07),
]
const SIDES: int = 6
const SHOULDER: float = 0.68
const HIT_HEIGHT: float = 0.7
const MIST_PUFFS: int = 12
const MIST_COLOR: Color = Color(0.72, 0.88, 1.0, 0.36)
const PATCH_SIZE: float = 2.9
const PATCH_LIFT: float = 0.04
const PATCH_SECONDS: float = 3.2
const CROWN_BURST: float = 2.0
## The splinters of a tooth breaking out of the ground (SpellDust).
const RISE_DUST: float = 0.8
## How much a tooth of the crown leans over its middle (radians).
const LEAN: float = 0.42
const SHADER: Shader = preload("res://art/shaders/frost_ice.gdshader")
const PATCH_SHADER: Shader = preload("res://art/shaders/frost_patch.gdshader")
const BREAK: AudioStream = preload("res://art/audio/frost_break.tres")
const BREAK_DB: float = -9.0

static var _shared_mesh: ArrayMesh
static var _mist_material: StandardMaterial3D
static var _patch_mesh: QuadMesh

var spell: FrostSpell

var _way: Vector3 = Vector3.FORWARD
var _size: float = 1.0
var _color: Color = Color.WHITE
## The blow it gives: null, none.
var _impact: Impact
var _pace: float = 1.0
var _cold_seconds: float = 0.0
var _weight: CombatFeel.Weight = CombatFeel.Weight.SLASH
var _is_crown: bool = false
var _patch: MeshInstance3D = MeshInstance3D.new()
var _ice_turn: Basis = Basis.IDENTITY
var _ice: MeshInstance3D = MeshInstance3D.new()
var _mist: CPUParticles3D


## lean: where its top goes, for the teeth of the crown; zero, straight up.
static func rise(
	from_spell: FrostSpell,
	spot: Vector3,
	way: Vector3,
	wait: float,
	size: float,
	lean: Vector3 = Vector3.ZERO
) -> FrostSpike:
	var spike: FrostSpike = _build()

	spike.spell = from_spell
	spike._way = way
	spike._size = size
	spike._color = from_spell.power.color
	spike._weight = from_spell.weight()
	spike.position = spot

	if not lean.is_zero_approx():
		spike._ice.basis = Basis(Vector3.UP.cross(lean).normalized(), LEAN)

	spike._ice.basis = spike._ice.basis * Basis(Vector3.UP, spot.x * 5.0 + spot.z * 3.0)
	spike._ice_turn = spike._ice.basis
	from_spell.get_tree().root.add_child(spike)
	spike._run(wait)

	return spike


## It hurts who it comes out under, once for the whole line, and chills them.
func strikes(numbers: QuickSpellNumbers, whole: Impact) -> FrostSpike:
	_impact = Impact.new(Vector3.ZERO, _way, numbers.radius, whole.energy)
	_impact.whole = whole
	_pace = numbers.chill_pace
	_cold_seconds = numbers.chill_seconds

	return self


## The middle of the crown: a blow of its own over all of it, and nobody in it moves for a while.
func freezes(numbers: QuickSpellNumbers) -> FrostSpike:
	_impact = Impact.new(Vector3.ZERO, _way, numbers.finale_radius, numbers.finale_energy)
	_pace = FrostSpell.FROZEN_PACE
	_cold_seconds = FrostSpell.FROZEN_SECONDS
	_weight = CombatFeel.Weight.HEAVY
	_is_crown = true

	return self


static func sample() -> FrostSpike:
	return _build()


static func _build() -> FrostSpike:
	var spike: FrostSpike = FrostSpike.new()

	spike._ice.mesh = _cluster()
	spike._mist = _cold_air()
	spike.add_child(spike._ice)
	spike.add_child(spike._mist)
	spike._patch.mesh = _patch_quad()
	spike._patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spike._patch.position.y = PATCH_LIFT
	spike.add_child(spike._patch)

	return spike


func live_caster() -> Node3D:
	return spell.caster() if is_instance_valid(spell) else null


## It hurt creature (BlowContact), on the frame of the contact.
func land_on(creature: Creature, impact: Impact, point: Vector3) -> void:
	if not is_instance_valid(spell):
		return

	QuickContact.land(spell, creature, (impact.direction + Vector3.UP).normalized(), _weight)
	SpellBurst.at(self, point, Vector3.UP, _color, _size, SpellDust.Kind.ICE)
	SpellTouch.play(FrostSpell.HIT, point, FrostSpell.HIT_DB, self)


func _run(wait: float) -> void:
	var motion: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	_ice.visible = false
	_patch.visible = false
	motion.tween_interval(maxf(wait, 0.001))
	motion.tween_callback(_break_out)
	motion.tween_method(_grow, 0.0, 1.0, RISE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	motion.tween_method(_cool, 1.0, 0.0, COOL_SECONDS)
	motion.tween_interval(STAY_SECONDS - COOL_SECONDS)
	motion.tween_callback(_crack)
	motion.tween_method(_melt, 0.0, 1.0, MELT_SECONDS)
	motion.tween_callback(_ice.hide)
	motion.tween_method(_thaw, 0.0, 1.0, PATCH_SECONDS)
	motion.tween_callback(queue_free)


func _break_out() -> void:
	_ice.visible = true
	_patch.visible = true
	_patch.scale = Vector3.ONE * _size
	_patch.set_instance_shader_parameter(&"seed", fposmod(global_position.x * 3.7, 1.0))
	_mist.restart()
	SpellDust.scatter(
		self,
		global_position + Vector3.UP * 0.3,
		Vector3.UP + _way * 0.4,
		_color,
		RISE_DUST * _size,
		SpellDust.Kind.ICE
	)

	if _is_crown:
		SpellBurst.strong(
			self, global_position + Vector3.UP, Vector3.UP, _color, CROWN_BURST, SpellDust.Kind.ICE
		)
		SpellTouch.play(FrostSpell.SLAM, global_position, FrostSpell.SLAM_DB, self, 1.25)

	if is_instance_valid(spell) and _impact != null:
		_strike()


func _strike() -> void:
	_impact.origin = global_position + Vector3.UP * HIT_HEIGHT
	_impact.is_spell = true
	Destruction.strike(_impact, self)

	for creature in SpellTouch.living_near(global_position, _impact.radius, get_tree()):
		SpellTouch.chill(creature, _pace, _cold_seconds)


func _grow(share: float) -> void:
	_ice.basis = _ice_turn.scaled_local(
		Vector3(lerpf(0.6, 1.0, share), maxf(share, 0.01), lerpf(0.6, 1.0, share)) * _size
	)
	_patch.set_instance_shader_parameter(&"grown", share)
	_ice.set_instance_shader_parameter(&"born", 1.0)


## The light it came out with goes back inside.
func _cool(share: float) -> void:
	_ice.set_instance_shader_parameter(&"born", share * share)


func _crack() -> void:
	SpellTouch.play(BREAK, global_position, BREAK_DB, self)
	SpellDust.scatter(
		self,
		global_position + Vector3.UP * 0.6 * _size,
		Vector3.UP,
		_color,
		0.75 * _size,
		SpellDust.Kind.ICE
	)


func _melt(share: float) -> void:
	_ice.position.y = -HEIGHT * _size * share * share
	_ice.set_instance_shader_parameter(&"melted", share)


## The frost it leaves on the ground goes.
func _thaw(share: float) -> void:
	_patch.set_instance_shader_parameter(&"melted", share)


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


static func _patch_quad() -> QuadMesh:
	if _patch_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()

		material.shader = PATCH_SHADER
		_patch_mesh = QuadMesh.new()
		_patch_mesh.size = Vector2.ONE * PATCH_SIZE
		_patch_mesh.orientation = PlaneMesh.FACE_Y
		_patch_mesh.material = material

	return _patch_mesh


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
