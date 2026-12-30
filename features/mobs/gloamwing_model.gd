class_name GloamwingModel
extends ArtModel
## O corpo da Gloamwing, a mariposa de caverna (tools_src/build_gloamwing.py): quatro asas que
## batem, o peito com a cabeça, a barriga com a lanterna e seis pernas de gancho. Sem
## AnimationPlayer: voo, mergulho, arranhão, bater de asas, espiral e queda são guiados pelo
## relógio do golpe (CreatureArtist) e por CADENCE, com rastro nas pontas das asas e nas garras,
## emenda suave entre golpes ligados e folga garantida do chão mesmo no mergulho.

const MODEL: PackedScene = preload("res://art/creatures/gloamwing/gloamwing.glb")
const GLOW: String = "M_GloamGlow"
## A altura do peito em guarda, no mergulho e caída.
const HOVER: float = 1.3
const LOW: float = 0.95
const FALLEN: float = 0.16
const BOB: float = 0.12
## A barra e o cristal ficam em cima disto.
const TOP: float = 1.75
## Batidas por segundo e amplitude funda de asa (ref: moth-gloamwing-example em câmera lenta).
const BEATS: Vector3 = Vector3(5.0, 7.8, 11.5)
const BEAT_ANGLE: float = 0.94
const WING_ROOT: Vector3 = Vector3(0.09, 0.05, 0.02)
const HIND_ROOT: Vector3 = Vector3(0.08, 0.02, -0.1)
const LEGS: int = 6
## Brilho parado, no auge do aviso, e quanto antes do acerto ele sobe.
const SHINE: Vector2 = Vector2(1.1, 5.5)
const SHINES_BEFORE: float = 0.42
const LIGHT_COLOR: Color = Color(0.35, 0.95, 0.85)
const LIGHT_RANGE: float = 4.5
const LEAN: float = 0.22
const FLOOR_MARGIN: float = 0.04
const WING_TRAIL: Color = Color(0.35, 0.95, 0.85, 0.48)
const CLAW_TRAIL: Color = Color(0.84, 0.78, 1.0, 0.56)

static var _meshes: Dictionary[StringName, Mesh] = {}

var _body: Node3D = Node3D.new()
var _wings: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _belly: MeshInstance3D
var _wing_bases: Array[Node3D] = []
var _wing_tips: Array[Node3D] = []
var _claw_bases: Array[Node3D] = []
var _claw_tips: Array[Node3D] = []
var _phase: float = 0.0
var _seconds: float = 0.0
var _last_spot: Vector3
var _dead: float = 0.0
var _wing_ang: PackedFloat32Array = PackedFloat32Array()
var _wing_swp: PackedFloat32Array = PackedFloat32Array()
var _leg_rx: PackedFloat32Array = PackedFloat32Array()
var _leg_rz: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	add_child(_body)
	_body.position.y = HOVER
	_put(&"chest", _body, Vector3.ZERO)
	_belly = _put(&"belly", _body, Vector3(0.0, 0.0, -0.12))
	_wing_ang.resize(4)
	_wing_swp.resize(4)
	_leg_rx.resize(LEGS)
	_leg_rz.resize(LEGS)

	for side in [1.0, -1.0]:
		for piece: StringName in [&"fore_wing", &"hind_wing"]:
			var root: Vector3 = WING_ROOT if piece == &"fore_wing" else HIND_ROOT
			var joint: Node3D = Node3D.new()

			joint.position = root * Vector3(side, 1.0, 1.0)
			_body.add_child(joint)
			_put(piece, joint, Vector3.ZERO).scale = Vector3(side, 1.0, 1.0)
			_wings.append(joint)

			if piece == &"fore_wing":
				var base: Node3D = Node3D.new()
				var tip: Node3D = Node3D.new()

				base.position = Vector3(0.55 * side, 0.0, 0.24)
				tip.position = Vector3(1.12 * side, 0.0, 0.14)
				joint.add_child(base)
				joint.add_child(tip)
				_wing_bases.append(base)
				_wing_tips.append(tip)

	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var joint: Node3D = Node3D.new()

		joint.position = Vector3(0.07 * side, -0.08, 0.14 - 0.1 * (index % 3))
		_body.add_child(joint)
		_put(&"leg", joint, Vector3.ZERO).scale = Vector3(side, 1.0, 1.0)
		_legs.append(joint)

		if index == 0 or index == 3:
			var base: Node3D = Node3D.new()
			var tip: Node3D = Node3D.new()

			base.position = Vector3(0.14 * side, -0.18, 0.06)
			tip.position = Vector3(0.12 * side, -0.38, 0.14)
			joint.add_child(base)
			joint.add_child(tip)
			_claw_bases.append(base)
			_claw_tips.append(tip)

	_carry_light(_body, Vector3(0.0, 0.2, 0.3), LIGHT_COLOR, LIGHT_RANGE)
	_shine = _own_look(GLOW)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_phase = randf() * TAU
	_last_spot = global_position
	pose(0.0)


