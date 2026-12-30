class_name LinkmiteModel
extends ArtModel
## Corpo do Linkmite: cabeça, PLATES placas e cauda (tools_src/westfold_mite.py) numa corrente que
## o código curva. Mantém a roda e a virada de costas da LinkmiteTactics, e encena os cinco golpes
## de chão (ShellArts.LINKMITE) dobrando a espinha inteira em S, empinando no shell_drop e
## chicoteando a cauda no tail_lash com rastro em arco, sem nenhuma placa atravessar o piso.

const MODELS: String = "res://art/westfold/%s.gltf"
const PLATES: int = 6
const SEGMENTS: int = PLATES + 2
const STEP: float = 0.235
const TAPER: Array[float] = [0.86, 0.98, 1.0, 0.98, 0.9, 0.78]
## Fechado, cada placa dobra este tanto sobre a de trás e a roda fica nesta altura.
const CURL: float = 0.86
const WHEEL_HEIGHT: float = 0.42
const STAND_HEIGHT: float = 0.048
const TOP: float = 0.62
const CURL_SPEED: float = 5.0
const ROLL_RADIUS: float = 0.5
const FLIP_SPEED: float = 6.0
const FLOOR_MARGIN: float = 0.022
const MANDIBLE_TRAIL: Color = Color(0.95, 0.76, 0.48, 0.46)
const TAIL_TRAIL: Color = Color(0.92, 0.62, 0.34, 0.52)

static var _meshes: Dictionary[String, Mesh] = {}

var _rings: Array[Node3D] = []
var _wheel: Node3D = Node3D.new()
var _jaw_base: Node3D = Node3D.new()
var _jaw_tip: Node3D = Node3D.new()
var _tail_base: Node3D = Node3D.new()
var _tail_tip: Node3D = Node3D.new()
var _curl: float = 0.0
var _flip: float = 0.0
var _rolled: float = 0.0
var _seconds: float = 0.0
var _last_spot: Vector3
var _line: PackedVector3Array = PackedVector3Array()
var _bend_pitch: float = 0.0
var _bend_yaw: float = 0.0
var _bend_tail: float = 0.0
var _bend_wave: float = 0.0
var _bend_arch: float = 0.0
var _bend_slam: float = 0.0


func _init() -> void:
	add_child(_wheel)
	_line.resize(SEGMENTS)

	for index in SEGMENTS:
		var piece: String = "mite_plate"
		var ring: MeshInstance3D = MeshInstance3D.new()

		if index == 0 or index == SEGMENTS - 1:
			piece = "mite_head" if index == 0 else "mite_tail"

		ring.mesh = _mesh_of(piece)
		ring.scale = Vector3.ONE * (TAPER[index - 1] if piece == "mite_plate" else 0.86)
		_wheel.add_child(ring)
		_rings.append(ring)

	_jaw_base.position = Vector3(0.0, 0.12, 0.14)
	_jaw_tip.position = Vector3(0.0, 0.08, 0.42)
	_rings[0].add_child(_jaw_base)
	_rings[0].add_child(_jaw_tip)
	_tail_base.position = Vector3(0.0, 0.14, -0.05)
	_tail_tip.position = Vector3(0.0, 0.1, -0.38)
	_rings[SEGMENTS - 1].add_child(_tail_base)
	_rings[SEGMENTS - 1].add_child(_tail_tip)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_last_spot = global_position
	pose(0.0)


func top() -> float:
	return TOP


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var tactics: LinkmiteTactics = (
		_creature.tactics as LinkmiteTactics if _creature != null else null
	)
	var is_balled: bool = tactics != null and tactics.is_balled()
	var is_flipped: bool = tactics != null and tactics.is_flipped(_creature)
	var is_dead: bool = _creature != null and _creature.vitals.is_dead()
	var moved: float = global_position.distance_to(_last_spot)
	var speed: float = moved / maxf(delta, 0.001) if delta > 0.0 else 0.0

	_last_spot = global_position
	_seconds += delta * (1.0 + minf(speed, 8.0) * 1.6)
	_curl = move_toward(_curl, 1.0 if is_balled else 0.0, delta * CURL_SPEED)
	_flip = move_toward(_flip, 1.0 if is_flipped else 0.0, delta * FLIP_SPEED)
	_rolled = _rolled + moved / ROLL_RADIUS if is_balled else 0.0

	if is_dead:
		_flip = move_toward(_flip, 1.0, delta * FLIP_SPEED * 2.0)

	_track_move(delta)
	_pose_wheel(is_balled, is_flipped, is_dead, delta)
	_pose_chain(is_balled, is_flipped, is_dead, delta)
	_guard_floor(is_balled, is_flipped or is_dead)
	_update_ribbons(is_balled, is_flipped, is_dead)


