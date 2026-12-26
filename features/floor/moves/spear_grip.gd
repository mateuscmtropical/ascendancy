class_name SpearGrip
extends SkeletonModifier3D
## A lança tem 80 cm atrás da mão e o tridente acrescenta 32 cm à frente.
## Inclina o pulso só quando a haste sairia do espaço livre. Depois da mistura
## dos clipes, para cobrir também a emenda entre dois golpes diferentes.

@export_range(0.02, 0.18, 0.01) var ground_margin: float = 0.16
@export_range(0.12, 0.26, 0.01) var face_margin: float = 0.2

const TIP: float = 1.28 + 0.32
const BUTT: float = 0.8

var _hand: int
var _head: int
var _face: Vector3


func _skeleton_changed(_old: Skeleton3D, skeleton: Skeleton3D) -> void:
	if skeleton == null:
		return

	_hand = skeleton.find_bone(WeaponHands.MAIN_BONE)
	_head = skeleton.find_bone("Head")
	_face = skeleton.get_bone_global_rest(_head).basis.inverse() * Vector3(0, 0.09, 0.035)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var hand := skeleton.get_bone_global_pose(_hand)
	var grip := hand * WeaponHands.MAIN_GRIP_OFFSET
	var way := hand.basis.z.normalized()
	var face := skeleton.get_bone_global_pose(_head) * _face
	var next := _clear_face(way, face - grip)
	var height := maxf(grip.y - ground_margin, 0.0)
	var pitch := clampf(next.y, -height / TIP, height / BUTT)

	if not is_equal_approx(pitch, next.y):
		var flat := Vector3(next.x, 0, next.z).normalized()

		if flat.is_zero_approx():
			flat = Vector3.BACK

		next = flat * sqrt(1.0 - pitch * pitch) + Vector3.UP * pitch

	if not way.is_equal_approx(next):
		hand.basis = Basis(Quaternion(way, next)) * hand.basis
		skeleton.set_bone_global_pose(_hand, hand)


## Afasta o eixo da haste até a tangente à esfera do rosto, sem mudar a pegada.
func _clear_face(way: Vector3, offset: Vector3) -> Vector3:
	var along := offset.dot(way)
	var away := way * along - offset

	if away.length_squared() >= face_margin * face_margin or along < -BUTT or along > TIP:
		return way

	if away.is_zero_approx():
		away = way.cross(Vector3.RIGHT)
		if away.is_zero_approx():
			away = Vector3.UP

	var distance := maxf(offset.length(), face_margin)
	var angle := (
		asin(minf(1.0, face_margin / distance)) - asin(minf(1.0, away.length() / distance))
	)

	return way.rotated(way.cross(away).normalized(), signf(along) * angle)
