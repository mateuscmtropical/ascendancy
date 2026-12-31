class_name RoadWalker
extends BeatWalker
## Um viajante: o grupo (RoadCompany) diz a cada quadro onde ele devia estar, e ele vai até lá
## andando, apressa o passo se ficou para trás e para se o herói está na frente. O que leva
## (mochila, cajado) fica preso no corpo. Números do Claude.

const HURRY: float = 1.55
## Metros de atraso que já pedem pressa, e os que se pulam (acordou longe, ninguém viu).
const LAG: float = 2.5
const SNAP: float = 30.0
const REACHED: float = 0.12
const BACK_BONE: StringName = &"spine_03"
const HAND_BONE: StringName = &"hand_r"
## Das costas do osso do peito à mochila, no corpo de pé.
const PACK_AT: Vector3 = Vector3(0.0, 0.1, -0.13)
const GOODS_PATH: String = "res://art/road/%s.gltf"

var is_moving: bool = false

var _pose: StringName = &""


func _ready() -> void:
	if manner == &"":
		manner = &"road"
	super()


## Um passo até target; parado lá, olha para face e fica na pose. Verdade se já chegou.
func go(target: Vector2, face: Vector2, pose: StringName, pace: float, delta: float) -> bool:
	var here: Vector2 = Vector2(global_position.x, global_position.z)
	var way: Vector2 = target - here
	var away: float = way.length()
	var top: float = pace * (HURRY if away > LAG else 1.0)

	if away > SNAP:
		_step_to(Vector3(target.x, global_position.y, target.y))

		return false

	if away < REACHED or _is_blocked(way.normalized()):
		_stand(face - here, idle_animation if away > REACHED else pose, delta)

		return away < REACHED

	walk_speed = top

	if not is_moving:
		is_moving = true
		_pose = &""
		_set_off()

	_pace_walk()
	way = here.move_toward(target, top * delta)
	_turn_to(target - here, delta)
	_step_to(Vector3(way.x, global_position.y, way.y))

	return false


## Vai sentado em alguma coisa que anda (a carroça, o cavalo): at é onde ficam os pés dele.
func ride(at: Transform3D, pose: StringName) -> void:
	is_moving = false
	global_transform = at

	if _pose != pose:
		_pose = pose
		_model.play_animation(pose)


## Põe uma peça de art/road no corpo, no lugar de quem está de pé olhando para +z.
func carry(piece: String, bone: StringName, at: Vector3, turn: float, size: float = 1.0) -> Node3D:
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var load_of: Node3D = (load(GOODS_PATH % piece) as PackedScene).instantiate()

	holder.bone_name = bone
	_model.skeleton().add_child(holder)
	holder.add_child(load_of)
	load_of.global_transform = Transform3D(
		global_basis.orthonormalized() * Basis(Vector3.UP, turn).scaled(Vector3.ONE * size),
		holder.global_position + global_basis.orthonormalized() * at
	)

	return load_of


func _stand(toward: Vector2, pose: StringName, delta: float) -> void:
	is_moving = false
	_turn_to(toward, delta)

	if _pose != pose:
		_pose = pose
		_model.play_animation(pose)


func _turn_to(toward: Vector2, delta: float) -> void:
	if toward.length() > 0.01:
		rotation.y = lerp_angle(
			rotation.y, atan2(toward.x, toward.y), minf(TURN_SPEED * delta, 1.0)
		)
