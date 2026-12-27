class_name ArtModel
extends Node3D
## O que os corpos sem animação gravada têm em comum (Lockjaw, Shelltick, Linkmite, Gloamwing,
## Brinebell, Delvemaw, Hoarskull, Murkcap): leem o relógio do golpe (CreatureArtist), acendem
## antes do acerto, emendam a pose entre golpes ligados sem tranco, prendem pernas no chão por IK,
## riscam o ar nas pontas que cortam e param de se mexer longe da câmera.

## Mais longe que isto da câmera, o corpo fica como está.
const DETAIL: float = 40.0
const LIGHT_SEEN: float = 32.0
## Quanto antes do acerto o corpo já vai com o tiro.
const WHIP: float = 0.06
const CADENCE: MeleeCadence = preload("res://features/mobs/arts/melee_cadence.tres")
## Máximo (s) para absorver uma volta grande do ArtBody._level na emenda de um giro.
const MAX_LINK_BLEND: float = 0.22
const LINK_TURN_RATE: float = 10.0

## Material único dividido por todos os rastros de golpe dos bichos sem esqueleto.
static var _ribbon_material: StandardMaterial3D

var _creature: Creature
var _light: OmniLight3D
## O material que acende, só deste bicho.
var _shine: StandardMaterial3D
## Fases do golpe atual, preenchidas por CADENCE.sample() sem alocar.
var _cadence_phase: MeleeCadence.Phase = MeleeCadence.Phase.new()
var _coil: float = 0.0
var _strike: float = 0.0
var _through: float = 0.0
var _recover: float = 0.0
var _swing: float = 0.0
var _arc: float = 0.0
var _hit_index: int = 0
var _hit_count: int = 0
var _hit_side: float = 1.0
var _hit_height: float = 1.0
var _hold: float = 0.0
var _move_progress: float = 0.0
var _move_cutting: bool = false
## Buffers reutilizados de pose do corpo (zero alocação por quadro).
var _pose_pos: Vector3 = Vector3.ZERO
var _pose_rot: Vector3 = Vector3.ZERO
var _pose_scl: Vector3 = Vector3.ONE
var _body_in_creature: Transform3D = Transform3D.IDENTITY
var _vel: Vector3 = Vector3.ZERO

## Alternância de lado e altura quando o mesmo movimento repete.
var _repeats: Dictionary[StringName, int] = {}
var _base_side: float = 1.0
var _base_height: float = 1.0
var _seen_move: StringName = &""
var _seen_chain: int = 0
var _seen_clock: float = 0.0
var _has_prev_body: bool = false
var _prev_lift: Transform3D = Transform3D.IDENTITY
var _prev_body: Transform3D = Transform3D.IDENTITY
var _carry_world: Transform3D = Transform3D.IDENTITY
var _blend_left: float = 0.0
var _blend_total: float = 0.0
var _ribbons: Array[BladeTrail] = []
## Estado das pernas presas ao chão (Lockjaw, Shelltick).
var _foot_home: PackedVector3Array = PackedVector3Array()
var _foot_world: PackedVector3Array = PackedVector3Array()
var _step_from: PackedVector3Array = PackedVector3Array()
var _step_to: PackedVector3Array = PackedVector3Array()
var _step_t: PackedFloat32Array = PackedFloat32Array()
var _foot_target: PackedVector3Array = PackedVector3Array()
var _foot_free: PackedByteArray = PackedByteArray()
var _foot_ready: bool = false


func _process(delta: float) -> void:
	if not HitFreeze.is_held(_creature):
		pose(delta)


## O corpo deste instante, delta segundos depois do último.
func pose(_delta: float) -> void:
	pass


## Até onde vai a barra e o cristal: a malha de quem paira ou se dobra não diz.
func top() -> float:
	return 1.0


func _artist() -> CreatureArtist:
	return _creature._artist if _creature != null else null


func _move_name() -> StringName:
	return _artist().current() if _artist() != null else &""


## Quanto do aviso já acendeu (0 a 1): sobe até o acerto, a partir de before segundos, e apaga nele.
func _alarm(before: float = 0.5) -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_striking():
		return 0.0

	return clampf(1.0 - artist.seconds_to_strike() / before, 0.0, 1.0)


