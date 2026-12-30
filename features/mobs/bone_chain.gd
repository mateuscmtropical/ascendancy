class_name BoneChain
extends RefCounted
## Uma corrente de ossos sem animação gravada (tentáculo, corpo de verme): cada elo persegue uma
## direção e atrasa mais quanto mais longe da raiz. O corpo diz para onde cada elo quer apontar
## (wishes); a direção de agora fica guardada no mundo, então girar ou correr deixa a ponta para
## trás sozinho.

var bones: PackedInt32Array = []
## Para onde a raiz fica, vista do meio do corpo, no chão.
var out: Vector3
## Aonde cada elo aponta agora, no mundo.
var ways: PackedVector3Array = []

var _skeleton: Skeleton3D
## Para onde os elos apontam no modelo parado.
var _axis: Vector3
var _base: Basis
var _rests: Array[Basis] = []


## Os ossos tag0, tag1... até tag(links - 1), filhos de parent, apontados para axis no repouso.
func _init(skeleton: Skeleton3D, tag: String, links: int, parent: String, axis: Vector3) -> void:
	var root: Vector3

	_skeleton = skeleton
	_axis = axis
	_base = skeleton.get_bone_global_rest(skeleton.find_bone(parent)).basis.orthonormalized()

	for link in links:
		bones.append(skeleton.find_bone(tag + str(link)))
		ways.append(axis)
		_rests.append(skeleton.get_bone_global_rest(bones[link]).basis.orthonormalized())

	root = skeleton.get_bone_global_rest(bones[0]).origin
	out = Vector3(root.x, 0.0, root.z).normalized()


## facing: o corpo no mundo; swift: a rapidez do primeiro elo; lag: o que cada elo seguinte perde.
func follow(
	facing: Basis, wishes: PackedVector3Array, delta: float, swift: float, lag: float
) -> void:
	var back: Basis = facing.inverse()
	var above: Basis = _base

	for link in bones.size():
		var pull: float = 1.0 - exp(-delta * swift / (1.0 + lag * link))
		var way: Vector3 = ways[link].lerp(facing * wishes[link].normalized(), pull)
		var now: Basis

		way = way.normalized() if way.length() > 0.01 else facing * _axis
		ways[link] = way
		now = Basis(_turn_to(back * way)) * _rests[link]
		_skeleton.set_bone_pose_rotation(
			bones[link], (above.inverse() * now).get_rotation_quaternion()
		)
		above = now


func _turn_to(way: Vector3) -> Quaternion:
	if way.dot(_axis) < -0.999:
		return Quaternion(Vector3.RIGHT, PI)

	return Quaternion(_axis, way)
