class_name DelvemawModel
extends ArtModel
## O corpo da Delvemaw, o verme do pomar (tools_src/build_delvemaw.py): uma corrente de dez ossos
## em pé num buraco, com a boca de quatro pétalas. Andando, ela está debaixo da terra e só se vê o
## monte; parada ou no golpe, sai. Mantém muzzle() e a pose de tiro (spew) intactos, e encena todos
## os golpes corpo a corpo (erupt, snap, scythe, flail, gyre, delve) com antecipação, bote no
## segundo exato do acerto, alternância de lado/altura, emenda contínua e rastro na mandíbula.

const MODEL: PackedScene = preload("res://art/creatures/delvemaw/delvemaw.glb")
const GLOW: String = "M_DelveGlow"
const LINKS: int = 10
const PETALS: int = 4
const TOP: float = 2.15
## Onde fica o rabo, do chão: enterrada, em guarda, no bote, despencada e no alto.
const BURIED: float = -3.9
const ROOT_GUARD: float = -0.95
const ROOT_LUNGE: float = -0.75
const ROOT_SLAM: float = -0.5
const ROOT_TALL: float = -0.4
const RISES: float = 17.0
## No bote de baixo, só sai da terra com o anel fechando: antes, o monte é todo o aviso.
const BURSTS_BEFORE: float = 0.045
const SINKS: float = 13.0
const HIDDEN: float = -2.6
## A curva do corpo: a inclinação de cada elo (rad), de 0 (em pé) a PI/2 (deitado à frente).
## Calibrada na ref Carthus Sandworm (worm-delvemaw-example.mp4): arco alto em U na erupção e no
## empino do flail, recuo fundo em S no bote e ondulação propagada ao longo dos 10 elos.
const GUARD: Array[float] = [0.0, 0.0, -0.1, -0.35, -0.5, -0.3, 0.15, 0.7, 1.2, 1.55]
const COCK: Array[float] = [0.0, -0.12, -0.4, -0.74, -1.04, -1.08, -0.56, 0.18, 0.88, 1.36]
const LUNGE: Array[float] = [0.0, 0.1, 0.4, 0.95, 1.3, 1.45, 1.5, 1.55, 1.57, 1.6]
const REAR: Array[float] = [0.0, -0.05, -0.15, -0.3, -0.46, -0.6, -0.64, -0.54, -0.28, 0.08]
const ERUPT_ARC: Array[float] = [0.0, -0.06, -0.18, -0.32, -0.36, -0.22, 0.14, 0.62, 1.08, 1.42]
const SLAM: Array[float] = [0.14, 0.6, 1.16, 1.46, 1.54, 1.56, 1.56, 1.56, 1.57, 1.6]
const SWEEP: Array[float] = [0.22, 0.75, 1.18, 1.38, 1.48, 1.52, 1.54, 1.55, 1.55, 1.55]
const TALL: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const LIMP: Array[float] = [0.4, 1.0, 1.4, 1.55, 1.6, 1.6, 1.58, 1.57, 1.57, 1.57]
const SWIFT: float = 11.0
const SWIFT_IN_BLOW: float = 16.0
const SWIFT_SPEW: float = 26.0
const SWIFT_SEAM: float = 4.5
const LAG: float = 0.1
const LAG_MELEE: float = 0.16
const STUCK_SECONDS: float = 1.0
## Na cuspida (spew): preservado intacto do commit bd554e6c.
const SPEW_SECONDS: float = 0.15
const SPEW_TURN: float = 0.75
const GULP: float = 0.42
const GULP_LINKS: float = 1.3
const ERUPT_SECONDS: float = 0.45
const OPEN: Vector2 = Vector2(0.14, 1.12)
const SHINE: Vector2 = Vector2(1.2, 6.5)
const SHINES_BEFORE: float = 0.45
const LIGHT_COLOR: Color = Color(1.0, 0.55, 0.2)
const LIGHT_RANGE: float = 4.0
const ERUPT_RADIUS: float = 1.75
const WARNS_BEFORE: float = 0.48
const MOVES_FROM: float = 0.5
const JAW_TRAIL: Color = Color(1.0, 0.58, 0.22, 0.52)

var _body: Node3D = Node3D.new()
var _bones: Skeleton3D
var _chain: BoneChain
var _mound: MeshInstance3D
var _rim: MeshInstance3D
var _hinges: PackedVector3Array = PackedVector3Array()
var _wishes: PackedVector3Array = PackedVector3Array()
var _petal_bones: PackedInt32Array = PackedInt32Array()
var _jaw_base: Node3D = Node3D.new()
var _jaw_tip: Node3D = Node3D.new()
var _seconds: float = 0.0
var _root: float = BURIED
var _open: float = 0.0
var _speed: float = 0.0
var _last_spot: Vector3
var _is_warned: bool = false
var _did_slam_dust: bool = false
## Onde está o bolo de terra que sobe pela goela, em elos (negativo: não tem).
var _gulp: float = -1.0
var _dead: float = 0.0


