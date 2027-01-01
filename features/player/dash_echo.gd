class_name DashEcho
extends Skeleton3D
## The hero's own body, still, in the pose of one instant of the dash: another skeleton with the
## same meshes, that the video card bends as it bends his. Drawn only while it fades.

const SHADER: Shader = preload("res://art/shaders/dash_echo.gdshader")
const SECONDS: float = 0.34
const SKIPPED: Array[StringName] = [&"Eyes", &"Eyebrows"]

static var _paint: ShaderMaterial

var _parts: Array[MeshInstance3D] = []
var _source: Skeleton3D
var _worn: Array = []
var _age: float = 1.0


func _init() -> void:
	top_level = true
	visible = false


## Takes the shape body has now; way: of the dash, in the world.
func take(body: Skeleton3D, way: Vector3) -> void:
	_dress(body)
	global_transform = body.global_transform

	for bone in body.get_bone_count():
		set_bone_pose(bone, body.get_bone_pose(bone))

	_age = 0.0
	visible = true
	_show_age()

	for part in _parts:
		part.set_instance_shader_parameter(&"way", way)


## False once it is gone.
func fade(delta: float) -> bool:
	if not visible:
		return false

	_age += delta / SECONDS
	visible = _age < 1.0
	_show_age()

	return visible


func _show_age() -> void:
	for part in _parts:
		part.set_instance_shader_parameter(&"age", minf(_age, 1.0))


## The meshes he wears now; made again only when he changed clothes or body.
func _dress(body: Skeleton3D) -> void:
	var worn: Array[MeshInstance3D] = []

	for node: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if node.skin != null and node.visible and not SKIPPED.has(node.name):
			worn.append(node)

	var meshes: Array = worn.map(func(node: MeshInstance3D) -> Mesh: return node.mesh)

	if _source == body and meshes == _worn:
		return

	if _source != body:
		_copy_bones(body)

	_source = body
	_worn = meshes

	for part in _parts:
		part.free()

	_parts.clear()

	for node in worn:
		_parts.append(_part_like(node))


func _part_like(node: MeshInstance3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER

	part.mesh = node.mesh
	part.skin = node.skin
	part.material_override = _paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	part.skeleton = ^".."

	return part


func _copy_bones(body: Skeleton3D) -> void:
	clear_bones()

	for bone in body.get_bone_count():
		add_bone(body.get_bone_name(bone))

	for bone in body.get_bone_count():
		set_bone_parent(bone, body.get_bone_parent(bone))
		set_bone_rest(bone, body.get_bone_rest(bone))
