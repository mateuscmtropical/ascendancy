class_name SpiritBow
extends Node3D
## What is seen of the bow of BowSpell: a carved bow of bronze and the lightning that bursts out of
## it (BowShape), a string of light that follows the hand, the arrow on it while it is drawn and
## the seals the arrow will go through, one more each level. It is never still: bolts jump along
## it (BowSparks), grains fall off it, it beats, and it lights who holds it and the ground. The
## charge draws light to the point of the arrow and makes all of it taller. +Y is up the bow and
## -Z is where it shoots. Look only, numbers of Claude.

const SHADER: Shader = preload("res://art/shaders/spirit_bow.gdshader")
const AURA: Shader = preload("res://art/shaders/bow_aura.gdshader")
const SIGIL: Shader = preload("res://art/shaders/bow_sigil.gdshader")
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
## What the shader does to the tips of a drawn bow (bend_metres there).
const BEND_METRES: Vector2 = Vector2(0.24, 0.1)
const STRING_WIDE: float = 0.011
## How much taller it gets at each level past the first, and with the string drawn.
const LEVEL_GROWTH: float = 0.05
const PULL_GROWTH: float = 0.05
const SIGIL_FIRST: float = 0.62
const SIGIL_APART: float = 0.34
const SIGIL_METRES: Vector2 = Vector2(0.7, 0.36)
const SIGIL_POP_SECONDS: float = 0.22
const SIGIL_LEAVES_SECONDS: float = 0.3
## The light it throws: at rest, drawn, and what each level adds.
const LIGHT: Vector3 = Vector3(1.0, 2.0, 0.7)
const LIGHT_RANGE: float = 6.0
const MAX_SIGILS: int = 4
## The star at the point of a drawn arrow (m), from the first level to the last.
const POINT_STAR: Vector2 = Vector2(0.35, 0.95)
const GRAINS: int = 46
const STREAKS: int = 26

static var _crystal: ShaderMaterial
static var _bronze: StandardMaterial3D
static var _seal: QuadMesh
static var _line: BoxMesh

## 0 to 1: how much of it is made, how far the string is drawn, how much of it is undone.
var grown: float = 0.0
var pull: float = 0.0
var undone: float = 0.0
## 0 to 1: the mana is about to end and it flickers.
var faint: float = 0.0
## 0 to 1: how far the charge has gone, of all the levels there are.
var charge: float = 0.0

var _heat: float = 0.0
var _level: int = 0
var _seconds: float = 0.0
var _seal_ages: PackedFloat32Array = []
## Since the arrow went through the seals (s); INF, they wait for it.
var _seals_left: float = INF
var _limbs: MeshInstance3D = MeshInstance3D.new()
var _metal: MeshInstance3D = MeshInstance3D.new()
var _arrow: MeshInstance3D = MeshInstance3D.new()
var _heart: MeshInstance3D = MeshInstance3D.new()
var _star: MeshInstance3D = MeshInstance3D.new()
var _strings: Array[MeshInstance3D] = []
var _seals: Array[MeshInstance3D] = []
var _light: OmniLight3D = OmniLight3D.new()
var _sparks: BowSparks = BowSparks.new()
var _grains: CPUParticles3D
var _streaks: CPUParticles3D = CPUParticles3D.new()


func _init() -> void:
	_limbs.mesh = BowShape.energy()
	_limbs.material_override = crystal()
	_metal.mesh = BowShape.metal()
	_metal.material_override = _carved()
	_arrow.mesh = BowShape.arrow()
	_arrow.material_override = crystal()
	_heart.mesh = StarDart._star_quad()
	_star.mesh = StarDart._star_quad()
	_light.omni_range = LIGHT_RANGE

	for part: MeshInstance3D in [_limbs, _arrow, _heart, _star]:
		_add(part)

	add_child(_metal)
	add_child(_sparks)

	for side in 2:
		_strings.append(MeshInstance3D.new())
		_strings[side].mesh = _string()
		_add(_strings[side])

	for index in MAX_SIGILS:
		var seal: MeshInstance3D = MeshInstance3D.new()

		seal.mesh = sigil()
		seal.visible = false
		_seals.append(seal)
		_seal_ages.append(0.0)
		_add(seal)

	add_child(_light)
	_shed_light()


static func sample(color: Color) -> SpiritBow:
	var bow: SpiritBow = SpiritBow.new()

	bow.grown = 1.0
	bow.pull = 0.5
	bow.paint(color, 4)
	bow.ready.connect(bow.advance.bind(1.0))

	return bow


