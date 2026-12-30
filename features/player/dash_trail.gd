class_name DashTrail
extends Node3D
## Rastro visual próprio do dash estilo DMC/Genshin: três fitas finas de vento num único
## ImmediateMesh, dois ecos translúcidos da silhueta do herói (ArrayMesh reutilizados, sem
## alocar por quadro) e um sopro de poeira na arrancada. Fica dormindo (set_process(false)) fora
## do dash, sem custo no FPS.

const GHOST_SHADER: Shader = preload("res://art/shaders/dash_ghost.gdshader")
const RIBBON_LIFE: float = 0.24
const MAX_SAMPLES: int = 28
const GHOST_COUNT: int = 2
const GHOST_LIFE: float = 0.28
## Instantes da arrancada em que os ecos congelam a pose (largada separada do corpo e meio do dash).
const GHOST_MARKS: Array[float] = [0.015, 0.095]
## Deslocamentos locais das 4 fitas finas de vento (ombros, cintura e calcanhar de impulsão).
const STREAM_OFFSETS: Array[Vector3] = [
	Vector3(-0.28, 1.15, -0.06),
	Vector3(0.28, 1.05, -0.06),
	Vector3(0.0, 0.62, -0.1),
	Vector3(0.0, 0.18, -0.08),
]
const STREAM_WIDTHS: Array[float] = [0.085, 0.085, 0.115, 0.09]
## Azul-aço legível contra céu claro e areia sem virar neon.
const STREAM_COLOR: Color = Color(0.2, 0.54, 0.86, 0.78)
const DUST_PUFFS: int = 10
const DUST_LIFETIME: float = 0.36
const DUST_SIZE: float = 0.32
## Detalhes faciais pequenos que não contribuem para a silhueta do eco translúcido.
const SKIP_GHOST_PARTS: Array[StringName] = [&"Eyes", &"Eyebrows"]

var _hero: Node3D
var _model: CharacterModel
var _active: bool = false
var _elapsed: float = 0.0
var _ghost_index: int = 0
var _direction: Vector3 = Vector3.FORWARD

## Fitas de vento num único ImmediateMesh (um único draw call para as 3 fitas).
var _ribbon_node: MeshInstance3D = MeshInstance3D.new()
var _ribbon_mesh: ImmediateMesh = ImmediateMesh.new()
var _ribbon_material: StandardMaterial3D = StandardMaterial3D.new()
var _points: Array[PackedVector3Array] = []
var _side_axes: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()

## Ecos translúcidos pré-alocados da silhueta do herói.
var _ghost_material: ShaderMaterial = ShaderMaterial.new()
var _ghosts: Array[MeshInstance3D] = []
var _ghost_meshes: Array[ArrayMesh] = []
var _ghost_ages: PackedFloat32Array = PackedFloat32Array()
var _bake_scratch: ArrayMesh = ArrayMesh.new()

## Sopro de poeira da arrancada no pé de apoio.
var _dust: CPUParticles3D


func setup(hero: Node3D, model: CharacterModel) -> void:
	_hero = hero
	_model = model


func _ready() -> void:
	name = &"DashTrail"
	top_level = true
	_build_ribbons()
	_build_ghosts()
	_dust = _build_dust()
	add_child(_dust)
	set_process(false)


## Começa um novo dash na direção direction (plana, normalizada).
func begin(direction: Vector3) -> void:
	_direction = direction.normalized()
	_active = true
	_elapsed = 0.0
	_ghost_index = 0
	_clear_ribbons()
	_sample_ribbons()
	_kick_dust()
	set_process(true)


## Encerra a emissão das fitas e ecos; o que já saiu termina de esmaecer sozinho.
func finish() -> void:
	_active = false


func is_emitting() -> bool:
	return _active


func _process(delta: float) -> void:
	_age_ribbons(delta)
	_age_ghosts(delta)

	if _active and is_instance_valid(_hero):
		_elapsed += delta
		_sample_ribbons()
		_capture_due_ghosts()

	_draw_ribbons()

	if not _active and _ages.is_empty() and not _has_live_ghosts():
		set_process(false)


func _build_ribbons() -> void:
	_ribbon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ribbon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ribbon_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ribbon_material.vertex_color_use_as_albedo = true
	_ribbon_node.top_level = true
	_ribbon_node.mesh = _ribbon_mesh
	_ribbon_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon_node)

	for _index in STREAM_OFFSETS.size():
		_points.append(PackedVector3Array())


func _build_ghosts() -> void:
	_ghost_material.shader = GHOST_SHADER
	_ghost_ages.resize(GHOST_COUNT)
	_ghost_ages.fill(GHOST_LIFE)

	for _index in GHOST_COUNT:
		var slot: MeshInstance3D = MeshInstance3D.new()
		var baked: ArrayMesh = ArrayMesh.new()

		slot.top_level = true
		slot.visible = false
		slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.material_override = _ghost_material
		slot.mesh = baked
		add_child(slot)
		_ghosts.append(slot)
		_ghost_meshes.append(baked)


func _build_dust() -> CPUParticles3D:
	var burst: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var grows: Curve = Curve.new()
	var thins: Gradient = Gradient.new()

	quad.size = Vector2.ONE * DUST_SIZE
	grows.max_value = 1.8
	grows.add_point(Vector2(0.0, 0.45))
	grows.add_point(Vector2(1.0, 1.8))
	thins.set_color(0, Color(0.72, 0.68, 0.62, 0.74))
	thins.set_color(1, Color(0.76, 0.74, 0.7, 0.0))
	burst.top_level = true
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = DUST_PUFFS
	burst.lifetime = DUST_LIFETIME
	burst.local_coords = false
	burst.mesh = quad
	burst.material_override = FallDust.look()
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.spread = 38.0
	burst.initial_velocity_min = 1.6
	burst.initial_velocity_max = 3.6
	burst.gravity = Vector3.UP * 0.4
	burst.damping_min = 2.5
	burst.damping_max = 4.0
	burst.angle_min = -180.0
	burst.angle_max = 180.0
	burst.scale_amount_curve = grows
	burst.color_ramp = thins

	return burst


