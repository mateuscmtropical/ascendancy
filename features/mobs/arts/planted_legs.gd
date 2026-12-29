class_name PlantedLegs
extends RefCounted
## Passo alternado preso ao chão e IK exato de dois gomos (coxa + canela) para bichos com pernas
## desenhadas em código (Lockjaw, Shelltick): evita patas deslizando no piso ou atravessando o
## chão mesmo quando o corpo empina, inclina ou gira. Zero alocação por quadro.

var homes: PackedVector3Array = PackedVector3Array()

var _half: int = 3
var _clear: float = 0.02
var _cfg: Vector4 = Vector4(0.28, 0.44, 0.12, 0.15)
var _thigh_vec: Vector2 = Vector2.RIGHT
var _shin_vec: Vector2 = Vector2.DOWN
var _shin_tip: Vector3 = Vector3.ZERO
var _world: PackedVector3Array = PackedVector3Array()
var _step_from: PackedVector3Array = PackedVector3Array()
var _step_to: PackedVector3Array = PackedVector3Array()
var _step_t: PackedFloat32Array = PackedFloat32Array()
var _target: PackedVector3Array = PackedVector3Array()
var _free: PackedByteArray = PackedByteArray()
var _ready: bool = false
var _body_in_c: Transform3D = Transform3D.IDENTITY
var _body_inv: Transform3D = Transform3D.IDENTITY


func _init(foot_homes: PackedVector3Array, half: int, clear: float, cfg: Vector4) -> void:
	var count: int = foot_homes.size()

	homes = foot_homes
	_half = half
	_clear = clear
	_cfg = cfg
	_world.resize(count)
	_step_from.resize(count)
	_step_to.resize(count)
	_step_t.resize(count)
	_target.resize(count)
	_free.resize(count)

	for i in count:
		_step_t[i] = 1.0
		_target[i] = homes[i]
		_free[i] = 0


## Define os vetores de coxa, canela e ponta da garra no espaço local da junta.
func set_bones(thigh_vec: Vector2, shin_vec: Vector2, shin_tip: Vector3) -> void:
	_thigh_vec = thigh_vec
	_shin_vec = shin_vec
	_shin_tip = shin_tip


func is_ready() -> bool:
	return _ready


func begin_pose(body_in_creature: Transform3D) -> void:
	_body_in_c = body_in_creature
	_body_inv = body_in_creature.affine_inverse()


func reset(xform: Transform3D) -> void:
	for i in homes.size():
		var home: Vector3 = homes[i]
		var spot: Vector3 = xform * home

		_world[i] = spot
		_step_from[i] = spot
		_step_to[i] = spot
		_step_t[i] = 1.0
		_target[i] = home
		_free[i] = 0

	_ready = true


func mark_free(index: int) -> void:
	_free[index] = 1


func sync(index: int, xform: Transform3D) -> void:
	_world[index] = xform * homes[index]
	_step_t[index] = 1.0
	_free[index] = 1


## Passo alternado preso ao chão em coordenadas do mundo; devolve o alvo no espaço de CreatureBody.
func step(index: int, xform: Transform3D, inv: Transform3D, vel: Vector3, delta: float) -> Vector3:
	var lead: Vector3 = vel * 0.085
	var target_world: Vector3 = xform * homes[index] + Vector3(lead.x, 0.0, lead.z)

	if _step_t[index] < 1.0:
		_step_t[index] = minf(_step_t[index] + delta / _cfg.z, 1.0)
		_step_to[index] = target_world

		var u: float = smoothstep(0.0, 1.0, _step_t[index])
		var pos: Vector3 = _step_from[index].lerp(_step_to[index], u)
		var local_pos: Vector3 = inv * pos

		_world[index] = pos
		local_pos.y = _clear + sin(_step_t[index] * PI) * _cfg.w

		return local_pos

	var drift: float = (
		Vector2(_world[index].x - target_world.x, _world[index].z - target_world.z).length()
	)

	if drift > _cfg.y or (drift > _cfg.x and not _other_group_stepping(index)):
		_step_from[index] = _world[index]
		_step_to[index] = target_world
		_step_t[index] = 0.0

	var planted: Vector3 = inv * _world[index]

	planted.y = _clear

	return planted