func paint(color: Color, level: int) -> void:
	_light.light_color = color

	if level > _level:
		_heat = 1.6

	for index in range(_level, mini(level, MAX_SIGILS)):
		_seal_ages[index] = 0.0

	_level = level

	for part: MeshInstance3D in [_limbs, _arrow, _heart, _star, _sparks]:
		part.set_instance_shader_parameter(&"tint", color)

	for seal in _seals:
		seal.set_instance_shader_parameter(&"tint", color)

	_grains.color = BowFlash.deep(color)
	_streaks.color = BowFlash.deep(color).lerp(Color.WHITE, 0.2)

	for string in _strings:
		(string.material_override as StandardMaterial3D).albedo_color = (
			color.lerp(Color.WHITE, 0.7) * 2.4
		)


## The arrow is gone: the string is back, and the seals it went through open and go out.
func loose() -> void:
	_seals_left = 0.0
	_heat = 2.2


## Nothing on the string: the seals go with it.
func rest() -> void:
	_level = 0
	_seals_left = INF
	charge = 0.0


## Where the arrow meets the string, in here.
func nock() -> Vector3:
	return Vector3(0.0, 0.0, BowShape.REST_METRES + pull * MagicArrow.DRAW_METRES)


## The point of the arrow, in the world.
func arrow_point() -> Vector3:
	return global_transform * (nock() + Vector3.FORWARD * BowShape.ARROW_METRES)


func advance(delta: float) -> void:
	var flicker: float = 1.0 - faint * (0.35 + 0.35 * signf(sin(_seconds * 43.0)))
	var whole: float = grown * (1.0 - undone)
	var is_there: bool = whole > 0.02

	_seconds += delta
	_heat = move_toward(_heat, pull * 0.35 + charge * 0.5, delta * 4.5)
	_seals_left += delta
	visible = grown > 0.0 and undone < 1.0

	for part: MeshInstance3D in [_limbs, _arrow]:
		part.set_instance_shader_parameter(&"heat", _heat * flicker)
		part.set_instance_shader_parameter(&"undone", maxf(undone, faint * 0.3 * (1.0 - flicker)))

	_limbs.set_instance_shader_parameter(&"grow", grown)
	_limbs.set_instance_shader_parameter(&"bend", pull)
	_limbs.scale.y = _stretch()
	_metal.scale = Vector3.ONE * smoothstep(0.0, 0.35, grown) * (1.0 - undone)
	_heart.set_instance_shader_parameter(&"fade", whole * (0.55 + 0.4 * _heat) * flicker)
	_heart.scale = Vector3.ONE * (0.3 + 0.1 * sin(_seconds * 8.0) + 0.1 * _heat)
	_light.light_energy = (
		(lerpf(LIGHT.x, LIGHT.y, pull) + LIGHT.z * maxf(_level - 1.0, 0.0) + _heat)
		* (0.88 + 0.12 * sin(_seconds * 11.0))
		* whole
		* flicker
	)
	_grains.emitting = is_there
	_streaks.emitting = is_there
	_sparks.life = whole * (0.35 + 0.65 * maxf(charge, minf(_heat, 1.0)))
	_sparks.gathering = pull * (0.25 + 0.75 * charge) if pull > 0.3 else 0.0
	_sparks.point = nock() + Vector3.FORWARD * BowShape.ARROW_METRES
	_sparks.stretch = _stretch()
	_sparks.advance(delta)
	_lay_string(whole)
	_lay_arrow()
	_lay_seals(delta)


func _stretch() -> float:
	return 1.0 + LEVEL_GROWTH * maxf(_level - 1.0, 0.0) + PULL_GROWTH * pull


func _lay_string(whole: float) -> void:
	var middle: Vector3 = nock()

	for side in 2:
		var tip: Vector3 = _tip(1.0 if side == 0 else -1.0)
		var way: Vector3 = middle - tip
		var string: MeshInstance3D = _strings[side]

		string.visible = whole >= 0.98
		string.position = (tip + middle) * 0.5
		string.basis = (
			Basis(Vector3.RIGHT, way.normalized(), Vector3.RIGHT.cross(way.normalized()))
			. scaled_local(Vector3(1.0, way.length(), 1.0))
		)


