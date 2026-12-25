class_name LeafFall
extends Node3D
## Folhas e pétalas caindo das copas mais perto do foco: um punhado de emissores (GPUParticles3D)
## que mudam de árvore conforme o jogador anda. A folha rodopia no shader
## (art/shaders/falling_leaf.gdshader) e o vento leva de lado com turbulência.

const LEAF_SHADER: Shader = preload("res://art/shaders/falling_leaf.gdshader")
const EMITTER_COUNT: int = 6
## Só árvores até esta distância (no plano) ganham folhas caindo.
const REACH: float = 45.0
const REFRESH_SECONDS: float = 0.5
const LEAVES_PER_EMITTER: int = 24
const LEAF_LIFETIME: float = 8.0
## Raio de copa que solta todas as folhas do emissor; copa menor solta menos.
const FULL_CROWN_RADIUS: float = 7.0
const MIN_AMOUNT_RATIO: float = 0.35
const LEAF_SIZE: Vector2 = Vector2(0.24, 0.16)
const WIND: Vector3 = Vector3(0.35, 0.0, 0.15)
## Cores da folha (clara, escura) por tipo, da paleta da style bible.
const COLORS_BY_LEAF: Dictionary[TreeCrowns.Leaf, PackedColorArray] = {
	TreeCrowns.Leaf.GREEN: [Color("#9ED46F"), Color("#3F8A50")],
	TreeCrowns.Leaf.OLD: [Color("#D9C35A"), Color("#7E9A45")],
	TreeCrowns.Leaf.PETAL_PINK: [Color("#F6C6D8"), Color("#D97FA6")],
	TreeCrowns.Leaf.PETAL_YELLOW: [Color("#FBE38A"), Color("#E3A93A")],
}

var crowns: TreeCrowns
var focus: Node3D

var _emitters: Array[GPUParticles3D] = []
## Copa em que cada emissor está pendurado (INF = nenhuma).
var _hung_crowns: PackedVector4Array = PackedVector4Array()
var _materials_by_leaf: Dictionary[TreeCrowns.Leaf, ShaderMaterial] = {}
var _refresh_left: float = 0.17


func _ready() -> void:
	var leaf_mesh: QuadMesh = QuadMesh.new()

	leaf_mesh.size = LEAF_SIZE

	for leaf: TreeCrowns.Leaf in COLORS_BY_LEAF:
		_materials_by_leaf[leaf] = _build_leaf_material(COLORS_BY_LEAF[leaf])

	for index in EMITTER_COUNT:
		_emitters.append(_build_emitter(leaf_mesh))
		_hung_crowns.append(Vector4.INF)


func _process(delta: float) -> void:
	_refresh_left -= delta

	if _refresh_left > 0.0 or focus == null or crowns == null:
		return

	_refresh_left = REFRESH_SECONDS
	hang_on_nearest_crowns(focus.global_position)


## Pendura cada emissor numa das copas mais perto; os que sobram param.
func hang_on_nearest_crowns(point: Vector3) -> void:
	var found: int = crowns.nearest(point, EMITTER_COUNT, REACH)

	for index in EMITTER_COUNT:
		_hang_emitter(_emitters[index], index, found)


func active_emitter_count() -> int:
	var count: int = 0

	for emitter in _emitters:
		count += int(emitter.emitting)

	return count


func emitter_at(index: int) -> GPUParticles3D:
	return _emitters[index]


func _hang_emitter(emitter: GPUParticles3D, index: int, found: int) -> void:
	var crown: Vector4
	var process: ParticleProcessMaterial = emitter.process_material

	if index >= found:
		emitter.emitting = false
		return

	crown = crowns.found_crown(index)
	emitter.material_override = _materials_by_leaf[crowns.found_leaf(index)]
	emitter.amount_ratio = clampf(crown.w / FULL_CROWN_RADIUS, MIN_AMOUNT_RATIO, 1.0)

	emitter.emitting = true

	if _hung_crowns[index].is_equal_approx(crown):
		return

	_hung_crowns[index] = crown
	emitter.global_position = Vector3(crown.x, crown.y, crown.z)
	process.emission_box_extents = Vector3(crown.w * 0.7, 0.8, crown.w * 0.7)


func _build_emitter(leaf_mesh: QuadMesh) -> GPUParticles3D:
	var emitter: GPUParticles3D = GPUParticles3D.new()

	emitter.amount = LEAVES_PER_EMITTER
	emitter.lifetime = LEAF_LIFETIME
	emitter.preprocess = LEAF_LIFETIME
	emitter.local_coords = false
	emitter.emitting = false
	emitter.draw_pass_1 = leaf_mesh
	emitter.process_material = _build_process_material()
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 16, 24))
	emitter.visibility_range_end = REACH + 15.0
	add_child(emitter)

	return emitter


func _build_process_material() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var shrink: CurveTexture = CurveTexture.new()
	var curve: Curve = Curve.new()

	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.06, 1.0))
	curve.add_point(Vector2(0.82, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	shrink.curve = curve
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.direction = WIND.normalized()
	process.spread = 40.0
	process.initial_velocity_min = 0.1
	process.initial_velocity_max = 0.5
	process.gravity = Vector3(WIND.x, -0.9, WIND.z)
	process.damping_min = 0.5
	process.damping_max = 0.9
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.4
	process.turbulence_noise_scale = 3.0
	process.turbulence_noise_speed_random = 0.4
	process.turbulence_influence_min = 0.08
	process.turbulence_influence_max = 0.18
	process.scale_min = 0.7
	process.scale_max = 1.3
	process.scale_curve = shrink

	return process


func _build_leaf_material(colors: PackedColorArray) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = LEAF_SHADER
	material.set_shader_parameter(&"light_color", colors[0])
	material.set_shader_parameter(&"dark_color", colors[1])

	return material
