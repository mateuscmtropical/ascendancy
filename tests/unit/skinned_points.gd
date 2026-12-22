class_name SkinnedPoints
extends RefCounted
## Os pontos de uma malha skinada onde eles estão agora no esqueleto, contados no processador, para
## teste medir uma peça contra a outra em movimento.

## O que conta como costas da peça em repouso (m, atrás do osso do quadril; o modelo olha para +Z).
const BACK: float = -0.03
## Ossos do que fica por fora da capa por desenho: ombreiras com as lanças e a gola de pontas.
const OUTSIDE: Array[String] = ["clavicle", "upperarm", "neck"]

var _skeleton: Skeleton3D
var _bones: PackedInt32Array = PackedInt32Array()
var _binds: Array[Transform3D] = []
var _spots: PackedVector3Array = PackedVector3Array()
var _slots: PackedInt32Array = PackedInt32Array()
var _weights: PackedFloat32Array = PackedFloat32Array()
var _faces: PackedInt32Array = PackedInt32Array()
var _per_point: int = 4
var _main_slots: PackedInt32Array = PackedInt32Array()


## stride: um ponto a cada tantos; is_back_only: só os das costas da peça em repouso, sem ombros nem
## gola (OUTSIDE).
func _init(mesh: MeshInstance3D, skeleton: Skeleton3D, stride: int, is_back_only: bool) -> void:
	_skeleton = skeleton

	for bind in mesh.skin.get_bind_count():
		var bone_name: String = mesh.skin.get_bind_name(bind)

		_binds.append(mesh.skin.get_bind_pose(bind))
		_bones.append(
			mesh.skin.get_bind_bone(bind) if bone_name.is_empty() else skeleton.find_bone(bone_name)
		)

	for surface in mesh.mesh.get_surface_count():
		_take(mesh.mesh.surface_get_arrays(surface), stride, is_back_only)


## Os índices dos cantos dos triângulos (só com stride 1 e a peça inteira).
func faces() -> PackedInt32Array:
	return _faces


func now() -> PackedVector3Array:
	var placed: PackedVector3Array = PackedVector3Array()
	var moves: Array[Transform3D] = []

	for bind in _binds.size():
		moves.append(_skeleton.get_bone_global_pose(_bones[bind]) * _binds[bind])

	placed.resize(_spots.size())

	for corner in _slots.size():
		var point: int = floori(float(corner) / _per_point)

		if _weights[corner] > 0.0:
			placed[point] += moves[_slots[corner]] * _spots[point] * _weights[corner]

	return placed


## Para onde a frente do corpo aponta em cada ponto agora, girada com o osso que mais o puxa.
func ahead() -> PackedVector3Array:
	var turned: PackedVector3Array = PackedVector3Array()
	var ways: Array[Vector3] = []

	for bone in _bones:
		var turn: Basis = (
			_skeleton.get_bone_global_pose(bone).basis
			* _skeleton.get_bone_global_rest(bone).basis.inverse()
		)

		ways.append((turn * Vector3.BACK).normalized())

	for slot in _main_slots:
		turned.append(ways[slot])

	return turned


func _take(arrays: Array, stride: int, is_back_only: bool) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var slots: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var first: int = _spots.size()

	_per_point = floori(float(slots.size()) / points.size())

	for index in arrays[Mesh.ARRAY_INDEX]:
		_faces.append(first + index)

	for index in range(0, points.size(), stride):
		var from: int = index * _per_point
		var main_slot: int = _strongest(slots, weights, from)

		if is_back_only and (points[index].z > BACK or _is_outside(main_slot)):
			continue

		_main_slots.append(main_slot)
		_spots.append(points[index])
		_slots.append_array(slots.slice(from, from + _per_point))
		_weights.append_array(weights.slice(from, from + _per_point))


func _strongest(slots: PackedInt32Array, weights: PackedFloat32Array, from: int) -> int:
	var own: Array = Array(weights.slice(from, from + _per_point))

	return slots[from + own.find(own.max())]


func _is_outside(slot: int) -> bool:
	var bone_name: String = _skeleton.get_bone_name(_bones[slot])

	return OUTSIDE.any(bone_name.begins_with)
