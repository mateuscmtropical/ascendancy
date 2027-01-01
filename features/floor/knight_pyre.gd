class_name KnightPyre
extends Node3D
## The fire that bursts out of the floor where the great sword of the forsworn knight breaks it
## (owner, 2027-01-01: "fogo na espada grande"; studied on the film he gave, 2026-12-29): a crown of
## tongues thrown out of the blow and some that stand over it, low flames that go on burning along
## the crack, embers that rise, and its light on all around. It hurts nobody and frees itself.
## Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_pyre.gdshader")
const SOUND: AudioStream = preload("res://art/audio/knight/knight_pyre.tres")
## How loud it is for each metre it is wide (the energy of Destruction.loudness_of).
const LOUD: float = 55.0
const SECONDS: float = 1.5
## Its tongues, by kind, in sizes of it: how many, how far they lean (degrees), how long they are,
## how wide for their length, how far from the middle they stand and, as a share of its time, when
## they are gone. The last ones stay along the crack, ahead (+Z), and a few round it.
const THROWN: Dictionary = {
	"count": 12,
	"leans": Vector2(24.0, 70.0),
	"long": Vector2(0.32, 0.6),
	"wide": 0.19,
	"away": Vector2(0.045, 0.045),
	"goes": Vector2(0.32, 0.55),
}
const TALL: Dictionary = {
	"count": 4,
	"leans": Vector2(3.0, 14.0),
	"long": Vector2(0.6, 0.85),
	"wide": 0.17,
	"away": Vector2(0.024, 0.024),
	"goes": Vector2(0.45, 0.6),
}
const STAYING: Dictionary = {
	"stays": true,
	"count": 12,
	"leans": Vector2(0.0, 14.0),
	"long": Vector2(0.13, 0.24),
	"wide": 0.34,
	"away": Vector2(0.06, 0.24),
	"goes": Vector2(0.75, 1.0),
}
## Of those that stay, so many follow the crack, and so far.
const ON_THE_CRACK: int = 8
const CRACK: float = 0.48
const SHAPES: int = 3
## Of the sheet of a tongue: across, and from the root to the tip.
const CORNERS: Array[Vector2] = [
	Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
]
## Above the folds of the carpet of his hall.
const LIFT: float = 0.1
## For each metre it is wide: how many embers, and how fast they leave (m/s).
const EMBERS: float = 9.0
const EMBER_SECONDS: float = 1.5
const EMBER_SPEED: Vector2 = Vector2(0.35, 1.35)
const LIGHT_ENERGY: float = 6.5
const LIGHT_SECONDS: float = 1.3
const LIGHT_RANGE: float = 1.7

static var _shapes: Array[ArrayMesh] = []
static var _look: ShaderMaterial

var _fire: MeshInstance3D
var _light: OmniLight3D = OmniLight3D.new()
var _age: float = 0.0


## One at `spot` of the world, `size` metres wide, with the crack running along `ahead`.
static func burst(
	world: Node, spot: Vector3, ahead: Vector3, size: float, is_raging: bool = false
) -> KnightPyre:
	var pyre: KnightPyre = KnightPyre.new()
	var color: Color = KnightPower.fire_of(float(is_raging))

	pyre.top_level = true
	pyre.position = spot + Vector3.UP * LIFT
	pyre.rotation.y = atan2(ahead.x, ahead.z)
	pyre._fire = sample()
	pyre._fire.scale = Vector3.ONE * size
	pyre._fire.set_instance_shader_parameter(KnightPower.HUE, float(is_raging))
	pyre.add_child(pyre._fire)
	pyre._light_up(size, color)
	world.add_child(pyre)
	pyre._throw_embers(size, color)
	Destruction.play_sound_at(SOUND, pyre.position, size * LOUD, pyre)

	return pyre


## The fire alone, one metre wide, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()

	if _shapes.is_empty():
		for shape in SHAPES:
			_shapes.append(_shape(shape))

	sheet.mesh = _shapes.pick_random()
	sheet.material_override = look()
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# its corners are all at the roots until they are drawn
	sheet.custom_aabb = AABB(Vector3(-0.75, -0.1, -0.75), Vector3(1.5, 1.1, 1.5))

	return sheet


static func look() -> ShaderMaterial:
	if _look == null:
		_look = KnightPower.painted(LOOK)

	return _look


func _process(delta: float) -> void:
	var left: float

	_age += delta
	left = 1.0 - _age / LIGHT_SECONDS
	_fire.visible = _age < SECONDS
	_fire.set_instance_shader_parameter(&"progress", minf(_age / SECONDS, 1.0))
	_light.visible = left > 0.0
	_light.light_energy = LIGHT_ENERGY * left * (0.85 + 0.15 * sin(_age * 37.0))

	if _age > SECONDS + EMBER_SECONDS * 0.5:
		queue_free()


func _throw_embers(size: float, color: Color) -> void:
	var embers: KnightShards = KnightShards.embers(roundi(size * EMBERS), EMBER_SECONDS, color)

	embers.along(Vector3.UP * 0.2, Vector3(0.14, 0.05, 0.14) * size)
	embers.thrown(Vector3.UP, 62.0, EMBER_SPEED * size, -0.9, 2.6)
	embers.one_shot = true
	embers.explosiveness = 0.75
	add_child(embers)
	embers.emitting = true


func _light_up(size: float, color: Color) -> void:
	_light.light_color = color
	_light.light_energy = LIGHT_ENERGY
	_light.omni_range = maxf(size * LIGHT_RANGE, 4.0)
	_light.shadow_enabled = false
	_light.position.y = size * 0.2
	add_child(_light)


static func _shape(variety: int) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = 611 + variety
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for kind: Dictionary in [THROWN, TALL, STAYING]:
		for index: int in kind["count"]:
			_add(tool, kind, index, random)

	return tool.commit()


static func _add(
	tool: SurfaceTool, kind: Dictionary, index: int, random: RandomNumberGenerator
) -> void:
	var is_thrown: bool = not kind.has("stays")
	var turn: float = TAU * (index + random.randf_range(-0.3, 0.3)) / kind["count"]
	var away: float = random.randf_range(kind["away"].x, kind["away"].y)
	var lean: float = deg_to_rad(random.randf_range(kind["leans"].x, kind["leans"].y))
	var long: float = random.randf_range(kind["long"].x, kind["long"].y)
	var goes: float = random.randf_range(kind["goes"].x, kind["goes"].y)
	var out: Vector3
	var root: Vector3

	if not is_thrown and index < ON_THE_CRACK:
		turn = random.randf_range(-0.14, 0.14)
		away = lerpf(kind["away"].x, CRACK, float(index) / (ON_THE_CRACK - 1))

	out = Vector3(sin(turn), 0.0, cos(turn))
	root = out * away

	if not is_thrown:
		out = out.rotated(Vector3.UP, random.randf() * TAU)

	for corner in CORNERS:
		tool.set_uv(corner)
		tool.set_uv2(Vector2(index * 0.73 + long * 5.0, long * kind["wide"]))
		tool.set_color(Color(goes, long, float(is_thrown)))
		tool.set_normal((Vector3.UP * cos(lean) + out * sin(lean)).normalized())
		tool.add_vertex(root)
