class_name BoitataHide
extends StaticBody3D
## Couro do Boitatá para a física e para as magias: uma fila de esferas ao longo do corpo. O
## jogador esbarra (camada de NPC), a bola de fogo e a mira acertam (camada do que quebra), a
## câmera atravessa. Também ouve os golpes do mundo (grupo world_impact de Destruction.strike) e
## avisa quanta energia chegou ao corpo. As esferas andam poucas vezes por segundo e só com o
## jogador perto: mexer forma de corpo parado todo quadro custa caro.

signal struck(energy: float, origin: Vector3)

const NPC_LAYER: int = 1 << 2
const HIDE_LAYERS: int = NPC_LAYER | Destruction.BREAKABLE_LAYER
## Uma esfera a cada tantos ossos da espinha.
const BONES_PER_SPHERE: int = 2
const RADIUS_SHARE: float = 1.05
const REFRESH_SECONDS: float = 0.1
## O golpe mede a energia no meio do osso; o couro fica a um raio dali.
const HIT_REACH_SHARE: float = 1.0

var _spheres: Array[CollisionShape3D] = []
var _bones: PackedInt32Array = PackedInt32Array()
var _radii: PackedFloat32Array = PackedFloat32Array()
var _seconds_to_refresh: float = 0.0
var _is_solid: bool = true


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	collision_layer = HIDE_LAYERS
	collision_mask = 0
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


## Cria as esferas: uma a cada BONES_PER_SPHERE ossos, do raio do corpo ali (heights = meia altura).
func wrap(heights: PackedFloat32Array) -> void:
	for bone in range(0, heights.size(), BONES_PER_SPHERE):
		var sphere: CollisionShape3D = CollisionShape3D.new()
		var shape: SphereShape3D = SphereShape3D.new()

		shape.radius = heights[bone] * RADIUS_SHARE
		sphere.shape = shape
		add_child(sphere)
		_spheres.append(sphere)
		_bones.append(bone)
		_radii.append(shape.radius)


## Leva as esferas para onde os ossos estão (no máximo a cada REFRESH_SECONDS).
func follow(positions: PackedVector3Array, delta: float) -> void:
	_seconds_to_refresh -= delta

	if _seconds_to_refresh > 0.0 or not _is_solid:
		return

	_seconds_to_refresh = REFRESH_SECONDS

	for index in _spheres.size():
		_spheres[index].position = positions[_bones[index]]


## Longe do jogador o couro some da física.
func set_solid(is_solid: bool) -> void:
	if is_solid == _is_solid:
		return

	_is_solid = is_solid
	process_mode = Node.PROCESS_MODE_INHERIT if is_solid else Node.PROCESS_MODE_DISABLED


## Energia que o golpe entrega ao ponto do corpo mais atingido.
func energy_reaching(impact: Impact) -> float:
	var strongest: float = 0.0

	for index in _spheres.size():
		var center: Vector3 = _spheres[index].position
		var toward_hit: Vector3 = impact.nearest_point_to(center) - center
		var reach: float = minf(toward_hit.length(), _radii[index] * HIT_REACH_SHARE)
		var surface: Vector3 = center + toward_hit.normalized() * reach

		strongest = maxf(strongest, impact.energy_at(surface))

	return strongest


## O golpe do próprio dono (a mordida) não o fere.
func take_world_impact(impact: Impact, context: Node3D) -> void:
	var energy: float = energy_reaching(impact)

	if energy > 0.0 and context != get_parent():
		struck.emit(energy, impact.origin)
