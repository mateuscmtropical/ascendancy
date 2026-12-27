extends Node3D
## One GPU batch for collecting ions or ballistic debris. The ground echo
## follows the normal of the first world surface beneath the contact.
const DUST: Shader = preload("res://art/shaders/volt_dust.gdshader")
const ECHO: Shader = preload("res://art/shaders/volt_echo.gdshader")

static var _batch: MultiMesh
var _dust: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _mark: MeshInstance3D
var _shade: ColorRect
var _age: float = 0.0


func _ready() -> void:
	if _batch == null:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 719
		_batch = MultiMesh.new()
		_batch.transform_format = MultiMesh.TRANSFORM_3D
		_batch.use_custom_data = true
		_batch.mesh = QuadMesh.new()
		_batch.instance_count = 192
		for i in _batch.instance_count:
			_batch.set_instance_transform(i, Transform3D.IDENTITY)
			_batch.set_instance_custom_data(
				i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
			)
	_dust.multimesh = _batch
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.custom_aabb = AABB(Vector3.ONE * -18, Vector3.ONE * 36)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = DUST
	_dust.material_override = material
	add_child(_dust)
	set_process(false)


func gather(time: float, offset: Vector3, level: int) -> void:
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
	if _age >= (1.65 if _mark else 1.26):
		queue_free()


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