## Há quanto tempo o último acerto do golpe de agora caiu; INF antes do primeiro.
func _since() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_busy() or artist._done == 0:
		return INF

	return artist._clock - artist._strikes()[artist._done - 1].x


## O corpo está no tiro: do estalo, um triz antes do acerto, até seconds depois dele.
func _fires(seconds: float) -> bool:
	return _since() < seconds or (_move_name() != &"" and _artist().seconds_to_strike() < WHIP)


func _is_near() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null

	return camera == null or camera.global_position.distance_to(global_position) < DETAIL


## Acompanha trocas de golpe, emendas (then/chain), repetições do mesmo movimento e fases do golpe.
func _track_move(delta: float) -> void:
	var artist: CreatureArtist = _artist()
	var move: StringName = artist.current() if artist != null else &""
	var chain: int = artist.chain() if move != &"" else 0
	var clock: float = artist._clock if move != &"" else 0.0
	var restarted: bool = move != &"" and move == _seen_move and clock < _seen_clock - 0.05
	var changed: bool = move != _seen_move or chain != _seen_chain or restarted

	if changed:
		if _has_prev_body:
			var is_linked: bool = _seen_move != &"" and move != &""
			var dur: float = (
				CADENCE.link_blend_seconds if is_linked else CADENCE.entry_blend_seconds
			)

			_carry_world = _prev_lift * _prev_body
			_blend_total = dur
			_blend_left = dur

		if move != &"":
			var count: int = _repeats.get(move, 0)

			_repeats[move] = count + 1
			_base_side = 1.0 if count % 2 == 0 else -1.0
			_base_height = 1.0 if count % 2 == 0 else -1.0

		_seen_move = move
		_seen_chain = chain

	var is_busy: bool = artist != null and artist.is_busy()

	_seen_clock = clock
	if is_busy:
		var strikes: Array = artist._strikes()
		var holding: bool = artist._hold_left > 0.0 and clock >= artist._hold_at

		CADENCE.sample(
			_cadence_phase, artist._move, strikes, clock, holding, _base_side, _base_height
		)
		_move_cutting = (
			not artist._move.has("shoots")
			and not artist._move.has("spits")
			and BossStrike.is_cutting(strikes, clock, BlowRibbons.SPAN)
		)
	else:
		CADENCE.clear(_cadence_phase, _base_side, _base_height)
		_move_cutting = false

	_coil = _cadence_phase.coil
	_strike = _cadence_phase.strike
	_through = _cadence_phase.through
	_recover = _cadence_phase.recover
	_swing = _cadence_phase.swing
	_arc = _cadence_phase.arc
	_hit_index = _cadence_phase.hit_index
	_hit_count = _cadence_phase.hit_count
	_hit_side = _cadence_phase.hit_side
	_hit_height = _cadence_phase.hit_height
	_hold = _cadence_phase.hold
	_move_progress = _cadence_phase.progress

	if delta > 0.0 and _blend_left > 0.0:
		_blend_left = maxf(_blend_left - delta, 0.0)


## Põe a pose desejada em body emendando suavemente a partir do último quadro (inclusive se o
## ArtBody._level zerou _lift no meio de um giro ou empinada).
func _apply_body(
	body: Node3D,
	target_pos: Vector3,
	target_rot: Basis,
	delta: float,
	target_scale: Vector3 = Vector3.ONE
) -> void:
	var curr_lift: Transform3D = _lift_transform()
	var target_local: Transform3D = Transform3D(target_rot.scaled_local(target_scale), target_pos)
	var applied: Transform3D = target_local

	if _blend_left > 0.0 and _blend_total > 0.0:
		var target_in_creature: Transform3D = curr_lift * target_local
		var carry_q: Quaternion = _carry_world.basis.orthonormalized().get_rotation_quaternion()
		var target_q: Quaternion = (
			target_in_creature.basis.orthonormalized().get_rotation_quaternion()
		)
		var turn_gap: float = carry_q.angle_to(target_q)

		# Giro interrompido por golpe ligado: estica um pouco a emenda para não dar estalo.
		if turn_gap > 0.7 and _blend_left >= _blend_total - maxf(delta, 0.02):
			var longer: float = clampf(turn_gap / LINK_TURN_RATE, _blend_total, MAX_LINK_BLEND)
			var ratio: float = _blend_left / _blend_total

			_blend_total = longer
			_blend_left = longer * ratio

		var share: float = smoothstep(0.0, 1.0, _blend_left / _blend_total)
		var pos: Vector3 = target_in_creature.origin.lerp(_carry_world.origin, share)
		var rot: Quaternion = target_q.slerp(carry_q, share).normalized()
		var scl: Vector3 = target_in_creature.basis.get_scale().lerp(
			_carry_world.basis.get_scale(), share
		)

		applied = curr_lift.affine_inverse() * Transform3D(Basis(rot).scaled_local(scl), pos)

	body.transform = applied
	_prev_lift = curr_lift
	_prev_body = applied
	_body_in_creature = curr_lift * applied
	_has_prev_body = true


