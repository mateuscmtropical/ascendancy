class_name DashTrail
extends Node3D
## Rastro visual discreto e elegante do dash estilo DMC5 / Genshin Impact:
## - 4 riscos finos e afilados em agulha nas duas pontas com shader gaussiano suave
##   (dash_streak.gdshader), em billboard voltado para a câmera — ZERO barra retangular chapada;
## - 3 ecos translúcidos (afterimages) congelados nas poses distintas da passada;
## - Sopro de poeira e faíscas sutis na largada + poeira de derrapagem na freada.
## Tudo pré-alocado em _ready(); dorme (set_process(false)) fora do dash, sem custo no FPS.

const GHOST_SHADER: Shader = preload("res://art/shaders/dash_ghost.gdshader")
const STREAK_SHADER: Shader = preload("res://art/shaders/dash_streak.gdshader")

const RIBBON_LIFE: float = 0.22
const MAX_SAMPLES: int = 24
const GHOST_COUNT: int = 3
const GHOST_LIFE: float = 0.3
## Captura os 3 ecos em fases DIFERENTES da passada (arrancada, troca de perna e subida).
const GHOST_MARKS: Array[float] = [0.05, 0.135, 0.22]
## 4 riscos finos de vento (ombro esquerdo, ombro direito, cintura e calcanhar).
const STREAM_OFFSETS: Array[Vector3] = [
	Vector3(-0.32, 1.02, -0.06),
	Vector3(0.32, 0.94, -0.06),
	Vector3(-0.08, 0.62, -0.1),
	Vector3(0.06, 0.2, -0.08),
]
## Riscos finos e discretos (meia largura 2,4 a 3,6 cm), afilando a zero nas duas pontas.
const STREAM_WIDTHS: Array[float] = [0.028, 0.026, 0.036, 0.024]
const STREAM_ALPHAS: Array[float] = [0.56, 0.52, 0.62, 0.48]
const DUST_PUFFS: int = 12
const DUST_LIFETIME: float = 0.38
const DUST_SIZE: float = 0.34
const SPARK_COUNT: int = 12
const SPARK_LIFETIME: float = 0.32
const SKIP_GHOST_PARTS: Array[StringName] = [&"Eyes", &"Eyebrows"]

var _hero: Node3D
var _model: CharacterModel
var _active: bool = false
var _elapsed: float = 0.0
var _ghost_index: int = 0
var _direction: Vector3 = Vector3.FORWARD

## Riscos finos de vento num único ImmediateMesh com shader afilado (dash_streak.gdshader).
var _ribbon_node: MeshInstance3D = MeshInstance3D.new()
var _ribbon_mesh: ImmediateMesh = ImmediateMesh.new()
var _ribbon_material: ShaderMaterial = ShaderMaterial.new()
var _points: Array[PackedVector3Array] = []
var _ages: PackedFloat32Array = PackedFloat32Array()

## Ecos translúcidos pré-alocados da silhueta do herói.
var _ghost_material: ShaderMaterial = ShaderMaterial.new()
var _ghosts: Array[MeshInstance3D] = []
var _ghost_meshes: Array[ArrayMesh] = []
var _ghost_ages: PackedFloat32Array = PackedFloat32Array()
var _bake_scratch: ArrayMesh = ArrayMesh.new()

## Poeira e faíscas sutis na largada / freada.
var _dust: CPUParticles3D
var _sparks: CPUParticles3D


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
	_sparks = _build_sparks()
	add_child(_sparks)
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
	_kick_sparks()
	set_process(true)


## Poeira de derrapagem no pé dianteiro ao frear no final do dash sem direcional.
func brake_dust() -> void:
	if not is_instance_valid(_hero) or _dust == null:
		return

	_dust.global_position = _hero.global_position + _direction * 0.35 + Vector3.UP * 0.12
	_dust.direction = (_direction * 0.75 + Vector3.UP * 0.55).normalized()
	_dust.restart()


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
	_ribbon_material.shader = STREAK_SHADER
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
	grows.max_value = 1.9
	grows.add_point(Vector2(0.0, 0.45))
	grows.add_point(Vector2(1.0, 1.9))
	thins.set_color(0, Color(0.7, 0.66, 0.6, 0.78))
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
	burst.spread = 40.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.2
	burst.gravity = Vector3.UP * 0.45
	burst.damping_min = 2.8
	burst.damping_max = 4.2
	burst.angle_min = -180.0
	burst.angle_max = 180.0
	burst.scale_amount_curve = grows
	burst.color_ramp = thins

	return burst


