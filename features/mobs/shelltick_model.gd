class_name ShelltickModel
extends ArtModel
## O corpo do Shelltick: casco, saco de sangue, cabeça e oito pernas de duas partes
## (tools_src/build_shelltick.py) que o código move. Mantém todas as posturas da ShelltickTactics
## (teto, queda, bote nas costas, saco cheio) e encena os golpes de chão do repertório com corpo
## inteiro, oito pernas presas ao chão por IK exato (sem patinar nem atravessar o piso) e rastro
## nas garras dianteiras.

const MODEL: PackedScene = preload("res://art/creatures/shelltick/shelltick.glb")
const TALL: float = 0.3
const TOP: float = 0.62
const LEGS: int = 8
## Do meio da casca até a junta da perna, e para onde cada uma aponta (graus, da frente para trás).
const HIP: Vector2 = Vector2(0.27, 0.3)
const SPREAD: Array[float] = [-52.0, -18.0, 16.0, 50.0]
const KNEE: Vector3 = Vector3(0.3, 0.1, 0.0)
const THIGH_VEC: Vector2 = Vector2(0.3, 0.1)
const SHIN_VEC: Vector2 = Vector2(0.21, -0.33)
const FOOT_REACH: float = 0.44
const FOOT_CLEAR: float = 0.016
## Passo alto e rápido de aranha nas 8 pernas (ref: insect-shelltick-linkmite-example tarântula).
const STEP_CFG: Vector4 = Vector4(0.22, 0.36, 0.145, 0.125)
const RESET_STEP_GAP: float = 0.8
const SWELLS: float = 1.1
## Cheio, o saco sobe por cima da casca e para trás, em vez de atravessar o chão.
const SAC_LIFT: float = 0.24
const SAC_BACK: float = 0.2
const GLOW: Color = Color(1.0, 0.16, 0.08)
const ON_BACK: Vector3 = Vector3(0.0, 1.12, 0.02)
const FLOOR_MARGIN: float = 0.02
const SHIN_TIP: Vector3 = Vector3(0.21, -0.33, 0.0)
const CLAW_TRAIL: Color = Color(0.96, 0.96, 1.0, 0.58)

static var _meshes: Dictionary[StringName, Mesh] = {}

var _tactics: ShelltickTactics
var _body: Node3D = Node3D.new()
## Casco, saco e cabeça ficam em _torso para achatar sem deformar as oito pernas.
var _torso: Node3D = Node3D.new()
var _sac: MeshInstance3D
var _head: MeshInstance3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _claw_bases: Array[Node3D] = []
var _claw_tips: Array[Node3D] = []
var _seconds: float = 0.0
var _last_spot: Vector3
var _dead: float = 0.0
var _swell: float = 0.0
var _skin: StandardMaterial3D


func _init() -> void:
	var homes: PackedVector3Array = PackedVector3Array()

	add_child(_body)
	_body.add_child(_torso)
	_add(&"shell", _torso, Vector3(0.0, 0.03, 0.0))
	_sac = _add(&"sac", _torso, Vector3(0.0, 0.0, -0.08))
	_head = _add(&"head", _torso, Vector3(0.0, -0.01, 0.42))
	_skin = (_sac.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	_skin.emission = GLOW
	_sac.set_surface_override_material(0, _skin)
	homes.resize(LEGS)

	for index in LEGS:
		var side: float = 1.0 if index < 4 else -1.0
		var angle: float = deg_to_rad(SPREAD[index % 4]) * side
		var joint: Node3D = Node3D.new()
		var knee: Node3D = Node3D.new()

		joint.position = Vector3(HIP.x * side, 0.0, -HIP.y * (index % 4 - 1.5) * 0.62)
		_body.add_child(joint)
		_add(&"thigh", joint, Vector3.ZERO)
		knee.position = KNEE
		joint.add_child(knee)
		_add(&"shin", knee, Vector3.ZERO)
		_thighs.append(joint)
		_shins.append(knee)
		homes[index] = Vector3(
			joint.position.x + cos(angle) * FOOT_REACH * side,
			FOOT_CLEAR,
			joint.position.z - sin(angle) * FOOT_REACH * side
		)

		if index == 0 or index == 4:
			var base: Node3D = Node3D.new()
			var tip: Node3D = Node3D.new()

			base.position = Vector3(0.08, -0.08, 0.0)
			tip.position = Vector3(0.21, -0.33, 0.0)
			knee.add_child(base)
			knee.add_child(tip)
			_claw_bases.append(base)
			_claw_tips.append(tip)

	_planted = PlantedLegs.new(homes, 4, FOOT_CLEAR, STEP_CFG)
	_planted.set_bones(THIGH_VEC, SHIN_VEC, SHIN_TIP)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_tactics = _creature.tactics as ShelltickTactics if _creature != null else null
	_last_spot = global_position
	_planted.reset(_creature_transform())
	pose(0.0)


func top() -> float:
	return TOP


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	if _creature != null and _tactics == null:
		_tactics = _creature.tactics as ShelltickTactics

	if _tactics != null and _tactics.perch < 0.0 and is_inside_tree():
		_tactics.find_perch(_creature)

	var moved: Vector3 = global_position - _last_spot
	var speed: float = moved.length() / maxf(delta, 0.001) if delta > 0.0 else 0.0
	var step: ShelltickTactics.Step = (
		_tactics.step if _tactics != null else ShelltickTactics.Step.WALK
	)
	var is_loose: bool = _creature != null and _creature._stun > 0.0
	var wanted: float = _tactics.blood if _tactics != null else 0.0

	_last_spot = global_position
	_seconds += delta * (0.6 + minf(speed, 6.0) * 0.55)
	_swell = lerpf(_swell, wanted, minf(delta * 4.0, 1.0)) if delta > 0.0 else wanted
	_update_vel(moved, delta, RESET_STEP_GAP)

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 3.0)

	_track_move(delta)
	_pose_sac_and_head(step)
	_place(step, is_loose, delta)
	_pose_legs(step, is_loose, delta)


