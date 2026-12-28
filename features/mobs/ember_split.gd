class_name EmberSplit
extends RefCounted
## A lethal blade stroke freezes the actual pose and separates its two sides.
## Sharing the Skin and geometry avoids baking or reading back a mesh per victim.

const SHADER: Shader = preload("res://art/shaders/ember_split.gdshader")
const DURATION: float = 1.32


static func play(body: CreatureBody, plane: Plane, done: Callable) -> void:
	var meshes: Array[GeometryInstance3D] = body._meshes.duplicate()
	var tween: Tween = body.create_tween()

	body._leave_fight()
	body._blow_mark.clear(body._lay_over)

	if body._model == null:
		meshes.append(body._capsule)

	if body._animation_player != null:
		body._animation_player.pause()

	if body._push_tween != null:
		body._push_tween.kill()

	if body._flinch_tween != null:
		body._flinch_tween.kill()

	for part in meshes:
		_dress(part as MeshInstance3D, plane)

	tween.tween_method(_separate.bind(meshes), 0.0, DURATION, DURATION)
	tween.tween_callback(done)


static func _dress(part: MeshInstance3D, plane: Plane) -> void:
	if part == null or part.mesh == null:
		return

	var override: Material = part.material_override

	part.material_overlay = null
	part.material_override = null
	part.extra_cull_margin = 2.0
	part.set_instance_shader_parameter(&"cut", Vector4(plane.x, plane.y, plane.z, plane.d))

	for surface in part.mesh.get_surface_count():
		var source: Material = override if override != null else part.get_active_material(surface)
		var front: ShaderMaterial = _side(source as BaseMaterial3D, 1.0)

		front.next_pass = _side(source as BaseMaterial3D, -1.0)
		part.set_surface_override_material(surface, front)


static func _side(source: BaseMaterial3D, sign_of_side: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	material.set_shader_parameter(&"half_sign", sign_of_side)

	if source != null:
		material.set_shader_parameter(&"paint", source.albedo_texture)
		material.set_shader_parameter(&"tint", source.albedo_color)
		material.set_shader_parameter(&"painted", source.vertex_color_use_as_albedo)

	return material


static func _separate(seconds: float, meshes: Array[GeometryInstance3D]) -> void:
	for part in meshes:
		if is_instance_valid(part):
			part.set_instance_shader_parameter(&"elapsed", seconds)