func _lay_arrow() -> void:
	var is_drawn: bool = pull > 0.03 and grown > 0.9 and undone <= 0.0
	var beat: float = 1.0 + 0.16 * sin(_seconds * 21.0)

	_arrow.visible = is_drawn
	_arrow.position = nock() + Vector3.FORWARD * BowShape.ARROW_METRES
	_arrow.set_instance_shader_parameter(&"grow", clampf(pull * 2.5, 0.0, 1.0))
	_arrow.scale = Vector3.ONE + Vector3(0.3, 0.3, 0.0) * maxf(_level - 1.0, 0.0)
	_star.visible = is_drawn
	_star.position = _arrow.position
	_star.scale = Vector3.ONE * lerpf(POINT_STAR.x, POINT_STAR.y, charge) * pull * beat
	_star.set_instance_shader_parameter(&"fade", pull)


func _lay_seals(delta: float) -> void:
	for index in MAX_SIGILS:
		var seal: MeshInstance3D = _seals[index]
		var left: float = clampf((_seals_left - index * 0.03) / SIGIL_LEAVES_SECONDS, 0.0, 1.0)
		var pop: float = minf(_seal_ages[index] + delta / SIGIL_POP_SECONDS, 1.0)
		var size: float = SIGIL_METRES.x + SIGIL_METRES.y * index

		if _seals_left > 100.0:
			left = 0.0

		_seal_ages[index] = pop
		seal.visible = index < _level and pull + _heat > 0.2 and left < 1.0 and undone <= 0.0
		seal.position = Vector3.FORWARD * (SIGIL_FIRST + SIGIL_APART * index)
		seal.scale = Vector3.ONE * size * sin(pop * PI * 0.62) / sin(PI * 0.62) * (1.0 + left * 0.9)
		seal.set_instance_shader_parameter(&"fade", pop * (1.0 - left) * (0.85 - 0.12 * index))
		seal.set_instance_shader_parameter(
			&"spin", (1.1 + 0.5 * index) * (1.0 if index % 2 == 0 else -1.0)
		)
		seal.set_instance_shader_parameter(&"detail", float(index + 1))


func _tip(side: float) -> Vector3:
	var tip: Vector3 = BowShape.spine(1.0, side) * Vector3(1.0, _stretch(), 1.0)

	return tip + Vector3(0.0, -side * BEND_METRES.y * _stretch() * pull, BEND_METRES.x * pull)


## What falls off the limbs all the time: soft lights that drift up and thin sparks that drop.
func _shed_light() -> void:
	_grains = BowFlash.motes(Color.WHITE, GRAINS, 0.0, false)
	_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_grains.emission_points = BowShape.points()
	StarDart._shed(_streaks, Color.WHITE)
	_streaks.amount = STREAKS
	_streaks.lifetime = 0.6
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_streaks.emission_points = BowShape.points()
	_streaks.particle_flag_align_y = true
	_streaks.initial_velocity_min = 0.6
	_streaks.initial_velocity_max = 2.0
	_streaks.gravity = Vector3.DOWN * 3.0
	_streaks.scale_amount_min = 0.35
	_streaks.scale_amount_max = 0.8

	for shed: CPUParticles3D in [_grains, _streaks]:
		shed.emitting = false
		add_child(shed)


## The lightning, with its halo as a second pass. Shared with the arrows.
static func crystal() -> ShaderMaterial:
	if _crystal == null:
		var aura: ShaderMaterial = ShaderMaterial.new()

		aura.shader = AURA
		aura.set_shader_parameter(&"noise", NOISE)
		_crystal = ShaderMaterial.new()
		_crystal.shader = SHADER
		_crystal.set_shader_parameter(&"noise", NOISE)
		_crystal.next_pass = aura

	return _crystal


static func _carved() -> StandardMaterial3D:
	if _bronze == null:
		_bronze = StandardMaterial3D.new()
		_bronze.vertex_color_use_as_albedo = true
		_bronze.metallic = 0.75
		_bronze.roughness = 0.38
		_bronze.rim_enabled = true
		_bronze.rim = 0.6

	return _bronze


static func sigil() -> QuadMesh:
	if _seal == null:
		var material: ShaderMaterial = ShaderMaterial.new()

		material.shader = SIGIL
		_seal = QuadMesh.new()
		_seal.material = material

	return _seal


func _add(part: MeshInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if part.mesh == _line:
		var light: StandardMaterial3D = StandardMaterial3D.new()

		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.material_override = light

	add_child(part)


static func _string() -> BoxMesh:
	if _line == null:
		_line = BoxMesh.new()
		_line.size = Vector3(STRING_WIDE, 1.0, STRING_WIDE)

	return _line