## Onde o corpo está: teto, queda, bote, costas, ou golpes de chão com corpo inteiro.
func _place(step: ShelltickTactics.Step, is_loose: bool, delta: float) -> void:
	var high: float = maxf(_tactics.perch, TALL) if _tactics != null else TALL
	var share: float = _tactics.progress() if _tactics != null else 0.0
	var rot_basis: Basis = Basis.IDENTITY
	var guard: bool = true

	_pose_pos = Vector3.UP * TALL
	_pose_rot = Vector3.ZERO
	_pose_scl = Vector3.ONE

	if is_loose or _dead > 0.0:
		_pose_pos = Vector3.UP * (TALL + 0.04)
		rot_basis = Basis(Vector3.BACK, PI + sin(_seconds * 8.0) * 0.12 * (1.0 - _dead))
	elif step == ShelltickTactics.Step.HANG:
		guard = false
		_pose_pos = _hung_at(high)
		rot_basis = _hanging() * Basis(Vector3.BACK, sin(_seconds * 1.3) * 0.05)
	elif step == ShelltickTactics.Step.DROP:
		var fallen: float = pow(clampf((share - 0.25) / 0.75, 0.0, 1.0), 2.0)

		guard = false
		_pose_pos = (_hung_at(high) + Vector3.DOWN * minf(share, 0.25) * 0.8).lerp(
			Vector3.UP * TALL, fallen
		)
		rot_basis = Basis(_hanging().get_rotation_quaternion().slerp(Quaternion.IDENTITY, fallen))
	elif step == ShelltickTactics.Step.CROUCH:
		_pose_pos = Vector3(0.0, TALL * 0.85, 0.0)
		rot_basis = Basis.from_euler(Vector3(-0.18, 0.0, 0.0))
	elif step == ShelltickTactics.Step.LEAP:
		_pose_pos = Vector3(0.0, TALL + sin(share * PI) * 0.75, 0.0)
		rot_basis = Basis.from_euler(Vector3(-0.45 + share * 0.65, 0.0, 0.0))
	elif step == ShelltickTactics.Step.LATCH:
		guard = false
		_pose_pos = ON_BACK + Vector3(0.0, sin(_seconds * 9.0) * 0.015, 0.0)
		rot_basis = Basis(Vector3.RIGHT, -PI * 0.5)
	elif _move_name() != &"":
		_fill_move_torso(_move_name())
		rot_basis = Basis.from_euler(_pose_rot)
	else:
		_pose_pos.y += sin(_seconds * 4.4) * 0.018
		rot_basis = Basis.from_euler(Vector3(0.0, 0.0, sin(_seconds * 2.6) * 0.04))

	if _hold > 0.0 and guard and not is_loose and _dead <= 0.0:
		_pose_pos.x += sin(_seconds * 60.0) * CADENCE.hold_tremble * _hold

	_apply_body(_body, _pose_pos, rot_basis, delta, Vector3.ONE)
	_torso.scale = (
		_torso.scale.lerp(_pose_scl, 1.0 - exp(-22.0 * delta)) if delta > 0.0 else _pose_scl
	)

	if guard:
		_guard_floor()


