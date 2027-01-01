class_name KnightImpact
extends Node3D
## Where a blow of the forsworn knight breaks on the floor (owner, 2026-12-31, on the film he sent):
## white for an instant, needles of light and thin rings on the ground, a column that shoots up,
## splinters thrown out, and a crack ahead of him that is the last to go out. It hurts nobody and
## frees itself. Drawing only. Numbers of Claude, the owner chose none.

const GROUND: Shader = preload("res://features/floor/knight_impact.gdshader")
const COLUMN: Shader = preload("res://features/floor/knight_column.gdshader")
const SECONDS: float = 1.6
const COLUMN_SECONDS: float = 0.55
## Above the folds of the carpet of his hall.
const LIFT: float = 0.13
## Width and height of the column, and the splinters, for each metre the mark is wide.
const COLUMN_SIZE: Vector2 = Vector2(0.34, 0.8)
const SHARDS: float = 8.0
const SHARD_SECONDS: float = 0.75
const SHARD_SPEED: Vector2 = Vector2(0.55, 1.75)
const LIGHT_ENERGY: float = 9.0
const LIGHT_SECONDS: float = 0.4

static var _ground: ShaderMaterial
static var _column: ShaderMaterial

## The column of this one: who has another light to stand there hides it.
var shaft: MeshInstance3D


## One at `spot` of the world, `size` metres wide, with the crack running along `ahead`. `split`:
## how strong that is (0: none).
static func strike(
	from: Node, spot: Vector3, ahead: Vector3, size: float, color: Color, split: float = 1.0
) -> KnightImpact:
	var impact: KnightImpact = KnightImpact.new()

	impact.top_level = true
	impact.position = spot
	impact.rotation.y = atan2(ahead.x, ahead.z)
	from.add_child(impact)
	impact._break_ground(size, color, split)
	impact._shoot_up(size, color)
	impact._throw_shards(size, color)
	impact._flash(size, color)
	impact.create_tween().tween_callback(impact.queue_free).set_delay(SECONDS)

	return impact


## The mark and the column, that only stand there, for who draws them before their time
## (KnightStorm.warm).
static func sample() -> Node3D:
	var both: Node3D = Node3D.new()

	both.add_child(_mark(1.0, Color.WHITE, 1.0))
	both.add_child(column(Vector2.ONE, Color.WHITE))

	return both


## The column alone, for whoever rises out of the ground (KnightRift).
static func column(size: Vector2, color: Color) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()

	if _column == null:
		_column = ShaderMaterial.new()
		_column.shader = COLUMN

	quad.size = size
	quad.center_offset = Vector3.UP * size.y * 0.5

	return _sheet(quad, _column, color)


func _break_ground(size: float, color: Color, split: float) -> void:
	var mark: MeshInstance3D = _mark(size, color, split)

	mark.position.y = LIFT
	add_child(mark)
	burn(mark, SECONDS)


static func _mark(size: float, color: Color, split: float) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	var mark: MeshInstance3D

	if _ground == null:
		_ground = ShaderMaterial.new()
		_ground.shader = GROUND

	plane.size = Vector2.ONE * size
	mark = _sheet(plane, _ground, color)
	mark.set_instance_shader_parameter(&"split", split)

	return mark


func _shoot_up(size: float, color: Color) -> void:
	shaft = column(COLUMN_SIZE * size, color)
	add_child(shaft)
	burn(shaft, COLUMN_SECONDS)


func _throw_shards(size: float, color: Color) -> void:
	var shards: KnightShards = KnightShards.new(roundi(size * SHARDS), SHARD_SECONDS, color)

	shards.along(Vector3.UP * 0.15, Vector3(0.1, 0.05, 0.1) * size).in_a_burst()
	shards.top_level = false
	shards.thrown(Vector3.UP, 72.0, SHARD_SPEED * size, 9.0, 2.0)
	add_child(shards)
	shards.emitting = true


func _flash(size: float, color: Color) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fading: Tween = create_tween()

	light.light_color = color.lerp(Color.WHITE, 0.25)
	light.light_energy = LIGHT_ENERGY
	light.omni_range = size * 1.7
	light.shadow_enabled = false
	light.position.y = 0.8
	add_child(light)
	fading.tween_property(light, ^"light_energy", 0.0, LIGHT_SECONDS).set_ease(Tween.EASE_OUT)
	fading.tween_callback(light.hide)


## Runs its progress from 0 to 1 and hides it.
static func burn(sheet: MeshInstance3D, seconds: float) -> void:
	var burning: Tween = sheet.create_tween()

	burning.tween_method(
		func(progress: float) -> void: sheet.set_instance_shader_parameter(&"progress", progress),
		0.0,
		1.0,
		seconds
	)
	burning.tween_callback(sheet.hide)


static func _sheet(shape: PrimitiveMesh, look: ShaderMaterial, color: Color) -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()

	shape.material = look
	sheet.mesh = shape
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.set_instance_shader_parameter(&"power", color)
	sheet.set_instance_shader_parameter(&"variety", randf())

	return sheet
