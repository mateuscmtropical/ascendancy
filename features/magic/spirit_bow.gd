class_name SpiritBow
extends Node3D
## The bow of light of BowSpell: two limbs of crystal that grow out of the grip, feathers along
## them, a string that follows the hand, the arrow on it while it is drawn and the seals the arrow
## will go through, one more each level. +Y is up the bow and -Z is where it shoots. Look only,
## numbers of Claude.

const SHADER: Shader = preload("res://art/shaders/spirit_bow.gdshader")
const OUTLINE: Shader = preload("res://art/shaders/bow_outline.gdshader")
const SIGIL: Shader = preload("res://art/shaders/bow_sigil.gdshader")
## Half the bow (m), how far the tips lie behind the grip and how far forward they curl again.
const LIMB_METRES: float = 0.8
const BELLY_METRES: float = 0.2
const CURL_METRES: float = 0.11
const GRIP_METRES: float = 0.05
const LIMB_STEPS: int = 20
## Half the width and half the depth of a limb, at the grip and at the tip.
const LIMB_WIDE: Vector2 = Vector2(0.044, 0.012)
const LIMB_DEEP: Vector2 = Vector2(0.05, 0.011)
## The feathers of a limb, a pair at each place, open like wings: seen from behind, where the camera
## is, they are the shape of the bow. Where on it, and how long (m).
const FEATHERS: PackedVector2Array = [
	Vector2(0.16, 0.16), Vector2(0.3, 0.21), Vector2(0.45, 0.17), Vector2(0.6, 0.12)
]
const FEATHER_SPREAD: float = 0.62
## What the shader does to the tips of a drawn bow (bend_metres there).
const BEND_METRES: Vector2 = Vector2(0.17, 0.07)
const STRING_WIDE: float = 0.008
const SIGIL_FIRST: float = 0.5
const SIGIL_APART: float = 0.3
const SIGIL_METRES: Vector2 = Vector2(0.62, 0.3)
const SIGIL_POP_SECONDS: float = 0.22
const SIGIL_LEAVES_SECONDS: float = 0.3
const LIGHT: Vector2 = Vector2(0.4, 1.0)
const LIGHT_RANGE: float = 4.5
const MAX_SIGILS: int = 4

static var _bow_mesh: ArrayMesh
static var _glow: ShaderMaterial
static var _crystal: ShaderMaterial
static var _seal: QuadMesh
static var _line: BoxMesh

## 0 to 1: how much of it is made, how far the string is drawn.
var grown: float = 0.0
var pull: float = 0.0

var _heat: float = 0.0
var _level: int = 0
var _seal_ages: PackedFloat32Array = []
## Since the arrow went through the seals (s); INF, they wait for it.
var _seals_left: float = INF
var _limbs: MeshInstance3D = MeshInstance3D.new()
var _arrow: MeshInstance3D = MeshInstance3D.new()
var _heart: MeshInstance3D = MeshInstance3D.new()
var _strings: Array[MeshInstance3D] = []
var _seals: Array[MeshInstance3D] = []
var _light: OmniLight3D = OmniLight3D.new()


func _init() -> void:
	_limbs.mesh = _bow()
	_limbs.material_override = _outlined()
	_arrow.mesh = MagicArrow.arrow_mesh()
	_arrow.material_override = glow()
	_heart.mesh = StarDart._star_quad()
	_heart.scale = Vector3.ONE * 0.2
	_limbs.set_instance_shader_parameter(&"dark", 1.0)
	_light.omni_range = LIGHT_RANGE

	for part: MeshInstance3D in [_limbs, _arrow, _heart]:
		_add(part)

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


static func sample(color: Color) -> SpiritBow:
	var bow: SpiritBow = SpiritBow.new()

	bow.grown = 1.0
	bow.pull = 0.5
	bow.paint(color, 4)
	bow.advance(1.0)

	return bow


func paint(color: Color, level: int) -> void:
	_light.light_color = color

	if level > _level:
		_heat = 1.0

	for index in range(_level, mini(level, MAX_SIGILS)):
		_seal_ages[index] = 0.0

	_level = level

	for part: MeshInstance3D in [_limbs, _arrow, _heart]:
		part.set_instance_shader_parameter(&"tint", color)

	for seal in _seals:
		seal.set_instance_shader_parameter(&"tint", color)

	for string in _strings:
		(string.material_override as StandardMaterial3D).albedo_color = (
			color.lerp(Color.WHITE, 0.55) * 1.8
		)