func _lift_transform() -> Transform3D:
	if _creature != null and _creature._body != null:
		return _creature._body._lift.transform

	return Transform3D.IDENTITY


func _creature_transform() -> Transform3D:
	if _creature != null and _creature._body != null and _creature._body.is_inside_tree():
		return _creature._body.global_transform

	return global_transform if is_inside_tree() else Transform3D.IDENTITY


## Atualiza a velocidade horizontal e reseta os pés se o corpo saltou de posição (teleporte).
func _update_vel(moved: Vector3, delta: float, reset_gap: float) -> void:
	if delta <= 0.0:
		return

	if moved.length() > reset_gap:
		_vel = Vector3.ZERO
		if not _foot_home.is_empty():
			_reset_feet()
	else:
		_vel = _vel.lerp(Vector3(moved.x, 0.0, moved.z) / delta, 1.0 - exp(-14.0 * delta))


## Inicializa os vetores de passo para count pernas com suas posições de apoio em repouso.
func _init_feet(homes: PackedVector3Array) -> void:
	var count: int = homes.size()

	_foot_home = homes
	_foot_world.resize(count)
	_step_from.resize(count)
	_step_to.resize(count)
	_step_t.resize(count)
	_foot_target.resize(count)
	_foot_free.resize(count)

	for i in count:
		_step_t[i] = 1.0
		_foot_target[i] = homes[i]
		_foot_free[i] = 0


func _reset_feet() -> void:
	var xform: Transform3D = _creature_transform()

	for i in _foot_home.size():
		var home: Vector3 = _foot_home[i]
		var spot: Vector3 = xform * home

		_foot_world[i] = spot
		_step_from[i] = spot
		_step_to[i] = spot
		_step_t[i] = 1.0
		_foot_target[i] = home
		_foot_free[i] = 0

	_foot_ready = true


func _sync_foot(index: int, xform: Transform3D) -> void:
	_foot_world[index] = xform * _foot_home[index]
	_step_t[index] = 1.0
	_foot_free[index] = 1


## Suaviza o pé só ao entrar/sair do ar ou de um corte; no chão segue o passo exato sem patinar.
func _blend_foot(
	index: int, wanted: Vector3, is_ground: bool, clear: float, delta: float
) -> Vector3:
	var smooth: float = 1.0 if delta <= 0.0 else 1.0 - exp(-28.0 * delta)
	var foot_c: Vector3

	if is_ground and _foot_free[index] == 0:
		foot_c = wanted
	else:
		foot_c = _foot_target[index].lerp(wanted, smooth)
		if is_ground and foot_c.distance_to(wanted) < 0.015:
			foot_c = wanted
			_foot_free[index] = 0

	foot_c.y = maxf(foot_c.y, clear)
	_foot_target[index] = foot_c
	return foot_c


## Passo alternado preso ao chão em coordenadas do mundo; cfg = (disparo, urgente, duração, altura).
func _step_foot(
	index: int,
	half: int,
	xform: Transform3D,
	inv: Transform3D,
	delta: float,
	clear: float,
	cfg: Vector4
) -> Vector3:
	var lead: Vector3 = _vel * 0.085
	var target_world: Vector3 = xform * _foot_home[index] + Vector3(lead.x, 0.0, lead.z)

	if _step_t[index] < 1.0:
		_step_t[index] = minf(_step_t[index] + delta / cfg.z, 1.0)
		_step_to[index] = target_world

		var u: float = smoothstep(0.0, 1.0, _step_t[index])
		var pos: Vector3 = _step_from[index].lerp(_step_to[index], u)
		var local_pos: Vector3 = inv * pos

		_foot_world[index] = pos
		local_pos.y = clear + sin(_step_t[index] * PI) * cfg.w

		return local_pos

	var drift: float = Vector2(
		_foot_world[index].x - target_world.x, _foot_world[index].z - target_world.z
	).length()

	if drift > cfg.y or (drift > cfg.x and not _other_foot_group_stepping(index, half)):
		_step_from[index] = _foot_world[index]
		_step_to[index] = target_world
		_step_t[index] = 0.0

	var planted: Vector3 = inv * _foot_world[index]

	planted.y = clear

	return planted