func _kick_dust() -> void:
	if not is_instance_valid(_hero) or _dust == null:
		return

	_dust.global_position = _hero.global_position + Vector3.UP * 0.14
	_dust.direction = (Vector3.UP * 0.45 - _direction).normalized()
	_dust.restart()


func _clear_ribbons() -> void:
	_ages.clear()
	_side_axes.clear()

	for stream in _points:
		stream.clear()


func _sample_ribbons() -> void:
	if not is_instance_valid(_hero):
		return

	var basis_ref: Basis = Basis.looking_at(-_direction, Vector3.UP)
	var origin: Vector3 = _hero.global_position
	var side: Vector3 = basis_ref.x.normalized()

	for index in STREAM_OFFSETS.size():
		_points[index].append(origin + basis_ref * STREAM_OFFSETS[index])

	_side_axes.append(side)
	_ages.append(0.0)


func _age_ribbons(delta: float) -> void:
	for index in _ages.size():
		_ages[index] += delta

	var excess: int = _ages.size() - MAX_SAMPLES

	while not _ages.is_empty() and (_ages[0] >= RIBBON_LIFE or excess > 0):
		_ages.remove_at(0)
		_side_axes.remove_at(0)

		for stream in _points:
			stream.remove_at(0)

		excess -= 1


func _draw_ribbons() -> void:
	_ribbon_mesh.clear_surfaces()

	if _ages.size() < 2:
		return

	for stream_index in STREAM_OFFSETS.size():
		var stream: PackedVector3Array = _points[stream_index]
		var half_width: float = STREAM_WIDTHS[stream_index]

		_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _ribbon_material)

		for sample in stream.size():
			var freshness: float = clampf(1.0 - _ages[sample] / RIBBON_LIFE, 0.0, 1.0)
			var alpha: float = STREAM_COLOR.a * pow(freshness, 1.3)
			var edge: Color = Color(STREAM_COLOR.r, STREAM_COLOR.g, STREAM_COLOR.b, alpha)
			var offset: Vector3 = _side_axes[sample] * (half_width * freshness)

			_ribbon_mesh.surface_set_color(edge)
			_ribbon_mesh.surface_add_vertex(stream[sample] - offset)
			_ribbon_mesh.surface_set_color(edge)
			_ribbon_mesh.surface_add_vertex(stream[sample] + offset)

		_ribbon_mesh.surface_end()


func _capture_due_ghosts() -> void:
	while _ghost_index < GHOST_MARKS.size() and _elapsed >= GHOST_MARKS[_ghost_index]:
		_spawn_ghost(_ghost_index % GHOST_COUNT)
		_ghost_index += 1


func _spawn_ghost(slot_index: int) -> void:
	var parts: Array[MeshInstance3D] = _find_body_meshes()

	if parts.is_empty():
		return

	var skeleton: Skeleton3D = _model.skeleton()
	var baked: ArrayMesh = _ghost_meshes[slot_index]
	var slot: MeshInstance3D = _ghosts[slot_index]

	baked.clear_surfaces()

	for part in parts:
		_bake_scratch.clear_surfaces()

		var result: ArrayMesh = part.bake_mesh_from_current_skeleton_pose(_bake_scratch)

		if result == null:
			continue

		for surface in result.get_surface_count():
			baked.add_surface_from_arrays(
				result.surface_get_primitive_type(surface), result.surface_get_arrays(surface)
			)

	if baked.get_surface_count() == 0:
		return

	slot.global_transform = skeleton.global_transform
	slot.visible = true
	slot.set_instance_shader_parameter(&"fade", 1.0)
	_ghost_ages[slot_index] = 0.0


## Coleta todas as malhas visíveis de silhueta com pele registrada num esqueleto válido no
## renderizador (em headless o RendererDummy devolve RID inválido e o bake não é chamado; na GPU
## monta a silhueta inteira — cabeça, cabelo, tronco, braços, pernas, botas e armadura vestida).
func _find_body_meshes() -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []

	if not is_instance_valid(_model) or _model.skeleton() == null:
		return parts

	for child in _model.skeleton().get_children():
		var mesh_node: MeshInstance3D = child as MeshInstance3D

		if mesh_node == null or not mesh_node.visible or mesh_node.mesh == null:
			continue

		if mesh_node.skin == null or SKIP_GHOST_PARTS.has(mesh_node.name):
			continue

		if not mesh_node.transform.is_equal_approx(Transform3D.IDENTITY):
			continue

		var skin_ref: SkinReference = mesh_node.get_skin_reference()

		if skin_ref == null or not skin_ref.get_skeleton().is_valid():
			continue

		parts.append(mesh_node)

	return parts


func _age_ghosts(delta: float) -> void:
	for index in GHOST_COUNT:
		if not _ghosts[index].visible:
			continue

		_ghost_ages[index] += delta

		if _ghost_ages[index] >= GHOST_LIFE:
			_ghosts[index].visible = false
		else:
			var left: float = 1.0 - _ghost_ages[index] / GHOST_LIFE

			_ghosts[index].set_instance_shader_parameter(&"fade", pow(left, 1.35))


func _has_live_ghosts() -> bool:
	for ghost in _ghosts:
		if ghost.visible:
			return true

	return false