## The arrow is gone: the string is back, and the seals it went through open and go out.
func loose() -> void:
	_seals_left = 0.0
	_heat = 1.6


## Nothing on the string: the seals go with it.
func rest() -> void:
	_level = 0
	_seals_left = INF
	_heat = 0.0


## Where the arrow meets the string, in here.
func nock() -> Vector3:
	return Vector3(0.0, 0.0, BELLY_METRES - CURL_METRES + pull * MagicArrow.DRAW_METRES)


func advance(delta: float) -> void:
	_heat = move_toward(_heat, pull * 0.35, delta * 3.5)
	_seals_left += delta
	visible = grown > 0.0
	_limbs.set_instance_shader_parameter(&"grow", grown)
	_limbs.set_instance_shader_parameter(&"bend", pull)
	_limbs.set_instance_shader_parameter(&"heat", _heat)
	_heart.set_instance_shader_parameter(&"fade", grown * (0.45 + 0.4 * _heat))
	_light.light_energy = lerpf(LIGHT.x, LIGHT.y, pull) * grown + _heat * 0.6
	_lay_string()
	_lay_arrow()
	_lay_seals(delta)


func _lay_string() -> void:
	var middle: Vector3 = nock()

	for side in 2:
		var tip: Vector3 = _tip(1.0 if side == 0 else -1.0)
		var way: Vector3 = middle - tip
		var string: MeshInstance3D = _strings[side]

		string.visible = grown >= 0.98
		string.position = (tip + middle) * 0.5
		string.basis = (
			Basis(Vector3.RIGHT, way.normalized(), Vector3.RIGHT.cross(way.normalized()))
			. scaled_local(Vector3(1.0, way.length(), 1.0))
		)


func _lay_arrow() -> void:
	_arrow.visible = pull > 0.03 and grown > 0.9
	_arrow.position = nock() + Vector3.FORWARD * MagicArrow.LENGTH
	_arrow.set_instance_shader_parameter(&"grow", clampf(pull * 2.5, 0.0, 1.0))
	_arrow.set_instance_shader_parameter(&"heat", _heat)
	_arrow.scale = Vector3(1.0, 1.0, 1.0) + Vector3(0.35, 0.35, 0.0) * maxf(_level - 1.0, 0.0)


func _lay_seals(delta: float) -> void:
	for index in MAX_SIGILS:
		var seal: MeshInstance3D = _seals[index]
		var left: float = clampf((_seals_left - index * 0.03) / SIGIL_LEAVES_SECONDS, 0.0, 1.0)
		var pop: float = minf(_seal_ages[index] + delta / SIGIL_POP_SECONDS, 1.0)
		var size: float = SIGIL_METRES.x + SIGIL_METRES.y * index

		if _seals_left > 100.0:
			left = 0.0

		_seal_ages[index] = pop
		seal.visible = index < _level and pull + _heat > 0.2 and left < 1.0
		seal.position = Vector3.FORWARD * (SIGIL_FIRST + SIGIL_APART * index)
		seal.scale = Vector3.ONE * size * sin(pop * PI * 0.62) / sin(PI * 0.62) * (1.0 + left * 0.9)
		seal.set_instance_shader_parameter(&"fade", pop * (1.0 - left) * (0.85 - 0.12 * index))
		seal.set_instance_shader_parameter(
			&"spin", (1.1 + 0.5 * index) * (1.0 if index % 2 == 0 else -1.0)
		)
		seal.set_instance_shader_parameter(&"detail", float(index + 1))


func _tip(side: float) -> Vector3:
	return _spine(1.0, side) + Vector3(0.0, -side * BEND_METRES.y * pull, BEND_METRES.x * pull)


## The middle of the limb of that side (1 up, -1 down), from the grip (0) to the tip (1).
static func _spine(share: float, side: float) -> Vector3:
	return Vector3(
		0.0,
		side * lerpf(GRIP_METRES, LIMB_METRES, share),
		BELLY_METRES * pow(share, 1.7) - CURL_METRES * smoothstep(0.7, 1.0, share)
	)