func top() -> float:
	return TOP


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var moved: float = global_position.distance_to(_last_spot)
	var speed: float = moved / maxf(delta, 0.001) if delta > 0.0 else 0.0
	var alarm: float = _alarm(SHINES_BEFORE)
	var beats: float = lerpf(BEATS.x, BEATS.y, clampf(speed / 4.0, 0.0, 1.0))
	var is_loose: bool = _creature != null and _creature._stun > 0.0

	_last_spot = global_position
	_seconds += delta

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.6)

	_track_move(delta)
	_phase += delta * TAU * lerpf(beats, BEATS.z, alarm) * (1.0 - _dead)
	_pose_torso(delta, speed, is_loose)
	_pose_wings(delta, is_loose)
	_pose_legs(delta, is_loose)

	if _dead <= 0.0:
		_guard_floor()

	_update_ribbons(is_loose)
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - 0.8 * _dead)
	_light.light_energy = lerpf(0.7, 2.6, alarm) * (1.0 - _dead)


func _pose_torso(delta: float, speed: float, is_loose: bool) -> void:
	var move: StringName = _move_name()
	var hover_y: float = HOVER + sin(_seconds * 2.3) * BOB + sin(_phase) * 0.055
	var walk_lean: float = LEAN * clampf(speed / 4.0, 0.2, 1.0)

	_pose_pos = Vector3(0.0, hover_y, 0.0)
	_pose_rot = Vector3(walk_lean, 0.0, sin(_seconds * 1.7) * 0.08 * (1.0 - _dead))
	_pose_scl = Vector3.ONE

	if _dead > 0.0:
		_pose_pos.y = lerpf(hover_y, FALLEN, _dead * _dead)
		_pose_rot = Vector3(0.15 * _dead, 0.0, 0.1 * _dead)
	elif is_loose:
		_pose_pos.y = LOW * 0.85
		_pose_rot = Vector3(sin(_seconds * 15.0) * 0.3, 0.0, cos(_seconds * 13.0) * 0.25)
	elif move != &"":
		_fill_move_torso(move)

	if _hold > 0.0 and not is_loose and _dead <= 0.0:
		_pose_pos.x += sin(_seconds * 60.0) * CADENCE.hold_tremble * _hold
		_pose_pos.y += cos(_seconds * 54.0) * CADENCE.hold_tremble * 0.7 * _hold

	_apply_body(_body, _pose_pos, Basis.from_euler(_pose_rot), delta, _pose_scl)


func _fill_move_torso(move: StringName) -> void:
	var clock: float = _artist()._clock
	var h: float = _hit_height * CADENCE.height_shift
	var c: float = _coil
	var s: float = _strike
	var th: float = _through
	var swg: float = _swing
	var a: float = _arc

	match move:
		&"swoop":
			var sy: float = HOVER + (0.34 + 0.1 * h) * c - 0.28 * s + 0.12 * th

			_pose_pos = Vector3(0.14 * a, sy, -0.18 * c + 0.24 * swg)
			_pose_rot = Vector3(-0.46 * c + 0.64 * s - 0.22 * th, 0.26 * a, -0.4 * a)
			_pose_scl = _squash_vec(1.0 - 0.08 * c + 0.12 * s - 0.1 * th, 0.82, 1.18)
		&"rake":
			var fin: float = 1.18 if _hit_index == 2 else 1.0
			var yaw_k: float = 0.25 if _hit_index == 2 else 1.0

			_pose_pos = Vector3(
				0.09 * a * yaw_k,
				LOW + 0.24 + (0.09 + 0.09 * h) * c - 0.05 * s * fin,
				-0.08 * c + 0.14 * swg * fin
			)
			_pose_rot = Vector3(-0.52 * c + 0.18 * s * fin, 0.5 * a * yaw_k, -0.32 * a * yaw_k)
			_pose_scl = _squash_vec(1.0 + 0.08 * c - 0.1 * th, 0.84, 1.16)
		&"wing_clap":
			_pose_pos = Vector3(
				0.06 * _hit_side * c,
				HOVER + (0.26 + 0.12 * h) * c - 0.16 * s,
				-0.26 * c + 0.3 * swg - 0.14 * th
			)
			_pose_rot = Vector3(-0.46 * c + 0.36 * s - 0.18 * th, 0.18 * a, -0.2 * _hit_side * c)
			_pose_scl = _squash_vec(1.0 + 0.12 * c - 0.16 * s + 0.08 * th, 0.8, 1.2)
		&"spiral":
			var sw: float = smoothstep(0.2, 0.32, clock) * (1.0 - smoothstep(0.84, 1.0, clock))

			_pose_pos = Vector3(0.0, HOVER - 0.14 * c + 0.14 * _hit_height * sw, -0.14 * c)
			_pose_rot = Vector3(
				-0.22 * c + (0.18 + 0.14 * h) * sw, -0.58 * c + 0.18 * th, -0.32 * _hit_side * sw
			)
			_pose_scl = _squash_vec(1.0 - 0.12 * c + 0.08 * sw, 0.84, 1.16)
		&"plummet":
			var asc: float = smoothstep(0.1, 0.56, clock) * (1.0 - smoothstep(0.62, 0.82, clock))
			var dive: float = smoothstep(0.62, 0.98, clock) * (1.0 - smoothstep(1.02, 1.14, clock))
			var hit_w: float = exp(-maxf(clock - 1.02, 0.0) * 7.5) if clock >= 1.02 else 0.0

			var rx: float = -0.54 * asc + 0.82 * dive - 0.26 * hit_w

			_pose_pos = Vector3(
				0.0, lerpf(HOVER, LOW + 0.08, clampf(dive + hit_w * 0.8, 0.0, 1.0)), 0.18 * dive
			)
			_pose_rot = Vector3(rx, 0.0, 0.24 * _hit_side * dive)
			_pose_scl = _squash_vec(1.0 + 0.16 * dive - 0.22 * hit_w, 0.76, 1.22)
		&"flit_back":
			var air: float = sin(clampf(inverse_lerp(0.04, 0.4, clock), 0.0, 1.0) * PI)
			var rx: float = -0.52 * air + 0.14 * _recover

			_pose_pos = Vector3(0.1 * _hit_side * air, HOVER + 0.18 * air - 0.08 * _recover, 0.0)
			_pose_rot = Vector3(rx, 0.2 * _hit_side * air, -0.32 * _hit_side * air)
			_pose_scl = _squash_vec(1.0 - 0.1 * _coil + 0.1 * air, 0.84, 1.16)


