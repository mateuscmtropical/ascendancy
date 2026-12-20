class_name CameraPairFraming
extends RefCounted
## Enquadramento do par em combate (PlayerCamera): abre o ombro só o necessário para a folga
## PAIR_GAP e reutiliza os objetos de consulta de física entre quadros.

var _camera: Node3D
var _pitch: Node3D
var _spring_arm: SpringArm3D
var _shoulder_length: float = 0.0
var _shoulder_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _back_cast: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _query_count: int = 0


func setup(camera: Node3D, pitch: Node3D, spring_arm: SpringArm3D, shoulder_length: float) -> void:
	_camera = camera
	_pitch = pitch
	_spring_arm = spring_arm
	_shoulder_length = shoulder_length


func set_excluded_body(body_rid: RID) -> void:
	var excluded: Array[RID] = [body_rid]

	_shoulder_ray.exclude = excluded
	_back_cast.exclude = excluded


## Quantas consultas de física (raio ou cast_motion) o enquadramento já fez (testes).
func query_count() -> int:
	return _query_count


## Ombro (negativo é o esquerdo) e giro da lente para o foco do combate aparecer ao lado do boneco,
## com o par no meio da tela. Conta na tela em tangentes: o boneco está a arm à frente da câmera, o
## foco a arm + ahead, e o ombro s afasta os dois de s * ahead / (arm * (arm + ahead)).
func framing(focus: Vector3, current_shoulder: float, collision_mask: int) -> Vector2:
	var calm: Vector2 = Vector2(_shoulder_length, 0.0)
	var near: Vector3
	var arm: float
	var depth: float
	var shoulder: float

	if not focus.is_finite() or _camera == null:
		return calm

	near = _camera.global_basis.inverse() * (focus - _camera.global_position)

	if -near.z <= 0.0:
		return calm

	arm = _spring_arm.spring_length
	depth = arm - near.z
	shoulder = _pair_shoulder(near, arm, depth, current_shoulder, collision_mask)

	return Vector2(
		shoulder,
		clampf(
			-atan((-shoulder / arm + (near.x - shoulder) / depth) * 0.5),
			-PlayerCamera.PAIR_TURN_MAX,
			PlayerCamera.PAIR_TURN_MAX
		)
	)


## O ombro que dá a folga PAIR_GAP, ou a maior que couber: o direito ou o esquerdo, o que deixar o
## par mais separado (empate: fica o lado onde a câmera já está, para não ficar trocando).
func _pair_shoulder(
	near: Vector3, arm: float, depth: float, current_shoulder: float, collision_mask: int
) -> float:
	var spread: float = arm * depth / -near.z
	var base: float = near.x / depth
	var right: float
	var right_gap: float
	var left: float
	var left_gap: float

	if absf(base + _shoulder_length / spread) >= PlayerCamera.PAIR_GAP:
		return _shoulder_length

	right = _side_shoulder(1.0, (PlayerCamera.PAIR_GAP - base) * spread, collision_mask)
	right_gap = minf(absf(base + right / spread), PlayerCamera.PAIR_GAP)

	# Com a direita já batendo a folga cheia e a câmera no lado direito, a esquerda nunca vence.
	if right_gap >= PlayerCamera.PAIR_GAP and current_shoulder >= 0.0:
		return right

	left = _side_shoulder(-1.0, (-PlayerCamera.PAIR_GAP - base) * spread, collision_mask)
	left_gap = minf(absf(base + left / spread), PlayerCamera.PAIR_GAP) if left < 0.0 else 0.0

	if left_gap > right_gap or (current_shoulder < 0.0 and is_equal_approx(left_gap, right_gap)):
		return left

	return right


## O ombro para side (1 direita, -1 esquerda) até wanted, sem passar da parede; se o braço de trás
## bateria num contraforte ali, o de sempre (direita) ou nenhum (esquerda).
func _side_shoulder(side: float, wanted: float, collision_mask: int) -> float:
	var reach: float = minf(absf(wanted), _shoulder_room(side, collision_mask))
	var calm: float = _shoulder_length if side > 0.0 else 0.0

	if side > 0.0:
		reach = maxf(reach, _shoulder_length)

	return side * reach if _is_back_clear(side * reach, collision_mask) else calm


## Até onde o ombro vai para side (1 direita, -1 esquerda) sem chegar a PAIR_WALL_ROOM do que
## está ali; o de sempre nunca é cortado.
func _shoulder_room(side: float, collision_mask: int) -> float:
	var reach: float = _shoulder_length + PlayerCamera.FIGHT_SHOULDER + PlayerCamera.PAIR_WALL_ROOM
	var hit: Dictionary
	var free: float

	_shoulder_ray.from = _camera.global_position
	_shoulder_ray.to = _camera.global_position + _camera.global_basis.x * side * reach
	_shoulder_ray.collision_mask = collision_mask
	_query_count += 1
	hit = _camera.get_world_3d().direct_space_state.intersect_ray(_shoulder_ray)
	free = reach if hit.is_empty() else _camera.global_position.distance_to(hit["position"])

	return clampf(
		free - PlayerCamera.PAIR_WALL_ROOM, 0.0, _shoulder_length + PlayerCamera.FIGHT_SHOULDER
	)


## O braço de trás, com o ombro em shoulder (negativo à esquerda), vai até o fim sem bater em nada?
func _is_back_clear(shoulder: float, collision_mask: int) -> bool:
	_back_cast.shape = _spring_arm.shape
	_back_cast.transform = Transform3D(
		Basis(), _pitch.global_position + _pitch.global_basis.x * shoulder
	)
	_back_cast.motion = _pitch.global_basis.z * _spring_arm.spring_length
	_back_cast.collision_mask = collision_mask
	_query_count += 1

	return _camera.get_world_3d().direct_space_state.cast_motion(_back_cast)[0] >= 1.0
