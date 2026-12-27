class_name ArtModel
extends Node3D
## O que os corpos sem animação gravada têm em comum (Lockjaw, Shelltick, Linkmite, Gloamwing,
## Brinebell, Delvemaw, Hoarskull, Murkcap): leem o relógio do golpe (CreatureArtist), acendem
## antes do acerto, emendam a pose entre golpes ligados sem tranco, riscam o ar nas pontas que
## cortam e param de se mexer longe da câmera.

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
var _planted: PlantedLegs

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


## O chão debaixo do bicho, no mundo.
func _floor() -> float:
	return _creature.global_position.y + 0.02 if _creature != null else -INF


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
	_cadence_phase.base_side = _base_side
	_cadence_phase.base_height = _base_height

	if is_busy:
		var strikes: Array = artist._strikes()
		var holding: bool = artist._hold_left > 0.0 and clock >= artist._hold_at

		CADENCE.sample(_cadence_phase, artist._move, strikes, clock, holding)
		_move_cutting = (
			not artist._move.has("shoots")
			and not artist._move.has("spits")
			and BossStrike.is_cutting(strikes, clock, BlowRibbons.SPAN)
		)
	else:
		CADENCE.clear(_cadence_phase)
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
		if _planted != null:
			_planted.reset(_creature_transform())
	else:
		_vel = _vel.lerp(Vector3(moved.x, 0.0, moved.z) / delta, 1.0 - exp(-14.0 * delta))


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
