class_name VoltField
extends Node3D
## One GPU batch for collecting ions or ballistic debris, a bigger one for the high charges. The
## ground echo follows the normal of the first world surface beneath the contact.
const DUST: Shader = preload("res://art/shaders/volt_dust.gdshader")
const ECHO: Shader = preload("res://art/shaders/volt_echo.gdshader")

## Grains of a tap, and of the high charges (from RICH_SIZE on).
const GRAINS: int = 192
const RICH_GRAINS: int = 460
const RICH_SIZE: float = 1.5
const RICH_LEVEL: int = 2
const WAVE_SECONDS: float = 1.65
const GRAIN_SECONDS: float = 1.26

## One batch a number of grains.
static var _batches: Dictionary[int, MultiMesh] = {}

var _dust: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _mark: MeshInstance3D
var _shade: ColorRect
var _age: float = 0.0


func _ready() -> void:
	_dust.multimesh = _batch(GRAINS)
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.custom_aabb = AABB(Vector3.ONE * -18, Vector3.ONE * 36)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = DUST
	_dust.material_override = material
	add_child(_dust)
	set_process(false)


func gather(time: float, offset: Vector3, level: int) -> void:
	_dust.multimesh = _batch(RICH_GRAINS if level >= RICH_LEVEL else GRAINS)
	_dust.set_instance_shader_parameter(&"gathering", true)
	_dust.set_instance_shader_parameter(&"age", time)
	_dust.set_instance_shader_parameter(&"trail", offset)
	_dust.set_instance_shader_parameter(&"power_scale", 0.76 + level * 0.38)
	if level >= 2 and _shade == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = -1
		add_child(layer)
		_shade = ColorRect.new()
		_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_shade)
		_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _shade:
		_shade.color = Color(0.0, 0.035, 0.09, maxf(0, level - 1) * 0.08)


func scatter(trail: Vector3, size: float, ground: bool) -> void:
	add_to_group(&"volt_active")
	set_process(true)
	_dust.multimesh = _batch(RICH_GRAINS if size >= RICH_SIZE else GRAINS)
	_dust.set_instance_shader_parameter(&"trail", trail)
	_dust.set_instance_shader_parameter(&"power_scale", size)
	if not ground:
		return
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.25,
		global_position + Vector3.DOWN * 2.3,
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.5:
		return
	_mark = echo(size)
	add_child(_mark)
	_mark.global_position = hit.position + hit.normal * 0.055
	_mark.basis = Basis(Quaternion(Vector3.UP, hit.normal))


func _process(delta: float) -> void:
	_age += delta
	_dust.set_instance_shader_parameter(&"age", _age)
	if _mark:
		_mark.set_instance_shader_parameter(&"age", _age)
	if _age >= (WAVE_SECONDS if _mark else GRAIN_SECONDS):
		queue_free()


## The wave of the thunderbolt: the echo and the grains of a whole circle of that radius.
static func wave(host: Node, ground: Vector3, radius: float) -> void:
	var field: VoltField = VoltField.new()

	field.top_level = true
	host.add_child(field)
	field.global_position = ground + Vector3.UP * 0.2
	field.scatter(Vector3.UP * radius, radius, true)


static func _batch(grains: int) -> MultiMesh:
	if _batches.has(grains):
		return _batches[grains]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var batch: MultiMesh = MultiMesh.new()

	rng.seed = 719
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = grains

	for index in grains:
		batch.set_instance_transform(index, Transform3D.IDENTITY)
		batch.set_instance_custom_data(
			index, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		)

	_batches[grains] = batch

	return batch


static func echo(size: float) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * size * 3.5
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = ECHO
	var mark: MeshInstance3D = MeshInstance3D.new()
	mark.mesh = plane
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mark
