class_name KnightGhost
extends Skeleton3D
## What the forsworn knight leaves where he springs from in his storm (owner, 2026-12-31, on the
## fight he gave as a model): his own shape and his sword's, still, a web of white lightning that is
## eaten away. Another skeleton with the same meshes, as the hero's DashEcho. Drawing only. Numbers
## of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_ghost.gdshader")
const SECONDS: float = 0.75

static var _look: ShaderMaterial

var _parts: Array[MeshInstance3D] = []
var _age: float = 0.0


## Of that body, as it stands now, with that sword (none: empty hands).
static func leave(world: Node, body: Skeleton3D, sword: Node3D, color: Color) -> KnightGhost:
	var ghost: KnightGhost = KnightGhost.new()

	ghost.top_level = true
	ghost._copy(body)
	world.add_child(ghost)
	ghost.global_transform = body.global_transform

	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and mesh.is_visible_in_tree():
			ghost._add_part(mesh, color)

	if sword != null:
		# its own steel, and not the light that was put round it
		for mesh: MeshInstance3D in sword.find_children("*", "MeshInstance3D"):
			if not mesh is PowerWisps:
				ghost._add_part(mesh, color)

	return ghost


## The look of it on a box, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	var box: MeshInstance3D = MeshInstance3D.new()

	box.mesh = BoxMesh.new()
	box.material_override = _web()

	return box


static func _web() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK

	return _look


func _process(delta: float) -> void:
	_age += delta / SECONDS

	if _age >= 1.0:
		queue_free()

		return

	for part in _parts:
		part.set_instance_shader_parameter(KnightRoots.AGE, _age)


## The bones of that body and where each one is.
func _copy(body: Skeleton3D) -> void:
	for bone in body.get_bone_count():
		add_bone(body.get_bone_name(bone))

	for bone in body.get_bone_count():
		set_bone_parent(bone, body.get_bone_parent(bone))
		set_bone_rest(bone, body.get_bone_rest(bone))
		set_bone_pose(bone, body.get_bone_pose(bone))


func _add_part(mesh: MeshInstance3D, color: Color) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()

	part.mesh = mesh.mesh
	part.skin = mesh.skin
	part.material_override = _web()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_instance_shader_parameter(&"power", color)
	part.set_instance_shader_parameter(KnightRoots.AGE, 0.0)
	add_child(part)
	_parts.append(part)

	if mesh.skin != null:
		part.skeleton = ^".."
	else:
		part.global_transform = mesh.global_transform