## Coreografia de corpo inteiro para os 5 golpes de chão de ShellArts.SHELLTICK.
func _fill_move_torso(move: StringName) -> void:
	var clock: float = _artist()._clock
	var h_off: float = _hit_height * CADENCE.height_shift

	match move:
		&"nip":
			_pose_pos.y += (0.04 + 0.05 * h_off) * _coil - 0.03 * _strike
			_pose_pos.z += -0.14 * _coil + 0.2 * _swing
			_pose_pos.x += 0.06 * _arc
			_pose_rot = Vector3(
				(-0.16 - 0.1 * h_off) * _coil + 0.2 * _strike - 0.06 * _through,
				0.34 * _arc,
				-0.2 * _arc
			)
			_pose_scl = _squash_vec(1.0 - 0.1 * _coil + 0.12 * _strike - 0.1 * _through, 0.75, 1.24)
		&"leg_rake":
			var finish: float = 1.35 if _hit_index == 2 else 1.0

			_pose_pos.y += 0.18 * _coil * finish + 0.09 * _strike + 0.04 * h_off
			_pose_pos.z += -0.14 * _coil + 0.18 * _swing * finish
			_pose_pos.x += 0.09 * _arc * (0.25 if _hit_index == 2 else 1.0)
			_pose_rot = Vector3(
				(-0.28 * finish - 0.08 * h_off) * _coil + 0.2 * _strike * finish,
				0.48 * _arc * (0.2 if _hit_index == 2 else 1.0),
				-0.26 * _arc * (0.3 if _hit_index == 2 else 1.0)
			)
			_pose_scl = _squash_vec(1.0 + 0.08 * _coil - 0.12 * _through * finish, 0.75, 1.24)
		&"hop_nip":
			var air: float = smoothstep(0.26, 0.36, clock) * (1.0 - smoothstep(0.52, 0.6, clock))
			var land: float = exp(-maxf(clock - 0.55, 0.0) * 11.0) if clock >= 0.55 else 0.0
			var dive: float = smoothstep(0.4, 0.54, clock) * air

			_pose_pos.y += -0.04 * _coil - 0.04 * land
			_pose_pos.z += -0.12 * _coil + 0.16 * air + 0.08 * _through
			_pose_rot = Vector3(
				-0.26 * _coil - 0.22 * air * (1.0 - dive) + 0.38 * dive,
				0.22 * _hit_side * _coil,
				-0.18 * _hit_side * air
			)
			_pose_scl = _squash_vec(1.0 - 0.16 * _coil + 0.16 * air - 0.18 * land, 0.75, 1.24)
		&"spin_legs":
			var spin_w: float = smoothstep(0.18, 0.28, clock) * (1.0 - smoothstep(0.6, 0.72, clock))

			_pose_pos.y += 0.12 * spin_w - 0.03 * _coil
			_pose_rot = Vector3(
				(0.14 + 0.08 * _hit_height) * spin_w - 0.16 * _coil,
				-0.58 * _coil + 0.16 * _through,
				-0.2 * _hit_side * spin_w + 0.14 * _coil
			)
			_pose_scl = _squash_vec(1.0 - 0.14 * _coil + 0.08 * spin_w, 0.75, 1.24)
		&"scuttle_back":
			var run: float = sin(clampf(inverse_lerp(0.05, 0.4, clock), 0.0, 1.0) * PI)

			_pose_pos.y += -0.02 * _coil + 0.03 * run - 0.03 * _recover
			_pose_rot = Vector3(
				0.14 * run - 0.2 * _recover, 0.24 * _hit_side * run, -0.14 * _hit_side * run
			)
			_pose_scl = _squash_vec(1.0 - 0.12 * _recover, 0.75, 1.24)


