class_name ButterflySwarm
extends MultiMeshInstance3D
## Borboletas de dia em volta do foco: cada uma tem um ponto de casa no chão (achado por um raio
## para baixo) e passeia em volta dele no shader (art/shaders/butterfly.gdshader). A que fica longe
## demais do foco muda de casa para um anel em volta dele. De noite somem todas.

const SHADER: Shader = preload("res://art/shaders/butterfly.gdshader")
const COUNT: int = 22
## Anel onde a casa nova é sorteada e distância em que a casa velha é largada.
const RING_NEAR: float = 3.0
const RING_FAR: float = 24.0
const LEAVE_DISTANCE: float = 32.0
const REFRESH_SECONDS: float = 0.35
## Altura do voo acima do chão e de onde o raio procura o chão.
const FLIGHT_HEIGHT: Vector2 = Vector2(0.5, 1.6)
const RAY_HEIGHT: float = 40.0
const RAY_DEPTH: float = 80.0
## 30% menor que antes: grande, de perto lia como papel voando (relatório de 2026-12-09, A10).
const WING_SPAN: float = 0.14
const WING_DEPTH: float = 0.17
## Folga da caixa da malha: o voo passeia uns metros em volta da casa.
const WANDER_ROOM: float = 3.5
## Mais luz do sol que isto = dia, há borboletas.
const MIN_SUNLIGHT: float = 0.3
const WORLD_MASK: int = 1
const WING_COLORS: PackedColorArray = [
	Color("#F59A3A"),
	Color("#FFD84A"),
	Color("#FFF6E8"),
	Color("#6FA8F0"),
	Color("#F29BC4"),
	Color("#B98AF2"),
]
const HIDDEN: Transform3D = Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var focus: Node3D
var day_night: DayNightCycle

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _homes: PackedVector3Array = PackedVector3Array()
var _has_home: PackedByteArray = PackedByteArray()
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _refresh_left: float = 0.11


func _ready() -> void:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_random.randomize()
	_ray.collision_mask = WORLD_MASK
	_homes.resize(COUNT)
	_has_home.resize(COUNT)
	multimesh = _build_multimesh()


func _process(delta: float) -> void:
	_refresh_left -= delta

	if _refresh_left > 0.0 or focus == null:
		return

	_refresh_left = REFRESH_SECONDS
	visible = is_daytime()

	if visible:
		move_far_homes(focus.global_position)


func is_daytime() -> bool:
	return day_night == null or day_night.sunlight > MIN_SUNLIGHT


## Quem ficou longe de `center` (ou ainda não tem casa) ganha casa nova no anel em volta dele.
func move_far_homes(center: Vector3) -> void:
	for index in COUNT:
		if _has_home[index] and _homes[index].distance_to(center) < LEAVE_DISTANCE:
			continue

		_settle(index, center)


func home_of(index: int) -> Vector3:
	return _homes[index]


func has_home(index: int) -> bool:
	return _has_home[index] == 1


## Ponto sorteado no anel em volta de `center`, no plano (a altura vem do chão depois).
static func ring_point(center: Vector3, random: RandomNumberGenerator) -> Vector3:
	var angle: float = random.randf() * TAU
	var distance: float = sqrt(random.randf_range(RING_NEAR * RING_NEAR, RING_FAR * RING_FAR))

	return center + Vector3(cos(angle), 0.0, sin(angle)) * distance


func _settle(index: int, center: Vector3) -> void:
	var spot: Vector3 = ring_point(center, _random)
	var ground: Vector3 = _ground_below(spot, center.y)

	if not ground.is_finite():
		multimesh.set_instance_transform(index, HIDDEN)
		_has_home[index] = 0
		return

	_homes[index] = ground + Vector3.UP * _random.randf_range(FLIGHT_HEIGHT.x, FLIGHT_HEIGHT.y)
	_has_home[index] = 1
	multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, _homes[index]))


## Chão (camada do mundo) embaixo do ponto; INF se não há chão com colisão ali.
func _ground_below(spot: Vector3, reference_height: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = (
		get_world_3d().direct_space_state if is_inside_tree() else null
	)
	var hit: Dictionary

	if space == null:
		return Vector3.INF

	_ray.from = Vector3(spot.x, reference_height + RAY_HEIGHT, spot.z)
	_ray.to = Vector3(spot.x, reference_height - RAY_DEPTH, spot.z)
	hit = space.intersect_ray(_ray)

	if hit.is_empty():
		return Vector3.INF

	return hit["position"]


func _build_multimesh() -> MultiMesh:
	var swarm: MultiMesh = MultiMesh.new()

	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.use_custom_data = true
	swarm.mesh = _build_wings()
	swarm.instance_count = COUNT

	for index in COUNT:
		var color: Color = WING_COLORS[_random.randi() % WING_COLORS.size()]

		color.a = _random.randf()
		swarm.set_instance_custom_data(index, color)
		swarm.set_instance_transform(index, HIDDEN)

	return swarm


## Duas asas presas no eixo x = 0: a da esquerda com UV.x de 0 a 0,5, a da direita de 0,5 a 1.
func _build_wings() -> ArrayMesh:
	var wings: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	var front: float = -WING_DEPTH * 0.5
	var back: float = WING_DEPTH * 0.5

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(
		[
			Vector3(-WING_SPAN, 0, front),
			Vector3(0, 0, front),
			Vector3(0, 0, back),
			Vector3(-WING_SPAN, 0, back),
			Vector3(WING_SPAN, 0, front),
			Vector3(WING_SPAN, 0, back),
		]
	)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(
		[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(
		[
			Vector2(0, 0),
			Vector2(0.5, 0),
			Vector2(0.5, 1),
			Vector2(0, 1),
			Vector2(1, 0),
			Vector2(1, 1)
		]
	)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 1, 4, 5, 1, 5, 2])
	wings.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	wings.custom_aabb = AABB(Vector3.ONE * -WANDER_ROOM, Vector3.ONE * WANDER_ROOM * 2.0)

	return wings