## Suaviza o pé só ao entrar/sair do ar ou de um corte; no chão segue o passo exato sem patinar.
func blend(index: int, wanted: Vector3, is_ground: bool, delta: float) -> Vector3:
	var smooth: float = 1.0 if delta <= 0.0 else 1.0 - exp(-28.0 * delta)
	var foot_c: Vector3

	if is_ground and _free[index] == 0:
		foot_c = wanted
	else:
		foot_c = _target[index].lerp(wanted, smooth)
		if is_ground and foot_c.distance_to(wanted) < 0.015:
			foot_c = wanted
			_free[index] = 0

	foot_c.y = maxf(foot_c.y, _clear)
	_target[index] = foot_c

	return foot_c


## Aplica IK de 2 gomos e levanta o alvo uma vez se a ponta da canela encostar abaixo do chão.
func apply(thigh: Node3D, shin: Node3D, foot_c: Vector3, leg_scale: float = 1.0) -> void:
	var hip_l: Vector3 = thigh.position
	var sc: Basis = Basis.from_scale(Vector3.ONE * leg_scale)

	for pass_i in 2:
		var pt: Vector3 = hip_l + (_body_inv * foot_c - hip_l) / leg_scale
		var ang: Vector3 = solve_ik(hip_l, pt, _thigh_vec, _shin_vec)

		thigh.basis = Basis(Vector3.UP, ang.x) * Basis(Vector3.BACK, ang.y) * sc
		shin.basis = Basis(Vector3.BACK, ang.z)

		var tip_y: float = (_body_in_c * thigh.transform * shin.transform * _shin_tip).y

		if pass_i == 1 or tip_y >= _clear * 0.5:
			return

		foot_c.y += _clear - tip_y + 0.015


## Resolve uma perna de dois gomos com o joelho sempre para cima. Devolve Vector3(yaw, coxa, canela).
static func solve_ik(
	hip_local: Vector3, foot_local: Vector3, thigh_vec: Vector2, shin_vec: Vector2
) -> Vector3:
	var delta: Vector3 = foot_local - hip_local
	var yaw: float = atan2(-delta.z, delta.x)
	var reach: float = sqrt(delta.x * delta.x + delta.z * delta.z)
	var height: float = delta.y
	var len1: float = thigh_vec.length()
	var len2: float = shin_vec.length()
	var phi1: float = atan2(thigh_vec.y, thigh_vec.x)
	var phi2: float = atan2(shin_vec.y, shin_vec.x)
	var min_d: float = absf(len2 - len1) + 0.04
	var max_d: float = len1 + len2 - 0.015
	var raw_d: float = sqrt(reach * reach + height * height)
	var tr: float = reach
	var th: float = height

	# Garante (tr, th) no anel alcançável sem empurrar o pé para baixo do piso.
	if raw_d < min_d:
		th = clampf(height, -min_d * 0.9, min_d * 0.9)
		tr = sqrt(maxf(min_d * min_d - th * th, 0.001))
	elif raw_d > max_d:
		var k: float = max_d / raw_d

		tr *= k
		th *= k

	var dist: float = sqrt(tr * tr + th * th)
	var theta: float = atan2(th, maxf(tr, 0.001))
	var cos_a: float = clampf(
		(len1 * len1 + dist * dist - len2 * len2) / maxf(2.0 * len1 * dist, 0.0001), -1.0, 1.0
	)
	var ang1: float = theta + acos(cos_a)
	var a1: float = ang1 - phi1
	var knee_r: float = len1 * cos(ang1)
	var knee_h: float = len1 * sin(ang1)
	var ang2: float = atan2(th - knee_h, tr - knee_r)
	var a2: float = wrapf(ang2 - a1 - phi2, -PI, PI)

	return Vector3(yaw, a1, a2)


func _other_group_stepping(index: int) -> bool:
	var my_group: int = (index + int(index >= _half)) % 2

	for other in _step_t.size():
		if (other + int(other >= _half)) % 2 != my_group and _step_t[other] < 1.0:
			return true

	return false