static func glow() -> ShaderMaterial:
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = SHADER

	return _glow


static func _outlined() -> ShaderMaterial:
	if _crystal == null:
		var line: ShaderMaterial = ShaderMaterial.new()

		line.shader = OUTLINE
		_crystal = glow().duplicate()
		_crystal.next_pass = line

	return _crystal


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


static func _bow() -> ArrayMesh:
	if _bow_mesh != null:
		return _bow_mesh

	var builder: SurfaceTool = SurfaceTool.new()

	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The grip, across the hand.
	_sweep(
		builder,
		[
			Vector3(0.0, -GRIP_METRES, 0.0),
			Vector3(0.0, 0.0, -0.012),
			Vector3(0.0, GRIP_METRES, 0.0)
		],
		[Vector2(0.021, 0.034), Vector2(0.016, 0.022), Vector2(0.021, 0.034)],
		Vector2.ZERO,
		0.0
	)

	for side: float in [1.0, -1.0]:
		var spine: Array[Vector3] = []
		var thickness: Array[Vector2] = []

		for step in LIMB_STEPS + 1:
			var share: float = float(step) / LIMB_STEPS

			spine.append(_spine(share, side))
			thickness.append(
				Vector2(
					lerpf(LIMB_WIDE.x, LIMB_WIDE.y, share),
					lerpf(LIMB_DEEP.x, LIMB_DEEP.y, pow(share, 0.8))
				)
			)

		_sweep(builder, spine, thickness, Vector2(0.0, 1.0), 0.0)

		for feather in FEATHERS:
			var root: Vector3 = _spine(feather.x, side)

			for wing: float in [-FEATHER_SPREAD, FEATHER_SPREAD]:
				var way: Vector3 = Vector3(wing, side * 0.78, -0.4).normalized()

				_sweep(
					builder,
					[root, root + way * feather.y * 0.35, root + way * feather.y],
					[Vector2(0.007, 0.016), Vector2(0.009, 0.023), Vector2(0.0005, 0.0005)],
					Vector2(feather.x, minf(feather.x + 0.12, 1.0)),
					1.0
				)

	builder.generate_normals()
	_bow_mesh = builder.commit()

	return _bow_mesh


## A closed lozenge along the points of spine (none of them along x): thickness is half of
## it across and half of it along the plane. made: what UV.y goes from and to.
static func _sweep(
	builder: SurfaceTool,
	spine: Array[Vector3],
	thickness: Array[Vector2],
	made: Vector2,
	is_feather: float
) -> void:
	var rings: Array[PackedVector3Array] = []
	var last: int = spine.size() - 1

	for index in spine.size():
		var way: Vector3 = (spine[mini(index + 1, last)] - spine[maxi(index - 1, 0)]).normalized()
		var deep: Vector3 = way.cross(Vector3.RIGHT) * thickness[index].y
		var wide: Vector3 = Vector3.RIGHT * thickness[index].x

		(
			rings
			. append(
				PackedVector3Array(
					[
						spine[index] + wide,
						spine[index] + deep,
						spine[index] - wide,
						spine[index] - deep,
					]
				)
			)
		)

	for index in last:
		for corner in 4:
			var next: int = (corner + 1) % 4
			var low: float = lerpf(made.x, made.y, float(index) / last)
			var high: float = lerpf(made.x, made.y, float(index + 1) / last)
			var quad: Array[Vector3] = [
				rings[index][corner],
				rings[index][next],
				rings[index + 1][next],
				rings[index + 1][corner],
			]
			var uvs: Array[Vector2] = [
				Vector2(corner * 0.25, low),
				Vector2(corner * 0.25 + 0.25, low),
				Vector2(corner * 0.25 + 0.25, high),
				Vector2(corner * 0.25, high),
			]

			for spot: int in [0, 2, 1, 0, 3, 2]:
				builder.set_uv(uvs[spot])
				builder.set_uv2(Vector2(is_feather, 0.0))
				builder.set_smooth_group(-1)
				builder.add_vertex(quad[spot])