## Mantém casco, saco de sangue (mesmo inchado) e cabeça acima do piso.
func _guard_floor() -> void:
	var curr_lift: Transform3D = _lift_transform()
	var xform: Transform3D = _body_in_creature * _torso.transform
	var head_x: Transform3D = xform * _head.transform
	var min_y: float = INF
	var sac_bot: float = -0.22 + 0.02 * _swell
	var sac_back: float = -0.48 - 0.44 * _swell
	var sac_side: float = 0.33 * (1.0 + 0.5 * _swell)

	min_y = minf(min_y, (xform * Vector3(0.0, sac_bot, -0.08 - 0.2 * _swell)).y)
	min_y = minf(min_y, (xform * Vector3(0.0, sac_bot + 0.05, sac_back)).y)
	min_y = minf(min_y, (xform * Vector3(sac_side, sac_bot + 0.07, -0.08)).y)
	min_y = minf(min_y, (xform * Vector3(-sac_side, sac_bot + 0.07, -0.08)).y)
	min_y = minf(min_y, (head_x * Vector3(0.0, -0.08, 0.34)).y)
	min_y = minf(min_y, (head_x * Vector3(0.12, -0.06, 0.31)).y)
	min_y = minf(min_y, (head_x * Vector3(-0.12, -0.06, 0.31)).y)
	min_y = minf(min_y, (xform * Vector3(0.0, 0.29, 0.0)).y)
	min_y = minf(min_y, (xform * Vector3(0.46, 0.0, 0.0)).y)
	min_y = minf(min_y, (xform * Vector3(-0.46, 0.0, 0.0)).y)

	if min_y < FLOOR_MARGIN:
		_body.position += curr_lift.basis.inverse() * Vector3(0.0, FLOOR_MARGIN - min_y, 0.0)
		_prev_body = _body.transform
		_body_in_creature = curr_lift * _body.transform


func _pose_sac_and_head(step: ShelltickTactics.Step) -> void:
	var move: StringName = _move_name()
	var bite_pitch: float = 0.0
	var bite_yaw: float = 0.0

	if move == &"nip" or move == &"hop_nip":
		bite_pitch = -0.35 * _coil + 0.42 * _strike
		bite_yaw = 0.24 * _arc
	elif move == &"leg_rake":
		bite_pitch = -0.25 * _coil + 0.22 * _strike
		bite_yaw = 0.28 * _arc

	_sac.scale = Vector3(1.0 + _swell * 0.5, 1.0 + _swell * SWELLS, 1.0 + _swell * 0.6)
	_sac.position = Vector3(0.0, -0.02 + _swell * SAC_LIFT, -0.08 - _swell * SAC_BACK)
	_skin.emission_enabled = _swell > 0.05
	_skin.emission_energy_multiplier = _swell * (0.3 + 0.18 * sin(_seconds * 7.0))
	_head.rotation = Vector3(
		(
			0.12 * sin(_seconds * 5.0)
			+ (0.5 if step == ShelltickTactics.Step.LATCH else 0.0)
			+ bite_pitch
		),
		bite_yaw,
		0.0
	)


func _hanging() -> Basis:
	var upside_down: Basis = Basis(Vector3.BACK, PI)

	if _tactics == null:
		return upside_down

	return Basis(Quaternion(Vector3.DOWN, _tactics.hold.normalized())) * upside_down


func _hung_at(high: float) -> Vector3:
	return Vector3.UP * high + (_tactics.hold if _tactics != null else Vector3.DOWN) * TALL * 0.7


func _pose_legs(step: ShelltickTactics.Step, is_loose: bool, delta: float) -> void:
	var move: StringName = _move_name()
	var is_tactic_air: bool = (
		step == ShelltickTactics.Step.HANG
		or step == ShelltickTactics.Step.DROP
		or step == ShelltickTactics.Step.LEAP
		or step == ShelltickTactics.Step.LATCH
	)
	var curr_lift: Transform3D = _lift_transform()
	var airborne: bool = curr_lift.origin.y > 0.12
	var spin_active: bool = (
		move == &"spin_legs" and _artist()._clock > 0.18 and _artist()._clock < 0.7
	)
	var xform: Transform3D = _creature_transform()
	var inv: Transform3D = xform.affine_inverse()

	if not _planted.is_ready():
		_planted.reset(xform)
	_planted.begin_pose(_body_in_creature)

	for index in LEGS:
		if is_tactic_air or is_loose or _dead > 0.0:
			_bend_tactic(index, step, is_loose)
			continue

		var side: float = 1.0 if index < 4 else -1.0
		var is_front: bool = index % 4 == 0
		var home: Vector3 = _planted.homes[index]
		var is_ground: bool = false
		var wanted: Vector3

		if move == &"leg_rake" and is_front:
			wanted = _rake_claw(side)
			_planted.sync(index, xform)
		elif spin_active:
			wanted = _spin_blade(index, side)
			_planted.sync(index, xform)
		elif airborne:
			wanted = Vector3(
				home.x * 0.95,
				maxf(curr_lift.origin.y + (0.14 if is_front else 0.2), 0.1),
				home.z + (0.28 if is_front else -0.14)
			)
			_planted.sync(index, xform)
		elif move == &"nip" and is_front and (_coil > 0.2 or _strike > 0.2):
			wanted = Vector3(
				home.x * (1.12 - 0.24 * _strike),
				FOOT_CLEAR + 0.18 * _coil + 0.12 * _strike,
				home.z + 0.22 * _strike - 0.06 * _coil
			)
			_planted.sync(index, xform)
		else:
			wanted = _planted.step(index, xform, inv, _vel, delta)
			is_ground = true

		var foot_c: Vector3 = _planted.blend(index, wanted, is_ground, delta)

		_planted.apply(_thighs[index], _shins[index], foot_c)

	var can_cut: bool = not is_tactic_air and not is_loose and _dead <= 0.0 and _move_cutting
	var cut_r: bool = (
		can_cut
		and (move == &"spin_legs" or (move == &"leg_rake" and (_hit_index == 2 or _hit_side > 0.0)))
	)
	var cut_l: bool = (
		can_cut
		and (move == &"spin_legs" or (move == &"leg_rake" and (_hit_index == 2 or _hit_side < 0.0)))
	)

	_drive_ribbon(0, cut_r, _claw_bases[0], _claw_tips[0], CLAW_TRAIL, false)
	_drive_ribbon(1, cut_l, _claw_bases[1], _claw_tips[1], CLAW_TRAIL, false)


