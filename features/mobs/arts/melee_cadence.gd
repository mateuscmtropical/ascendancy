class_name MeleeCadence
extends Resource
## Ritmo dos golpes corpo a corpo dos bichos sem clipe gravado (ArtModel): divide cada acerto em
## preparação, estalo rápido até o segundo exato do contato, passagem do ponto e assentamento, com
## emenda contínua entre golpes ligados e entre acertos do mesmo movimento.

## Duração da parte rápida logo antes do contato (segundos do golpe).
@export_range(0.05, 0.22, 0.005) var snap_seconds: float = 0.11
## Tempo de passagem do ponto depois do contato antes de assentar ou armar o próximo acerto.
@export_range(0.06, 0.24, 0.005) var through_seconds: float = 0.13
## Quanto da abertura depois do último acerto a passagem ocupa no máximo.
@export_range(0.2, 0.6, 0.01) var through_share: float = 0.38
## Quanto do intervalo entre dois acertos do mesmo golpe a passagem do primeiro ocupa.
@export_range(0.2, 0.5, 0.01) var multi_through_share: float = 0.36
## Duração da emenda de pose entre um golpe ligado e o seguinte (then/chain).
@export_range(0.06, 0.22, 0.005) var link_blend_seconds: float = 0.14
## Duração da emenda ao abrir um golpe a partir da guarda ou voltar para ela.
@export_range(0.05, 0.2, 0.005) var entry_blend_seconds: float = 0.1
## Quanto o corpo passa além do contato antes de assentar.
@export_range(1.0, 1.3, 0.01) var overshoot: float = 1.12
## Diferença de altura/inclinação ao alternar golpes seguidos do mesmo movimento.
@export_range(0.05, 0.45, 0.01) var height_shift: float = 0.22
## Tremor sutil quando o golpe segura no alto (CreatureArtist._hold_left).
@export_range(0.0, 0.12, 0.005) var hold_tremble: float = 0.035


## Estado pré-alocado por bicho (evita referência circular com ArtModel e alocação por quadro).
class Phase:
	extends RefCounted
	var coil: float = 0.0
	var strike: float = 0.0
	var through: float = 0.0
	var recover: float = 0.0
	var swing: float = 0.0
	var arc: float = 0.0
	var hit_index: int = 0
	var hit_count: int = 0
	var hit_side: float = 1.0
	var hit_height: float = 1.0
	var hold: float = 0.0
	var progress: float = 0.0
	var cutting: bool = false


## Preenche as fases do golpe em curso em out sem alocar por quadro.
func sample(
	out: Phase,
	move: Dictionary,
	strikes: Array,
	clock: float,
	is_holding: bool,
	base_side: float,
	base_height: float
) -> void:
	out.hold = 1.0 if is_holding else 0.0
	out.hit_count = strikes.size()

	if strikes.is_empty():
		_sample_evade(out, move, clock, base_side, base_height)
		return

	_sample_strikes(out, move, strikes, clock, base_side, base_height)


func clear(out: Phase, base_side: float, base_height: float) -> void:
	out.coil = 0.0
	out.strike = 0.0
	out.through = 0.0
	out.recover = 0.0
	out.swing = 0.0
	out.arc = 0.0
	out.hit_index = 0
	out.hit_count = 0
	out.hit_side = base_side
	out.hit_height = base_height
	out.hold = 0.0
	out.progress = 0.0
	out.cutting = false


func _sample_evade(
	out: Phase, move: Dictionary, clock: float, base_side: float, base_height: float
) -> void:
	var total: float = maxf(move.get("recover", 0.5), 0.05)
	var share: float = clampf(clock / total, 0.0, 1.0)

	out.hit_index = 0
	out.hit_side = base_side
	out.hit_height = base_height
	out.progress = share
	out.coil = sin(clampf(share / 0.25, 0.0, 1.0) * PI)
	out.strike = 0.0
	out.through = 0.0
	out.recover = smoothstep(0.65, 1.0, share)
	out.swing = -sin(share * PI)
	out.arc = base_side * sin(share * PI) * 0.5


func _sample_strikes(
	out: Phase,
	move: Dictionary,
	strikes: Array,
	clock: float,
	base_side: float,
	base_height: float
) -> void:
	var count: int = strikes.size()
	var recover_len: float = maxf(move.get("recover", 0.5), 0.1)
	var move_end: float = strikes[count - 1].x + recover_len
	var idx: int = count - 1
	var win_start: float = move.get("from", 0.0)
	var th_end: float = move_end

	for i in count:
		var hit_i: float = strikes[i].x
		var end_i: float = (
			hit_i + minf(through_seconds, (strikes[i + 1].x - hit_i) * multi_through_share)
			if i < count - 1
			else hit_i + minf(through_seconds, maxf(recover_len * through_share, 0.06))
		)

		if clock <= end_i or i == count - 1:
			idx = i
			th_end = end_i
			break

		win_start = end_i

	var hit: float = strikes[idx].x
	var is_last: bool = idx == count - 1
	var snap_len: float = minf(snap_seconds, maxf((hit - win_start) * 0.52, 0.04))
	var snap_start: float = hit - snap_len
	var side: float = base_side * (1.0 if idx % 2 == 0 else -1.0)
	var high: float = base_height * (1.0 if idx % 2 == 0 else -1.0)

	out.hit_index = idx
	out.hit_side = side
	out.hit_height = high
	out.progress = clampf(clock / maxf(move_end, 0.05), 0.0, 1.0)

	if clock < snap_start:
		var u: float = clampf(inverse_lerp(win_start, snap_start, clock), 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - u) * (1.0 - u)

		out.coil = ease_out
		out.strike = 0.0
		out.through = 0.0
		out.recover = 0.0
		out.swing = lerpf(overshoot, -0.85, ease_out) if idx > 0 else -ease_out
		out.arc = side * (lerpf(-overshoot, -1.0, ease_out) if idx > 0 else -ease_out)
	elif clock < hit:
		var u: float = clampf(inverse_lerp(snap_start, hit, clock), 0.0, 1.0)
		var whip: float = u * u * (3.0 - 2.0 * u)
		var start_swing: float = -0.85 if idx > 0 else -1.0

		out.coil = 1.0 - whip
		out.strike = whip
		out.through = 0.0
		out.recover = 0.0
		out.swing = lerpf(start_swing, 1.0, whip)
		out.arc = side * lerpf(-1.0, 1.0, whip)
	elif clock <= th_end:
		var u: float = clampf(inverse_lerp(hit, th_end, clock), 0.0, 1.0)
		var smooth: float = u * u * (3.0 - 2.0 * u)

		out.coil = 0.0
		out.strike = lerpf(1.0, 0.72, smooth) if is_last else (1.0 - smooth)
		out.through = sin(u * PI * 0.65) if is_last else sin(u * PI)
		out.recover = 0.0
		out.swing = lerpf(1.0, overshoot, smooth)
		out.arc = side * lerpf(1.0, overshoot, smooth)
	else:
		var rec: float = smoothstep(th_end, move_end, clock)
		var end_through: float = sin(PI * 0.65)

		out.coil = 0.0
		out.strike = 0.72 * (1.0 - rec)
		out.through = end_through * (1.0 - rec) * (1.0 - rec)
		out.recover = rec
		out.swing = overshoot * (1.0 - rec) - 0.08 * sin(rec * PI)
		out.arc = side * overshoot * (1.0 - rec)


## Resolve uma perna de dois gomos (coxa + canela no plano local da junta) para alcançar foot_local
## a partir de hip_local com o joelho sempre para cima. Devolve Vector3(yaw, coxa_z, canela_z).
static func solve_leg_ik(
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