func _pose_wings(delta: float, is_loose: bool) -> void:
	var move: StringName = _move_name()
	var clock: float = _artist()._clock if move != &"" else 0.0
	var rate: float = 1.0 - exp(-26.0 * delta) if delta > 0.0 else 1.0

	for index in 4:
		var side: float = 1.0 if index < 2 else -1.0
		var is_hind: bool = index % 2 == 1
		var ang: float = sin(_phase - (0.42 if is_hind else 0.0)) * BEAT_ANGLE + 0.22
		var swp: float = 0.0

		if move != &"" and not is_loose and _dead <= 0.0:
			match move:
				&"swoop":
					var peak: float = 0.72 if not is_hind else 0.5

					ang = lerpf(ang, peak, _coil) * (1.0 - _strike) + 0.28 * _strike
					swp = -0.35 * _coil + 0.78 * _strike - 0.2 * _through
				&"rake":
					var bias: float = 0.28 * _arc * side

					ang = 0.45 + 0.55 * sin(_phase * 1.15 - (0.6 if is_hind else 0.0)) + bias
					swp = -0.32 * _coil + 0.18 * _strike
				&"wing_clap":
					var snap_a: float = -0.28 * _strike + 0.18 * _through

					ang = lerpf(ang, 1.32, _coil) * (1.0 - _strike) + snap_a
					swp = -0.48 * _coil + 0.96 * _strike + 0.18 * _through
				&"spiral":
					var s_in: float = smoothstep(0.2, 0.32, clock)
					var sw: float = s_in * (1.0 - smoothstep(0.84, 1.0, clock))

					ang = lerpf(ang, 0.95, _coil) * (1.0 - sw) + 0.12 * sw
					swp = 0.35 * _coil + 0.18 * sw
				&"plummet":
					var d_in: float = smoothstep(0.62, 0.98, clock)
					var dive: float = d_in * (1.0 - smoothstep(1.02, 1.15, clock))
					var hit_w: float = exp(-maxf(clock - 1.02, 0.0) * 6.0) if clock >= 1.02 else 0.0

					ang = lerpf(ang, 0.58, dive) * (1.0 - hit_w) + 0.18 * hit_w
					swp = 0.95 * dive - 0.35 * hit_w
				&"flit_back":
					var air: float = sin(clampf(inverse_lerp(0.04, 0.4, clock), 0.0, 1.0) * PI)

					ang = lerpf(ang, -0.25, air)
					swp = -0.62 * air

		if is_loose:
			ang *= 0.4
		ang = lerpf(ang, 0.08 if is_hind else 0.16, _dead)
		swp = lerpf(swp, 0.2, _dead)
		_wing_ang[index] = lerpf(_wing_ang[index], ang, rate)
		_wing_swp[index] = lerpf(_wing_swp[index], swp, rate)

		var yaw_b: Basis = Basis(Vector3.UP, _wing_swp[index] * side)
		var roll_b: Basis = Basis(Vector3.BACK, _wing_ang[index] * side)

		_wings[index].basis = yaw_b * roll_b

	_belly.rotation.x = -0.18 * sin(_phase) - _body.rotation.x * 0.35