func _init() -> void:
	var source: Node3D = MODEL.instantiate()

	add_child(_body)
	_body.position.y = BURIED
	_body.add_child(source)
	TowerRoc.paint(source)
	_bones = source.find_children("*", "Skeleton3D", true, false)[0]
	_chain = BoneChain.new(_bones, "seg", LINKS, "core", Vector3.UP)
	_wishes.resize(LINKS)
	_petal_bones.resize(PETALS)

	for index in PETALS:
		_petal_bones[index] = _bones.find_bone("petal%d" % index)
		_hinges.append(_hinge(index))

	_mound = source.find_child("mound", true, false)
	_rim = source.find_child("rim", true, false)

	for piece: MeshInstance3D in [_mound, _rim]:
		piece.owner = null
		piece.reparent(self, false)

	add_child(_jaw_base)
	add_child(_jaw_tip)
	_carry_light(self, Vector3(0.0, 1.6, 0.8), LIGHT_COLOR, LIGHT_RANGE)
	_shine = _own_look(GLOW)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_last_spot = global_position
	pose(0.0)


## Debaixo da terra, só com o monte de fora.
func is_buried() -> bool:
	return _root < HIDDEN


## Despencou e a cabeça está presa.
func is_stuck() -> bool:
	return _move_name() == &"flail" and _since() < STUCK_SECONDS


func top() -> float:
	return TOP


## De onde sai a terra: a boca (preservado para ShotCharge/ArtStrike).
func muzzle() -> Vector3:
	var head: int = _chain.bones[LINKS - 1]

	return (
		_bones.global_transform * _bones.get_bone_global_pose(head).origin
		+ _chain.ways[LINKS - 1] * 0.45
	)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var alarm: float = _alarm(SHINES_BEFORE)
	var was_buried: bool = is_buried()

	_speed = (
		lerpf(
			_speed,
			global_position.distance_to(_last_spot) / maxf(delta, 0.001),
			minf(delta * 12.0, 1.0)
		)
		if delta > 0.0
		else 0.0
	)
	_last_spot = global_position
	_seconds += delta

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.4)

	_track_move(delta)

	var goal: float = _wanted_root()

	_root = move_toward(_root, goal, delta * (RISES if goal > _root else SINKS))
	_apply_body(_body, Vector3(0.0, _root, 0.0), Basis.IDENTITY, delta)

	if was_buried != is_buried() and is_inside_tree() and delta > 0.0:
		FallDust.burst(_world(), global_position, 1.15)

	if is_stuck() and not _did_slam_dust and is_inside_tree() and delta > 0.0:
		_did_slam_dust = true
		FallDust.burst(_world(), muzzle(), 1.35)
	elif not is_stuck():
		_did_slam_dust = false

	_warn_of_the_burst()
	_show_earth(delta)
	_bend(delta, alarm)
	_gape(delta, alarm)
	_update_ribbon()
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - 0.85 * _dead)
	_light.light_energy = 0.0 if is_buried() else lerpf(0.4, 2.4, alarm) * (1.0 - _dead)


func _wanted_root() -> float:
	var move: StringName = _move_name()
	var root: float = ROOT_GUARD

	if _dead > 0.0 or _creature == null or _creature._stun > 0.0:
		return ROOT_LUNGE

	match move:
		&"":
			if _creature.mood() != Creature.Mood.HUNT or _speed > MOVES_FROM:
				root = BURIED
		&"erupt":
			var left: float = _artist().seconds_to_strike()

			if left == INF:
				root = ROOT_TALL + 0.1 * _through
			elif left < BURSTS_BEFORE:
				root = ROOT_TALL + 0.12
			else:
				root = BURIED
		&"delve":
			root = BURIED
		&"snap":
			var heavy: float = 0.16 if _hit_index == 2 else 0.0

			root = ROOT_LUNGE + (0.14 + heavy) * _coil - 0.1 * _strike
		&"scythe":
			root = ROOT_LUNGE - 0.12 * _strike + 0.1 * _hit_height * _coil
		&"flail":
			root = lerpf(ROOT_TALL, ROOT_SLAM, smoothstep(0.85, 1.0, _artist()._clock))
		&"gyre":
			root = ROOT_TALL + 0.1 * _hit_height * _strike

	return root


func _warn_of_the_burst() -> void:
	if _move_name() != &"erupt":
		_is_warned = false
		return

	var left: float = _artist().seconds_to_strike()

	if _is_warned or left > WARNS_BEFORE or not is_inside_tree():
		return

	_is_warned = true
	WarnRing.lay(_world(), global_position, ERUPT_RADIUS * _creature.size, left)