func _pose_wheel(is_balled: bool, is_flipped: bool, is_dead: bool, delta: float) -> void:
	var move: StringName = _move_name()
	var base_y: float = (
		lerpf(STAND_HEIGHT, WHEEL_HEIGHT, smoothstep(0.0, 1.0, _curl))
		+ 0.62 * sin(_flip * PI * 0.5)
	)
	var base_rot: Vector3 = Vector3(_rolled, 0.0, _flip * (PI + 0.12 * sin(_seconds * 9.0)))

	_pose_pos = Vector3(0.0, base_y, 0.0)
	_pose_rot = base_rot
	_pose_scl = Vector3.ONE

	if not is_balled and not is_flipped and not is_dead and _curl < 0.1 and _flip < 0.1:
		if _creature != null and _creature._stun > 0.0:
			_pose_rot.z += sin(_seconds * 17.0) * 0.18
		elif move != &"":
			_fill_move_wheel(move)

	_apply_body(_wheel, _pose_pos, Basis.from_euler(_pose_rot), delta, _pose_scl)


func _fill_move_wheel(move: StringName) -> void:
	var clock: float = _artist()._clock
	var h: float = _hit_height * CADENCE.height_shift
	var c: float = _coil
	var s: float = _strike
	var th: float = _through
	var swg: float = _swing
	var a: float = _arc

	match move:
		&"mandibles":
			_pose_pos += Vector3(0.08 * a, (0.04 + 0.04 * h) * c, -0.18 * c + 0.24 * swg)
			_pose_rot = Vector3((-0.12 - 0.1 * h) * c + 0.14 * s, 0.34 * a, -0.16 * a)
			_pose_scl = _squash_vec(1.0 - 0.1 * c + 0.1 * s - 0.12 * th, 0.78, 1.2)
		&"double_snap":
			_pose_pos += Vector3(0.12 * a, 0.04 * h * c, -0.14 * c + 0.22 * swg)
			_pose_rot = Vector3((-0.1 - 0.1 * h) * c + 0.14 * s, 0.44 * a, -0.22 * a)
			_pose_scl = _squash_vec(1.0 - 0.08 * c + 0.1 * s - 0.1 * th, 0.78, 1.2)
		&"scuttle":
			var rush: float = smoothstep(0.08, 0.22, clock) * (1.0 - smoothstep(0.5, 0.6, clock))
			var wag: float = sin(clock * 24.0) * rush

			_pose_pos += Vector3(0.08 * wag + 0.06 * a, 0.0, 0.2 * swg)
			_pose_rot = Vector3(0.08 * rush + 0.12 * s, 0.22 * wag + 0.3 * a, 0.14 * wag - 0.14 * a)
			_pose_scl = _squash_vec(1.0 - 0.12 * rush - 0.1 * th, 0.78, 1.2)
		&"tail_lash":
			var sw: float = smoothstep(0.22, 0.32, clock) * (1.0 - smoothstep(0.68, 0.85, clock))

			_pose_pos += Vector3(0.0, 0.06 * sw, -0.1 * c)
			_pose_rot = Vector3(-0.08 * c + 0.08 * sw, -0.58 * c + 0.16 * th, -0.18 * sw + 0.12 * c)
			_pose_scl = _squash_vec(1.0 - 0.1 * c + 0.08 * sw, 0.78, 1.2)
		&"shell_drop":
			var slam: float = exp(-maxf(clock - 0.8, 0.0) * 9.0) if clock >= 0.8 else 0.0
			var lift_rx: float = _lift_transform().basis.get_euler().x
			# No impacto, o ArtBody mergulha +22 graus abaixo do chão; a casca chapa plana no piso.
			var catch_x: float = -maxf(lift_rx, 0.0) * 0.88

			_pose_pos += Vector3(sin(clock * 60.0) * 0.012 * slam, 0.0, -0.03 * c + 0.04 * s)
			_pose_rot = Vector3(catch_x, 0.12 * _hit_side * c, sin(clock * 46.0) * 0.05 * slam)
			_pose_scl = _squash_vec(1.0 + 0.08 * c - 0.22 * slam, 0.74, 1.18)


