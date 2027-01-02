class_name ArmorArms
extends UpperBodyOverlay
## O tronco e os braços da armadura viva num golpe que sai andando (roams, em ArtBook): as pernas
## seguem no passo, para onde a tática a leva (ArmorTactics.roam), e do golpe é só o que está da
## cintura para cima. O tronco ainda procura o herói: o clipe foi feito para ele num rumo (prey_at),
## e correndo o corpo nunca está bem nele. O dono, 31/12: "enquanto correm lançar magias pra tentar
## nos atrasar". Números do Claude, o dono não escolheu.

const NODE: StringName = &"ArmorArms"
## Quanto (rad) o tronco gira no máximo além do que o clipe já o torce, e a que velocidade (rad/s).
const MOST: float = 0.7
const SEEKS: float = 9.0
## Em quanto tempo os braços deixam o passo, trocam de golpe e voltam a ele.
const IN_SECONDS: float = 0.14
const LINK_SECONDS: float = 0.24
const OUT_SECONDS: float = 0.24

var _aim: float = 0.0
## Presos aos ossos de onde sai o tiro: fora dos modificadores, o esqueleto diz a pose do passo, sem
## os braços por cima.
var _grips: Dictionary[StringName, BoneAttachment3D] = {}


## Dá os braços a quem tem um golpe que sai andando.
static func give(body: CreatureBody, moves: Dictionary) -> void:
	var skeleton: Skeleton3D = body._head_skeleton
	var roaming: Array = moves.values().filter(
		func(move: Dictionary) -> bool: return move.has("roams")
	)

	if roaming.is_empty() or skeleton == null or skeleton.has_node(NodePath(NODE)):
		return

	var arms: ArmorArms = ArmorArms.new()
	var feet: Node = skeleton.get_node_or_null(^"Footwork")

	arms.name = NODE
	skeleton.add_child(arms)
	# Depois do quadril e dos pés, antes da capa e do que mais pende do tronco.
	skeleton.move_child(arms, feet.get_index() + 1 if feet != null else 0)

	for move: Dictionary in roaming:
		arms._grip(skeleton, StringName(move["leaves"][0]))


static func of(body: CreatureBody) -> ArmorArms:
	if body._head_skeleton == null:
		return null

	return body._head_skeleton.get_node_or_null(NodePath(NODE)) as ArmorArms


func _grip(skeleton: Skeleton3D, bone: StringName) -> void:
	if _grips.has(bone):
		return

	var grip: BoneAttachment3D = BoneAttachment3D.new()

	skeleton.add_child(grip)
	grip.bone_name = bone
	_grips[bone] = grip


## O ponto preso ao osso, no mundo, com os braços no golpe.
func spot_of(bone: StringName, point: Vector3) -> Vector3:
	return _grips[bone].global_transform * point


## Procura o herói. prey_at: onde o clipe o espera, da frente do corpo para a esquerda (rad).
func seek(creature: Creature, prey_at: float, delta: float) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var bearing: float = StrideTurn.angle_from(creature.global_basis.z, to_prey)

	_aim = move_toward(_aim, clampf(_off(bearing, prey_at), -MOST, MOST), SEEKS * delta)


## Quanto falta do rumo do clipe ao dele, pelo lado por onde ela o olha: virando de frente para de
## costas, ele passa por um ombro só.
static func _off(bearing: float, prey_at: float) -> float:
	var side: float = signf(prey_at)

	if side == 0.0:
		return wrapf(bearing, -PI, PI)

	return wrapf((bearing - prey_at) * side, -PI * 1.5, PI * 0.5) * side


func _first_turn(skeleton: Skeleton3D) -> Quaternion:
	var hips: Transform3D = skeleton.get_bone_global_pose(_bones[_upper_count + 1])
	var turn: Quaternion = hips.basis.get_rotation_quaternion()
	var up: Vector3 = (skeleton.global_basis.inverse() * Vector3.UP).normalized()

	return turn.inverse() * Quaternion(up, _aim) * turn * super(skeleton)