func _other_foot_group_stepping(index: int, half: int) -> bool:
	var my_group: int = (index + int(index >= half)) % 2

	for other in _step_t.size():
		if (other + int(other >= half)) % 2 != my_group and _step_t[other] < 1.0:
			return true

	return false


## Rastro em arco preso a um par de nós (base e ponta), criado só no primeiro corte e dividido num
## único material estático para todos os bichos.
func _drive_ribbon(
	slot: int, is_cutting: bool, base: Node3D, tip: Node3D, color: Color, soft: bool = true
) -> void:
	var active: bool = is_cutting and is_inside_tree() and _is_near()

	if slot >= _ribbons.size():
		if not active:
			return

		_ribbons.resize(slot + 1)

	var trail: BladeTrail = _ribbons[slot]

	if trail == null:
		if not active:
			return

		trail = _make_ribbon(base, tip, color, soft)
		_ribbons[slot] = trail

	if active and not trail.is_cutting_now():
		trail.start_cut()
	elif not active and trail.is_cutting_now():
		trail.stop_cut()


func _stop_all_ribbons() -> void:
	for trail: BladeTrail in _ribbons:
		if trail != null and trail.is_cutting_now():
			trail.stop_cut()


func _make_ribbon(base: Node3D, tip: Node3D, color: Color, soft: bool) -> BladeTrail:
	var trail: BladeTrail = BladeTrail.new()
	var host: Node = _creature._body if _creature != null and _creature._body != null else self

	if _ribbon_material == null:
		_ribbon_material = StandardMaterial3D.new()
		_ribbon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ribbon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ribbon_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ribbon_material.vertex_color_use_as_albedo = true

	trail._material = _ribbon_material
	trail.color = color
	trail.inner_share = 0.0
	trail.life_seconds = BlowRibbons.LIFE_SECONDS
	trail.is_soft_inside = soft
	trail.taper = 0.35
	host.add_child(trail)
	trail.follow(base, tip)

	return trail


static func _squash_vec(tall: float, lo: float = 0.72, hi: float = 1.28) -> Vector3:
	var safe: float = clampf(tall, lo, hi)
	var wide: float = 1.0 / sqrt(safe)

	return Vector3(wide, safe, wide)


func _apply_leg_ik(
	thigh: Node3D, shin: Node3D, foot_c: Vector3, body_inv: Transform3D,
	thigh_vec: Vector2, shin_vec: Vector2, shin_tip: Vector3, clear: float, leg_scale: float = 1.0
) -> void:
	var hip_l: Vector3 = thigh.position
	var sc: Basis = Basis.from_scale(Vector3.ONE * leg_scale)

	for pass_i in 2:
		var pt: Vector3 = hip_l + (body_inv * foot_c - hip_l) / leg_scale
		var ang: Vector3 = MeleeCadence.solve_leg_ik(hip_l, pt, thigh_vec, shin_vec)

		thigh.basis = Basis(Vector3.UP, ang.x) * Basis(Vector3.BACK, ang.y) * sc
		shin.basis = Basis(Vector3.BACK, ang.z)

		var tip_y: float = (_body_in_creature * thigh.transform * shin.transform * shin_tip).y

		if pass_i == 1 or tip_y >= clear * 0.5:
			return
		foot_c.y += clear - tip_y + 0.015


## A luz fraca que ela leva, presa em parent.
func _carry_light(parent: Node3D, spot: Vector3, color: Color, reach: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = reach
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_SEEN
	_light.position = spot
	parent.add_child(_light)


## Um material com este nome só para este bicho: cada um acende por si.
func _own_look(called: String) -> StandardMaterial3D:
	var own: StandardMaterial3D

	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

			if look.resource_name == called:
				own = look.duplicate() if own == null else own
				mesh.set_surface_override_material(surface, own)

	return own