func _pose_legs(delta: float, is_loose: bool) -> void:
	var move: StringName = _move_name()
	var rate: float = 1.0 - exp(-28.0 * delta) if delta > 0.0 else 1.0

	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var rx: float = 0.32 + 0.14 * sin(_seconds * 3.0 + index)
		var rz: float = side * 0.5 * _dead

		if move == &"rake" and not is_loose and _dead <= 0.0:
			if _hit_index == 2:
				rx = lerpf(0.35, -1.25, clampf(_strike + _through * 0.3, 0.0, 1.0))
				rz = side * lerpf(0.45, -0.28, _strike)
			elif side * _hit_side > 0.0:
				var prog: float = clampf((_arc * _hit_side + 1.0) * 0.5, 0.0, 1.0)

				rx = lerpf(0.42, -1.3, prog) + (index % 3) * 0.12
				rz = side * lerpf(0.38, -0.35, prog)
			else:
				rx = 0.25
		elif move == &"swoop" and not is_loose and _dead <= 0.0:
			rx = lerpf(0.4, -0.95, _strike)

		_leg_rx[index] = lerpf(_leg_rx[index], rx, rate)
		_leg_rz[index] = lerpf(_leg_rz[index], rz, rate)
		_legs[index].rotation = Vector3(_leg_rx[index], 0.0, _leg_rz[index])


## Garante que as pontas das asas (1,12 m), a cauda e as garras nunca atravessem o chão.
func _guard_floor() -> void:
	var curr_lift: Transform3D = _lift_transform()
	var xform: Transform3D = _body_in_creature
	var min_y: float = INF

	min_y = minf(min_y, (xform * Vector3(0.0, -0.18, 0.45)).y)
	min_y = minf(min_y, (xform * _belly.transform * Vector3(0.0, -0.18, -0.62)).y)
	for i in 4:
		var side: float = 1.0 if i < 2 else -1.0
		var wx: Transform3D = xform * _wings[i].transform

		if i % 2 == 0:
			min_y = minf(min_y, (wx * Vector3(1.12 * side, 0.0, 0.15)).y)
			min_y = minf(min_y, (wx * Vector3(1.0 * side, 0.0, -0.5)).y)
		else:
			min_y = minf(min_y, (wx * Vector3(0.82 * side, 0.0, -0.3)).y)
			min_y = minf(min_y, (wx * Vector3(0.55 * side, 0.0, -0.84)).y)
	for i in LEGS:
		var side: float = 1.0 if i < 3 else -1.0

		min_y = minf(min_y, (xform * _legs[i].transform * Vector3(0.14 * side, -0.4, 0.14)).y)

	if min_y < FLOOR_MARGIN:
		_body.position += curr_lift.basis.inverse() * Vector3(0.0, FLOOR_MARGIN - min_y, 0.0)
		_prev_body = _body.transform
		_body_in_creature = curr_lift * _body.transform


func _update_ribbons(is_loose: bool) -> void:
	var move: StringName = _move_name()
	var ok: bool = move != &"" and not is_loose and _dead <= 0.0
	var spin_on: bool = move == &"spiral" and _artist()._clock > 0.24 and _artist()._clock < 0.94
	var is_wing_move: bool = move == &"wing_clap" or move == &"swoop" or move == &"plummet"
	var wing_on: bool = ok and ((_move_cutting and is_wing_move) or spin_on)
	var rake_on: bool = ok and _move_cutting and move == &"rake"
	var claw_r: bool = rake_on and (_hit_index == 2 or _hit_side > 0.0)
	var claw_l: bool = rake_on and (_hit_index == 2 or _hit_side < 0.0)

	_drive_ribbon(0, wing_on, _wing_bases[0], _wing_tips[0], WING_TRAIL, true)
	_drive_ribbon(1, wing_on, _wing_bases[1], _wing_tips[1], WING_TRAIL, true)
	_drive_ribbon(2, claw_r, _claw_bases[0], _claw_tips[0], CLAW_TRAIL, false)
	_drive_ribbon(3, claw_l, _claw_bases[1], _claw_tips[1], CLAW_TRAIL, false)


static func _put(piece: StringName, parent: Node3D, spot: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	if _meshes.is_empty():
		var source: Node = MODEL.instantiate()

		TowerRoc.paint(source)
		for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(mesh.name)] = mesh.mesh
		source.free()

	shown.mesh = _meshes[piece]
	shown.position = spot
	parent.add_child(shown)
	return shown