## Arco de corte da garra dianteira no leg_rake: alterna lado e altura, fecha em tesoura no 3o.
func _rake_claw(side: float) -> Vector3:
	if _hit_index == 2:
		var t: float = clampf(_strike + _through * 0.3, 0.0, 1.0)

		return Vector3(
			side * lerpf(0.66, 0.16, t),
			lerpf(0.56, 0.24, clampf(_strike, 0.0, 1.0)),
			lerpf(0.32, 0.78, clampf(_strike + _through * 0.2, 0.0, 1.0))
		)

	if side * _hit_side <= 0.0:
		return Vector3(side * 0.56, 0.24 + 0.1 * _coil, 0.34 - 0.08 * _coil)

	var progress: float = clampf((_arc * _hit_side + 1.0) * 0.5, 0.0, 1.0)
	var slash_y: float = lerpf(0.52 + 0.12 * _hit_height, 0.22 - 0.06 * _hit_height, progress)

	return Vector3(
		side * lerpf(0.66, -0.12, progress),
		maxf(slash_y, 0.16),
		0.34 + sin(progress * PI) * 0.44 + 0.14 * _strike
	)


func _spin_blade(index: int, side: float) -> Vector3:
	var angle: float = deg_to_rad(SPREAD[index % 4]) * side
	var flare: float = 0.62 if index % 4 == 0 else 0.52

	return Vector3(
		_thighs[index].position.x + cos(angle) * flare * side,
		0.24 + 0.05 * sin(_seconds * 16.0 + index),
		_thighs[index].position.z - sin(angle) * flare * side
	)


func _bend_tactic(index: int, step: ShelltickTactics.Step, is_loose: bool) -> void:
	var side: float = 1.0 if index < 4 else -1.0
	var lift: float = 0.04 * sin(_seconds * 2.0 + index)
	var swing: float = 0.0
	var fold: float = 0.35 if step == ShelltickTactics.Step.LATCH else -0.15
	var turn: float = deg_to_rad(SPREAD[index % 4]) * side

	if step == ShelltickTactics.Step.DROP or step == ShelltickTactics.Step.LEAP:
		lift = 0.7
		swing = 0.2 * sin(_seconds * 20.0 + index)
		fold = -0.5
	elif is_loose or _dead > 0.0:
		lift = lerpf(0.45 + 0.22 * sin(_seconds * 12.0 + index * 2.0), 0.15, _dead)
		fold = lerpf(0.1, 0.75, _dead)

	_thighs[index].basis = (
		Basis(Vector3.UP, (0.0 if side > 0.0 else PI) + turn + swing) * Basis(Vector3.BACK, lift)
	)
	_shins[index].basis = Basis(Vector3.BACK, -fold - lift * 0.5)


func _add(piece: StringName, parent: Node3D, spot: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	if _meshes.is_empty():
		var scene: Node = MODEL.instantiate()

		TowerRoc.paint(scene)

		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(part.name)] = part.mesh

		scene.free()

	shown.mesh = _meshes[piece]
	shown.position = spot
	parent.add_child(shown)

	return shown