func _show_earth(delta: float) -> void:
	var under: float = 1.0 if is_buried() and _dead <= 0.0 else 0.0
	var erupt_pulse: float = (
		0.25 * _coil if _move_name() == &"erupt" and _artist().is_striking() else 0.0
	)
	var swell: float = clampf(0.45 + _speed * 0.25 + erupt_pulse, 0.0, 1.25) * under
	var grown: float = move_toward(_mound.scale.x, maxf(swell, 0.01), delta * 5.0)
	var shake_s: float = clampf(_speed + erupt_pulse * 3.0, 0.0, 1.2)
	var tremble: float = 1.0 + 0.1 * sin(_seconds * 34.0) * shake_s

	_mound.scale = Vector3(grown, grown * tremble, grown)
	_mound.visible = grown > 0.05
	grown = move_toward(_rim.scale.x, maxf(1.0 - under, 0.01), delta * 7.0)
	_rim.scale = Vector3.ONE * grown
	_rim.visible = grown > 0.05


## A curva de agora, elo a elo (sem alocar por quadro).
func _bend(delta: float, alarm: float) -> void:
	var move: StringName = _move_name()
	var is_gyre: bool = move == &"gyre" and _dead <= 0.0 and not is_buried()
	var is_spew: bool = move == &"spew"
	var turn: float = _lateral_turn(move)
	var pitch_shift: float = (
		_hit_height * 0.18 * (_coil + _strike * 0.5)
		if move == &"snap" or move == &"scythe"
		else 0.0
	)
	var is_writhing: bool = is_stuck()
	var pitch_wave: float = 0.015 if is_writhing else 0.055
	var hold_q: float = sin(_seconds * 56.0) * CADENCE.hold_tremble * 2.5 * _hold

	for link in LINKS:
		var tip: float = float(link) / (LINKS - 1)
		var pitch: float = _link_pitch(move, link) + pitch_wave * sin(_seconds * 2.3 - link * 0.65)
		var side: float = (
			turn * (0.28 + 0.72 * tip)
			+ 0.11 * sin(_seconds * 1.5 - link * 0.55) * tip
			+ hold_q * tip
		)

		pitch += pitch_shift * tip
		if is_gyre:
			var flare: float = 0.52 + 0.36 * _strike + 0.15 * _coil + 0.1 * _hit_height

			pitch = flare * smoothstep(0.0, 0.3, tip)
			side = link * 0.72 - _artist()._clock * (18.0 + 4.0 * _strike) * _base_side
		elif is_writhing:
			side += sin(_seconds * 24.0 - link * 0.65) * 0.32 * sin(tip * PI)
		elif move == &"erupt" and not is_buried():
			side += 0.45 * _hit_side * sin(tip * PI) * (0.4 + 0.6 * _through)
		elif move == &"scythe" and not is_buried():
			side += 0.16 * sin(tip * PI * 1.5 - _seconds * 7.0) * (_strike + _through * 0.5)

		if _creature != null and _creature._stun > 0.0:
			side += sin(_seconds * 17.0 - link) * 0.35

		_wishes[link] = Vector3(sin(side) * sin(pitch), cos(pitch), cos(side) * sin(pitch))

	var swift: float = SWIFT
	var lag: float = LAG

	if is_spew:
		swift = SWIFT_SPEW
	elif move != &"":
		var seam_w: float = (
			_blend_left / _blend_total if _blend_left > 0.0 and _blend_total > 0.0 else 0.0
		)

		swift = lerpf(SWIFT_IN_BLOW, SWIFT_SEAM, seam_w)
		lag = LAG_MELEE

	_chain.follow(global_basis.orthonormalized(), _wishes, delta, swift, lag)
	_swallow_back(alarm if is_spew else 0.0)


func _link_pitch(move: StringName, link: int) -> float:
	var pitch: float = GUARD[link]

	if _dead > 0.0:
		pitch = LIMP[link]
	elif is_buried():
		pitch = TALL[link]
	else:
		match move:
			&"spew":
				pitch = LUNGE[link] if _fires(SPEW_SECONDS) else COCK[link]
			&"erupt":
				var since: float = _since()
				var blend_g: float = smoothstep(0.18, 0.62, since)

				pitch = (
					lerpf(ERUPT_ARC[link], GUARD[link], blend_g) if since < INF else ERUPT_ARC[link]
				)
			&"snap":
				var c_val: float = lerpf(GUARD[link], COCK[link], _coil)
				var heavy: float = 1.08 if _hit_index == 2 else 1.0

				pitch = lerpf(
					c_val, LUNGE[link] * heavy, clampf(_strike + _through * 0.35, 0.0, 1.0)
				)
			&"scythe":
				var active: float = clampf(_coil * 0.65 + _strike + _through * 0.5, 0.0, 1.0)

				pitch = lerpf(GUARD[link], SWEEP[link], active)
			&"flail":
				if is_stuck():
					pitch = SLAM[link]
				else:
					var rear_p: float = lerpf(GUARD[link], REAR[link], _coil)

					pitch = lerpf(rear_p, SLAM[link], clampf(_strike, 0.0, 1.0))
			&"delve":
				pitch = lerpf(GUARD[link], TALL[link], smoothstep(0.0, 0.3, _move_progress))

	return pitch


