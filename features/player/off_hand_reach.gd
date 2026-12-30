class_name OffHandReach
extends SkeletonModifier3D
## Acerto da mão esquerda nos clipes de duas mãos para a arma que não tem cabo de espada: os
## clipes põem a esquerda logo abaixo da direita; aqui o braço esquerdo é resolvido de novo (dois
## ossos) com o pulso `shift` metros adiante no eixo da arma (o +Z do osso da mão direita,
## WeaponHands.MAIN_GRIP_BASIS), a mão com o giro que o clipe deu. Criado pelo TwoHandGrip.

const UPPER_BONE: StringName = &"upperarm_l"
const LOWER_BONE: StringName = &"lowerarm_l"
const HAND_BONE: StringName = &"hand_l"

## Quanto o pulso anda no eixo da arma (m): para a lâmina se positivo.
var shift: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var upper: int = skeleton.find_bone(UPPER_BONE)
	var lower: int = skeleton.find_bone(LOWER_BONE)
	var hand: int = skeleton.find_bone(HAND_BONE)
	var main: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(WeaponHands.MAIN_BONE))
	var shoulder: Transform3D = skeleton.get_bone_global_pose(upper)
	var elbow: Transform3D = skeleton.get_bone_global_pose(lower)
	var wrist: Transform3D = skeleton.get_bone_global_pose(hand)
	var target: Vector3 = wrist.origin + main.basis.z.normalized() * shift
	var upper_length: float = shoulder.origin.distance_to(elbow.origin)
	var lower_length: float = elbow.origin.distance_to(wrist.origin)
	var bent: Vector3 = bend_point(
		shoulder.origin, target, upper_length, lower_length, elbow.origin
	)
	var reached: Vector3 = bent + (target - bent).normalized() * lower_length

	shoulder.basis = _turned(shoulder.basis, elbow.origin - shoulder.origin, bent - shoulder.origin)
	elbow.basis = _turned(elbow.basis, wrist.origin - elbow.origin, reached - bent)
	skeleton.set_bone_global_pose(upper, shoulder)
	skeleton.set_bone_global_pose(lower, Transform3D(elbow.basis, bent))
	skeleton.set_bone_global_pose(hand, Transform3D(wrist.basis, reached))


## O cotovelo de um braço de dois ossos da raiz ao alvo, dobrado para o lado de `toward`.
static func bend_point(
	root: Vector3, target: Vector3, first: float, second: float, toward: Vector3
) -> Vector3:
	var reach: Vector3 = target - root
	var distance: float = clampf(reach.length(), absf(first - second) + 0.001, first + second)
	var along: Vector3 = reach.normalized()
	var ahead: float = (first * first - second * second + distance * distance) / (2.0 * distance)
	var out: float = sqrt(maxf(first * first - ahead * ahead, 0.0))
	var side: Vector3 = (toward - root) - along * (toward - root).dot(along)

	return root + along * ahead + side.normalized() * out


## A base girada pelo menor giro que leva a direção `from` à direção `to`.
static func _turned(basis: Basis, from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized())) * basis