## Dobra as 8 placas no espaço da roda: bola quando rola, espinha em S/empinada/chicote nos golpes.
func _pose_chain(is_balled: bool, is_flipped: bool, is_dead: bool, delta: float) -> void:
	var move: StringName = _move_name()
	var can_act: bool = (
		move != &""
		and not is_balled
		and not is_flipped
		and not is_dead
		and _curl < 0.15
		and _flip < 0.15
	)
	var w_pitch: float = 0.0
	var w_yaw: float = 0.0
	var w_tail: float = 0.0
	var w_wave: float = 0.0
	var w_arch: float = 0.0
	var w_slam: float = 0.0

	if can_act:
		var clock: float = _artist()._clock

		match move:
			&"mandibles":
				w_pitch = -0.32 * _coil + 0.28 * _strike
				w_yaw = 0.42 * _arc
				w_arch = 0.22 * _coil - 0.1 * _through
			&"double_snap":
				w_pitch = -0.24 * _coil + 0.22 * _strike
				w_yaw = 0.56 * _arc
				w_arch = 0.14 * _coil
			&"scuttle":
				var r_in: float = smoothstep(0.08, 0.22, clock)
				var rush: float = r_in * (1.0 - smoothstep(0.5, 0.62, clock))

				w_wave = 0.3 * rush
				w_pitch = 0.18 * _strike - 0.12 * _coil
				w_yaw = 0.42 * _arc
			&"tail_lash":
				var sw_in: float = smoothstep(0.22, 0.32, clock)
				var sw: float = sw_in * (1.0 - smoothstep(0.68, 0.86, clock))

				w_tail = -0.84 * sw + 0.52 * _coil
				w_arch = 0.2 * sw
			&"shell_drop":
				w_arch = 0.34 * _coil * (1.0 - _strike)
				w_pitch = -0.26 * _coil + 0.22 * _strike
				w_slam = exp(-maxf(clock - 0.8, 0.0) * 8.0) if clock >= 0.8 else 0.0

	var rate: float = 1.0 - exp(-24.0 * delta) if delta > 0.0 else 1.0

	_bend_pitch = lerpf(_bend_pitch, w_pitch, rate)
	_bend_yaw = lerpf(_bend_yaw, w_yaw, rate)
	_bend_tail = lerpf(_bend_tail, w_tail, rate)
	_bend_wave = lerpf(_bend_wave, w_wave, rate)
	_bend_arch = lerpf(_bend_arch, w_arch, rate)
	_bend_slam = lerpf(_bend_slam, w_slam, rate)

	var bend: float = CURL * smoothstep(0.0, 1.0, _curl)
	var spot: Vector2 = Vector2.ZERO
	var heading: float = -bend * (PLATES + 1) * 0.5
	var sum: Vector2 = Vector2.ZERO

	for index in SEGMENTS:
		_line[index] = Vector3(spot.x, spot.y, heading)
		sum += spot
		heading += bend
		spot += Vector2(cos(heading - bend * 0.5), -sin(heading - bend * 0.5)) * -STEP

	sum /= float(SEGMENTS)

	var free: float = (1.0 - _curl) * (1.0 - _flip)
	var rear_angle: float = maxf(-_lift_transform().basis.get_euler().x, 0.0)

	for index in SEGMENTS:
		var share: float = float(index) / float(SEGMENTS - 1)
		var front_w: float = (1.0 - share) * (1.0 - share)
		var tail_w: float = share * share
		var ripple: float = sin(_seconds * 7.0 - index * 0.9) * (1.0 - _curl)
		var scurry: float = sin(_seconds * 19.0 - index * 1.1) * _bend_wave
		var tail_anchor: float = maxf(share - 0.35, 0.0) * sin(rear_angle) * 0.85 * free
		var yaw_off: float = (_bend_yaw * (0.5 - share) + _bend_tail * tail_w + scurry * 0.9) * free
		var pitch_off: float = (
			(_bend_pitch * front_w - _bend_arch * (0.45 - share) + tail_w * rear_angle * 0.7) * free
		)
		var arch_y: float = maxf(_bend_arch, 0.0) * front_w * 0.32 * free + tail_anchor
		var sway_lat: float = (
			_bend_yaw * (0.42 - share) * 0.34 + _bend_tail * tail_w * 0.42 + scurry * 0.12
		)
		## Ondulação lateral propagada placa por placa (ref: centopeia/escorpião).
		var lat_x: float = ripple * 0.028 + sway_lat * free
		var seg_y: float = _line[index].y - sum.y + 0.024 * ripple * (1.0 - _bend_slam) + arch_y
		var seg_z: float = _line[index].x - sum.x

		_rings[index].position = Vector3(lat_x, seg_y, seg_z)
		_rings[index].rotation = Vector3(_line[index].z + pitch_off, yaw_off, ripple * 0.11)