func _lateral_turn(move: StringName) -> float:
	match move:
		&"spew":
			# Arma cada uma de um lado, e cospe reto (preservado do commit bd554e6c).
			return (
				SPEW_TURN * (1.0 if _artist()._done % 2 == 0 else -1.0)
				if (
					_artist().is_striking()
					and _since() > SPEW_SECONDS
					and _artist().seconds_to_strike() > 0.09
				)
				else 0.0
			)
		&"snap":
			var wide: float = 0.25 if _hit_index == 2 else 0.72

			return wide * _arc
		&"scythe":
			return 2.1 * _arc
		&"flail":
			return 0.28 * _hit_side * _coil

	return 0.0


## O bolo de terra incha elo por elo, da raiz à boca, e chega lá no acerto (spew).
func _swallow_back(alarm: float) -> void:
	var was_full: bool = _gulp >= 0.0
	var above: float = 1.0

	_gulp = alarm * LINKS if _move_name() == &"spew" and alarm > 0.0 else -1.0

	if _gulp < 0.0 and not was_full:
		return

	for link in LINKS:
		var far: float = (link - _gulp) / GULP_LINKS
		var wide: float = 1.0 + (GULP * exp(-far * far) if _gulp >= 0.0 else 0.0)

		_bones.set_bone_pose_scale(_chain.bones[link], Vector3.ONE * wide / above)
		above = wide


func _gape(delta: float, alarm: float) -> void:
	var open: float = OPEN.x + 0.07 * sin(_seconds * 2.7)
	var move: StringName = _move_name()

	match move:
		&"erupt":
			open = OPEN.y * 1.1 if _since() < ERUPT_SECONDS or alarm > 0.0 else open
		&"spew":
			open = OPEN.y * 1.2 if _fires(SPEW_SECONDS) else OPEN.y * 0.6 * alarm * alarm
		&"snap":
			var shut_b: bool = _strike > 0.65 or _through > 0.25

			open = 0.04 if shut_b else lerpf(OPEN.x, OPEN.y * 1.15, _coil)
		&"scythe", &"gyre":
			open = lerpf(OPEN.x, OPEN.y, clampf(_coil + _strike, 0.0, 1.0))
		&"flail":
			open = 0.06 if is_stuck() else lerpf(OPEN.x, OPEN.y * 1.1, _coil)
		&"delve":
			open = 0.02

	if _dead > 0.0:
		open = OPEN.y * 0.6

	_open = lerpf(_open, open, minf(delta * 26.0, 1.0)) if delta > 0.0 else open

	for index in PETALS:
		var bone: int = _petal_bones[index]

		_bones.set_bone_pose_rotation(
			bone,
			(
				Quaternion(_hinges[index], _open)
				* _bones.get_bone_rest(bone).basis.get_rotation_quaternion()
			)
		)


func _update_ribbon() -> void:
	var move: StringName = _move_name()
	var is_cut_move: bool = move == &"scythe" or move == &"gyre" or move == &"snap"
	var ok: bool = (
		is_cut_move
		and _move_cutting
		and not is_buried()
		and _dead <= 0.0
		and (_creature == null or _creature._stun <= 0.0)
	)

	if ok and is_inside_tree():
		var head_idx: int = _chain.bones[LINKS - 1]
		var neck_idx: int = _chain.bones[LINKS - 2]
		var head_w: Vector3 = _bones.global_transform * _bones.get_bone_global_pose(head_idx).origin
		var neck_w: Vector3 = _bones.global_transform * _bones.get_bone_global_pose(neck_idx).origin

		_jaw_base.global_position = neck_w
		_jaw_tip.global_position = head_w + _chain.ways[LINKS - 1] * 0.55

	_drive_ribbon(0, ok, _jaw_base, _jaw_tip, JAW_TRAIL, true)


func _hinge(index: int) -> Vector3:
	var bone: int = _petal_bones[index]
	var root: Vector3 = _bones.get_bone_global_rest(bone).origin
	var outward: Vector3 = Vector3(root.x, 0.0, root.z).normalized()
	var head: Basis = _bones.get_bone_global_rest(_bones.get_bone_parent(bone)).basis

	return (head.orthonormalized().inverse() * Vector3.UP.cross(outward)).normalized()


func _world() -> Node:
	return _creature.get_parent() if _creature != null else get_parent()