func _build_sparks() -> CPUParticles3D:
	var sparks: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var thins: Gradient = Gradient.new()

	quad.size = Vector2(0.06, 0.06)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	thins.set_color(0, Color(0.65, 0.94, 1.0, 0.85))
	thins.set_color(1, Color(0.24, 0.62, 0.96, 0.0))
	sparks.top_level = true
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	sparks.amount = SPARK_COUNT
	sparks.lifetime = SPARK_LIFETIME
	sparks.local_coords = false
	sparks.mesh = quad
	sparks.material_override = mat
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.spread = 48.0
	sparks.initial_velocity_min = 2.4
	sparks.initial_velocity_max = 5.2
	sparks.gravity = Vector3.UP * 0.35
	sparks.damping_min = 3.5
	sparks.damping_max = 5.0
	sparks.color_ramp = thins

	return sparks


func _kick_dust() -> void:
	if not is_instance_valid(_hero) or _dust == null:
		return

	_dust.global_position = _hero.global_position + Vector3.UP * 0.14
	_dust.direction = (Vector3.UP * 0.42 - _direction).normalized()
	_dust.restart()


func _kick_sparks() -> void:
	if not is_instance_valid(_hero) or _sparks == null:
		return

	_sparks.global_position = _hero.global_position + Vector3.UP * 0.65
	_sparks.direction = (Vector3.UP * 0.25 - _direction).normalized()
	_sparks.restart()


func _clear_ribbons() -> void:
	_ages.clear()

	for stream in _points:
		stream.clear()


func _sample_ribbons() -> void:
	if not is_instance_valid(_hero):
		return

	var basis_ref: Basis = Basis.looking_at(-_direction, Vector3.UP)
	var origin: Vector3 = _hero.global_position

	for index in STREAM_OFFSETS.size():
		_points[index].append(origin + basis_ref * STREAM_OFFSETS[index])

	_ages.append(0.0)


func _age_ribbons(delta: float) -> void:
	for index in _ages.size():
		_ages[index] += delta

	var excess: int = _ages.size() - MAX_SAMPLES

	while not _ages.is_empty() and (_ages[0] >= RIBBON_LIFE or excess > 0):
		_ages.remove_at(0)

		for stream in _points:
			stream.remove_at(0)

		excess -= 1


## Riscos finos afilados nas duas pontas (sin(u * PI)) e com shader gaussiano suave em UV.y:
## desaparece suavemente nas bordas e pontas sem nunca formar barra retangular.
func _draw_ribbons() -> void:
	_ribbon_mesh.clear_surfaces()

	if _ages.size() < 2:
		return

	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam_pos: Vector3 = camera.global_position if camera != null else Vector3(0.0, 2.0, 5.0)
	var count: int = _ages.size()

	for stream_index in STREAM_OFFSETS.size():
		var stream: PackedVector3Array = _points[stream_index]
		var half_width: float = STREAM_WIDTHS[stream_index]
		var peak_alpha: float = STREAM_ALPHAS[stream_index]

		_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _ribbon_material)

		for sample in count:
			var pt: Vector3 = stream[sample]
			var tangent: Vector3 = (
				stream[sample] - stream[sample - 1]
				if sample > 0
				else stream[sample + 1] - stream[sample]
			)
			if tangent.length_squared() < 0.00001:
				tangent = _direction

			var to_cam: Vector3 = (cam_pos - pt).normalized()
			var side: Vector3 = to_cam.cross(tangent).normalized()
			if side.length_squared() < 0.01:
				side = Vector3.UP

			var along: float = float(sample) / float(count - 1)
			var freshness: float = clampf(1.0 - _ages[sample] / RIBBON_LIFE, 0.0, 1.0)
			# Perfil em fuso/agulha: fecha a 0 na cauda e na ponta dianteira!
			var taper: float = pow(sin(along * PI), 0.7) * freshness
			var offset: Vector3 = side * (half_width * taper)
			var tint: Color = Color(1.0, 1.0, 1.0, peak_alpha * freshness)

			_ribbon_mesh.surface_set_color(tint)
			_ribbon_mesh.surface_set_uv(Vector2(along, 0.0))
			_ribbon_mesh.surface_add_vertex(pt - offset)
			_ribbon_mesh.surface_set_color(tint)
			_ribbon_mesh.surface_set_uv(Vector2(along, 1.0))
			_ribbon_mesh.surface_add_vertex(pt + offset)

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

			_ghosts[index].set_instance_shader_parameter(&"fade", pow(left, 1.3))


func _has_live_ghosts() -> bool:
	for ghost in _ghosts:
		if ghost.visible:
			return true

	return false
