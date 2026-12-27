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
## A altura do chão no mundo: os elos se deitam nele em vez de entrar. -INF: não há chão.
var ground: float = -INF

var _skeleton: Skeleton3D
## Para onde os elos apontam no modelo parado.
var _axis: Vector3
var _base: Basis
var _rests: Array[Basis] = []
var _link: float = 0.0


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

	if links > 1:
		_link = root.distance_to(skeleton.get_bone_global_rest(bones[1]).origin)

	out = Vector3(root.x, 0.0, root.z).normalized()


## facing: o corpo no mundo; swift: a rapidez do primeiro elo; lag: o que cada elo seguinte perde.
func follow(
	facing: Basis, wishes: PackedVector3Array, delta: float, swift: float, lag: float
) -> void:
	var back: Basis = facing.inverse()
	var above: Basis = _base
	var long: float = _link * _skeleton.global_basis.get_scale().y
	var height: float = INF

	if ground > -INF:
		height = _skeleton.to_global(_skeleton.get_bone_global_pose(bones[0]).origin).y - ground

	for link in bones.size():
		var pull: float = 1.0 - exp(-delta * swift / (1.0 + lag * link))
		var way: Vector3 = ways[link].lerp(facing * wishes[link].normalized(), pull)
		var now: Basis

		way = way.normalized() if way.length() > 0.01 else facing * _axis

		if height + way.y * long < 0.0:
			way = _laid(way, -height / long)

		height += way.y * long
		ways[link] = way
		now = Basis(_turn_to(back * way)) * _rests[link]
		_skeleton.set_bone_pose_rotation(
			bones[link], (above.inverse() * now).get_rotation_quaternion()
		)
		above = now


## O mesmo rumo, descendo só até o chão.
static func _laid(way: Vector3, drop: float) -> Vector3:
	var down: float = clampf(drop, -1.0, 1.0)
	var flat: Vector3 = Vector3(way.x, 0.0, way.z)

	if flat.length_squared() < 0.0001:
		flat = Vector3.BACK

	return flat.normalized() * sqrt(1.0 - down * down) + Vector3.UP * down


## Um ponto preso ao elo link, along metros além da raiz dele: onde o rastro do golpe se segura.
func mark(link: int, along: float) -> Node3D:
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var point: Node3D = Node3D.new()

	holder.bone_idx = bones[link]
	_skeleton.add_child(holder)
	holder.add_child(point)
	point.position = _rests[link].inverse() * _axis * along

	return point


func _turn_to(way: Vector3) -> Quaternion:
	if way.dot(_axis) < -0.999:
		return Quaternion(Vector3.RIGHT, PI)

	return Quaternion(_axis, way)