## Nenhuma placa, cabeça, cauda ou perninha entra no chão. Em pé, a cauda fica nele e a espinha
## cede placa por placa onde a frente encosta; em bola ou de costas, sobe o corpo todo.
func _guard_floor(is_balled: bool, is_inverted: bool) -> void:
	var lift: Transform3D = _lift_transform()
	var is_whole: bool = is_balled or is_inverted or _curl > 0.0 or _flip > 0.0
	var lowest: float = INF

	if is_whole:
		for index in SEGMENTS:
			lowest = minf(lowest, _low_of(index, true))

		lowest = minf(lowest - FLOOR_MARGIN, 0.0)
	else:
		lowest = _low_of(SEGMENTS - 1, false) - FLOOR_MARGIN

	_wheel.position -= lift.basis.inverse() * Vector3(0.0, lowest, 0.0)
	_prev_body = _wheel.transform
	_body_in_creature = lift * _wheel.transform

	if is_whole:
		return

	for index in SEGMENTS:
		var under: float = FLOOR_MARGIN - _low_of(index, false)

		if under > 0.0:
			_rings[index].position += _body_in_creature.basis.inverse() * Vector3(0.0, under, 0.0)


## A altura do ponto mais baixo desta placa, no espaço do bicho.
func _low_of(index: int, is_on_its_back: bool) -> float:
	var ring: Transform3D = _body_in_creature * _rings[index].transform
	var low: float = INF

	if is_on_its_back:
		return minf((ring * Vector3(0.0, 0.56, 0.0)).y, (ring * Vector3(0.0, -0.04, 0.0)).y)

	for side: float in [-0.43, 0.43]:
		for along: float in [-0.15, 0.15]:
			low = minf(low, (ring * Vector3(side, -0.05, along)).y)

	if index == 0:
		low = minf(low, (ring * Vector3(0.0, 0.05, 0.52)).y)
	elif index == SEGMENTS - 1:
		low = minf(low, (ring * Vector3(0.0, 0.06, -0.36)).y)

	return low


func _update_ribbons(is_balled: bool, is_flipped: bool, is_dead: bool) -> void:
	var move: StringName = _move_name()
	var alive: bool = not is_balled and not is_flipped and not is_dead
	var ok: bool = alive and (_creature == null or _creature._stun <= 0.0)
	var bite_cut: bool = ok and _move_cutting and (move == &"mandibles" or move == &"double_snap")
	var spin_tail: bool = (
		move == &"tail_lash" and _artist()._clock > 0.25 and _artist()._clock < 0.78
	)
	var tail_cut: bool = ok and (spin_tail or (move == &"tail_lash" and _move_cutting))

	_drive_ribbon(0, bite_cut, _jaw_base, _jaw_tip, MANDIBLE_TRAIL, true)
	_drive_ribbon(1, tail_cut, _tail_base, _tail_tip, TAIL_TRAIL, true)


static func _mesh_of(piece: String) -> Mesh:
	if not _meshes.has(piece):
		var model: Node = (load(MODELS % piece) as PackedScene).instantiate()

		_meshes[piece] = (
			(model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		)
		model.free()

	return _meshes[piece]
