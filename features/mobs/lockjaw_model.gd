class_name LockjawModel
extends ArtModel
## O corpo do Lockjaw: o baú do kit do castelo, igual ao DungeonChest, com o que mora nele
## (tools_src/build_lockjaw.py): duas gengivas de dentes, a língua em gomos, dois olhos de haste, a
## barriga mole e seis pernas de duas partes. Sem AnimationPlayer: corpo, boca, língua e pernas são
## guiados pelo relógio do golpe (CreatureArtist), com as pernas presas ao chão (PlantedLegs).

const MODEL: PackedScene = preload("res://art/creatures/lockjaw/lockjaw.glb")
## Do chão ao fundo da caixa, em pé.
const STAND: float = 0.5
const TOP: float = 1.25
const RISE_SECONDS: float = 0.28
const RIM: Vector3 = Vector3(0.0, 0.5, 0.0)
## A gengiva de cima, no espaço da tampa (a dobradiça é a origem).
const PALATE: Vector3 = Vector3(0.0, -0.01, 0.36)
const LEGS: int = 6
const HIP: Vector3 = Vector3(0.42, 0.04, 0.24)
const SPREAD: Array[float] = [-40.0, 0.0, 40.0]
const KNEE: Vector3 = Vector3(0.38, 0.2, 0.0)
const THIGH_VEC: Vector2 = Vector2(0.38, 0.2)
const SHIN_VEC: Vector2 = Vector2(0.17, -0.77)
const FOOT_REACH: float = 0.56
const FOOT_CLEAR: float = 0.02
const STEP_CFG: Vector4 = Vector4(0.28, 0.44, 0.12, 0.15)
const RESET_STEP_GAP: float = 0.8
## Quanto a boca abre (graus): em guarda, no auge do golpe, e a fresta da respiração.
const AJAR: float = 24.0
const GAPE: float = 82.0
const BREATH: float = 7.0
const BREATH_EVERY: float = 6.5
const BREATH_SECONDS: float = 1.9
const LINKS: int = 8
const LINK_LONG: float = 0.2
const TONGUE_OUT: float = 0.12
const TONGUE_BACK: float = 0.3
const TONGUE_COIL: float = 0.32
const TONGUE_CLEAR: float = 0.24
const TONGUE_TRAIL: Color = Color(0.95, 0.32, 0.46, 0.52)
const FLOOR_MARGIN: float = 0.012
const SHIN_TIP: Vector3 = Vector3(0.17, -0.77, 0.0)
const CHEST_CORNERS: Array[Vector3] = [
	Vector3(-0.56, 0.0, -0.4),
	Vector3(0.56, 0.0, -0.4),
	Vector3(-0.56, 0.0, 0.4),
	Vector3(0.56, 0.0, 0.4),
]

static var _meshes: Dictionary[StringName, Mesh] = {}

var _tactics: LockjawTactics
var _body: Node3D = Node3D.new()
## O baú achatável fica num filho separado para as seis pernas nunca deformarem com a escala.
var _torso: Node3D = Node3D.new()
var _lid: Node3D = Node3D.new()
var _gum_low: MeshInstance3D
var _gum_high: MeshInstance3D
var _belly: MeshInstance3D
var _eyes: Array[Node3D] = []
var _links: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _tongue_base: Node3D = Node3D.new()
var _tongue_tip: Node3D = Node3D.new()
var _seconds: float = 0.0
var _last_spot: Vector3
var _risen: float = 0.0
var _jaw: float = 0.0
var _dead: float = 0.0


func _init() -> void:
	var kit: DungeonKit = DungeonKit.of(LockjawTactics.KIT)
	var homes: PackedVector3Array = PackedVector3Array()

	add_child(_body)
	_torso.position = Vector3.UP * STAND
	_body.add_child(_torso)
	_put(kit.mesh_of("chest"), _torso, Vector3.ZERO)
	_lid.position = DungeonChest.LID_SPOT
	_torso.add_child(_lid)
	_put(kit.mesh_of("chest_lid"), _lid, Vector3.ZERO)
	_gum_low = _put(_piece(&"gum_low"), _torso, RIM)
	_gum_high = _put(_piece(&"gum_high"), _lid, PALATE)
	_belly = _put(_piece(&"belly"), _torso, Vector3.ZERO)

	for side in [-1.0, 1.0]:
		_eyes.append(_put(_piece(&"eye"), _torso, Vector3(0.3 * side, 0.5, 0.1)))
	for index in LINKS:
		_links.append(_put(_piece(&"tip" if index == LINKS - 1 else &"link"), _torso, Vector3.ZERO))
	_links[LINKS - 2].add_child(_tongue_base)
	_tongue_tip.position = Vector3(0.0, 0.04, 0.28)
	_links[LINKS - 1].add_child(_tongue_tip)
	homes.resize(LEGS)
	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var angle: float = deg_to_rad(SPREAD[index % 3]) * side
		var joint: Node3D = Node3D.new()
		var knee: Node3D = Node3D.new()

		joint.position = Vector3(HIP.x * side, STAND + HIP.y, HIP.z * (1.0 - index % 3))
		knee.position = KNEE
		_body.add_child(joint)
		_put(_piece(&"thigh"), joint, Vector3.ZERO)
		joint.add_child(knee)
		_put(_piece(&"shin"), knee, Vector3.ZERO)
		_thighs.append(joint)
		_shins.append(knee)
		var fx: float = joint.position.x + cos(angle) * FOOT_REACH * side
		var fz: float = joint.position.z - sin(angle) * FOOT_REACH * side

		homes[index] = Vector3(fx, FOOT_CLEAR, fz)

	_planted = PlantedLegs.new(homes, 3, FOOT_CLEAR, STEP_CFG)
	_planted.set_bones(THIGH_VEC, SHIN_VEC, SHIN_TIP)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_tactics = _creature.tactics as LockjawTactics if _creature != null else null
	_seconds = randf() * BREATH_EVERY
	_last_spot = global_position
	_planted.reset(_creature_transform())
	pose(0.0)


func top() -> float:
	return TOP


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var moved: Vector3 = global_position - _last_spot
	var is_asleep: bool = _tactics != null and _tactics.is_asleep
	var is_shut: bool = _tactics != null and _tactics.is_shut()

	_last_spot = global_position
	_seconds += delta
	_update_vel(moved, delta, RESET_STEP_GAP)

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 3.0)

	_track_move(delta)
	_risen = move_toward(_risen, 0.0 if is_asleep or is_shut else 1.0, delta / RISE_SECONDS)
	_pose_torso(is_asleep, is_shut, delta)
	_open(is_asleep, is_shut, delta)
	_pose_parts()
	_reach()
	_pose_legs(is_asleep, is_shut, delta)


func _pose_torso(is_asleep: bool, is_shut: bool, delta: float) -> void:
	var up: float = smoothstep(0.0, 1.0, _risen)
	var move: StringName = _move_name()

	_pose_pos = Vector3(0.0, -STAND * (1.0 - up), 0.0)
	_pose_rot = Vector3.ZERO
	_pose_scl = Vector3.ONE

	if _dead > 0.0:
		_pose_pos.y = lerpf(_pose_pos.y, -STAND, _dead)
		_pose_rot.z = 0.14 * _dead
	elif _creature != null and _creature._stun > 0.0:
		_pose_pos.y += -0.06 * up
		_pose_rot = Vector3(-0.18, sin(_seconds * 14.0) * 0.18, sin(_seconds * 19.0) * 0.22) * up
	elif is_asleep:
		_pose_pos.y = -STAND
	elif move != &"":
		_fill_move_torso(move, up, is_shut)
	else:
		_pose_pos.y += sin(_seconds * 3.2) * 0.018 * up
		_pose_rot.z = sin(_seconds * 1.9) * 0.025 * up

	if _hold > 0.0 and _dead <= 0.0:
		var shake: float = CADENCE.hold_tremble * _hold

		_pose_pos.x += sin(_seconds * 58.0) * shake
		_pose_rot.z += cos(_seconds * 64.0) * shake * 1.6

	var s_rate: float = 1.0 - exp(-22.0 * delta) if delta > 0.0 else 1.0

	_apply_body(_body, _pose_pos, Basis.from_euler(_pose_rot), delta, Vector3.ONE)
	_torso.scale = _torso.scale.lerp(_pose_scl, s_rate)
	_guard_floor(up, is_asleep or is_shut or _dead > 0.5)


func _fill_move_torso(move: StringName, up: float, is_shut: bool) -> void:
	var clock: float = _artist()._clock
	var h: float = _hit_height * CADENCE.height_shift
	var c: float = _coil
	var s: float = _strike
	var th: float = _through
	var swg: float = _swing
	var a: float = _arc

	match move:
		&"gulp":
			_pose_pos += Vector3(0.0, 0.12 * c - 0.14 * s + 0.04 * th, -0.18 * c + 0.24 * swg)
			_pose_rot = Vector3(-0.14 * c + 0.22 * s - 0.08 * th, 0.28 * a, -0.16 * a)
			_pose_scl = _squash_vec(1.0 + 0.12 * c - 0.16 * s + 0.06 * th)
		&"chomp":
			var cx: float = -0.1 * _hit_side * c + 0.08 * a
			var cy: float = (-0.12 + 0.08 * h) * c - 0.06 * s

			_pose_pos += Vector3(cx, cy, -0.22 * c + 0.28 * swg)
			_pose_rot = Vector3((-0.16 - 0.14 * h) * c + 0.24 * s, 0.36 * a, -0.22 * a)
			_pose_scl = _squash_vec(1.0 - 0.12 * c + 0.1 * s - 0.14 * th)
		&"triple_snap":
			var k: float = 1.35 if _hit_index == 2 else 1.0
			var yc: float = (0.14 if _hit_index == 2 else -0.06) * c + 0.06 * h - 0.1 * s * k
			var yaw_k: float = 0.45 if _hit_index == 2 else 1.0

			var rx: float = (-0.14 * k - 0.1 * h) * c + 0.24 * s * k

			_pose_pos += Vector3(0.12 * a, yc, (-0.16 * c + 0.24 * swg) * k)
			_pose_rot = Vector3(rx, 0.38 * a * yaw_k, -0.24 * a)
			_pose_scl = _squash_vec(1.0 - 0.1 * c + 0.12 * s - 0.15 * th * k)
		&"tongue_lash":
			var ly: float = (-0.15 + 0.08 * h) * c + 0.08 * s - 0.06 * th
			var lx: float = (-0.28 - 0.15 * h) * c + 0.16 * s - 0.12 * th

			_pose_pos += Vector3(0.0, ly, -0.24 * c + 0.22 * swg - 0.1 * th)
			_pose_rot = Vector3(lx, 0.22 * a, -0.14 * _hit_side * c + 0.1 * a)
			_pose_scl = _squash_vec(1.0 - 0.14 * c + 0.14 * s)
		&"tongue_twice":
			_pose_pos += Vector3(0.14 * a, (-0.1 + 0.1 * h) * c + 0.05 * s, -0.14 * c + 0.2 * swg)
			_pose_rot = Vector3((-0.18 - 0.16 * h) * c + 0.14 * s, 0.56 * a, -0.28 * a)
			_pose_scl = _squash_vec(1.0 - 0.1 * c + 0.1 * s)
		&"tongue_round":
			var sw: float = smoothstep(0.18, 0.3, clock) * (1.0 - smoothstep(0.72, 0.9, clock))

			_pose_pos += Vector3(0.0, -0.12 * c + 0.06 * sw, -0.12 * c + 0.12 * sw)
			_pose_rot = Vector3(0.22 * sw - 0.18 * c, -0.58 * c + 0.18 * th, -0.26 * sw + 0.16 * c)
			_pose_scl = _squash_vec(1.0 - 0.12 * c + 0.08 * sw)
		&"scuttle":
			var r: float = smoothstep(0.08, 0.2, clock) * (1.0 - smoothstep(0.55, 0.65, clock))
			var wag: float = sin(clock * 22.0) * r

			_pose_pos += Vector3(0.09 * wag + 0.1 * a, -0.14 * r - 0.08 * c - 0.06 * s, 0.22 * swg)
			_pose_rot = Vector3(
				0.14 * r + 0.22 * s - 0.12 * c,
				0.44 * _hit_side * r + 0.36 * a,
				0.14 * wag - 0.22 * a
			)
			_pose_scl = _squash_vec(1.0 - 0.1 * r - 0.12 * th)
		&"box_drop":
			var pre: float = smoothstep(0.05, 0.4, clock) * (1.0 - smoothstep(0.42, 0.5, clock))
			var air: float = smoothstep(0.44, 0.56, clock) * (1.0 - smoothstep(0.92, 0.99, clock))
			var slam := JawArts.rebound(_since())
			var dive: float = smoothstep(0.68, 0.96, clock) * air
			var roll: float = 0.18 * _hit_side * air + 0.09 * _hit_side * slam
			_pose_pos.y = lerpf(_pose_pos.y, -STAND, 1.0 - up)
			_pose_rot = Vector3(-0.32 * air * (1.0 - dive) + 0.42 * dive, 0.0, roll)
			_pose_scl = _squash_vec(1.0 - 0.2 * pre + 0.16 * air - 0.26 * slam)
		&"clam":
			var sh: float = smoothstep(0.65, 1.08, clock) * (1.0 if is_shut else 0.0)
			var sw: float = smoothstep(1.08, 1.2, clock) * (1.0 - smoothstep(1.56, 1.72, clock))
			_pose_pos += Vector3(sin(clock * 68.0) * 0.025 * sh, 0.1 * sw, 0.0)
			_pose_rot = Vector3(0.22 * sw, 0.0, cos(clock * 74.0) * 0.04 * sh - 0.26 * sw)
			_pose_scl = _squash_vec(1.0 - 0.12 * sh + 0.14 * sw)
		&"hop_back":
			var air: float = sin(clampf(inverse_lerp(0.05, 0.42, clock), 0.0, 1.0) * PI)
			var pitch: float = -0.36 * air + 0.18 * _recover

			_pose_pos.y += -0.14 * c - 0.1 * _recover
			_pose_rot = Vector3(pitch, 0.18 * _hit_side * air, -0.14 * _hit_side * air)
			_pose_scl = _squash_vec(1.0 - 0.16 * c + 0.14 * air - 0.12 * _recover)


## Garante que nenhum canto do baú ou a barriga passe abaixo do chão (y = 0).
func _guard_floor(up: float, grounded_box: bool) -> void:
	var curr_lift: Transform3D = _lift_transform()
	var xform: Transform3D = _body_in_creature * _torso.transform
	var min_y: float = INF
	var floor_y: float = 0.0 if grounded_box else FLOOR_MARGIN

	for corner: Vector3 in CHEST_CORNERS:
		min_y = minf(min_y, (xform * corner).y)

	if up > 0.05:
		min_y = minf(min_y, (xform * Vector3(0.0, -0.21 * up, 0.0)).y)

	if min_y < floor_y:
		_body.position += curr_lift.basis.inverse() * Vector3(0.0, floor_y - min_y, 0.0)
		_prev_body = _body.transform
		_body_in_creature = curr_lift * _body.transform


func _open(is_asleep: bool, is_shut: bool, delta: float) -> void:
	var wanted: float = AJAR + sin(_seconds * 3.1) * 5.0
	var swift: float = 14.0
	var move: StringName = _move_name()

	if is_asleep:
		wanted = BREATH * sin(clampf(fmod(_seconds, BREATH_EVERY) / BREATH_SECONDS, 0.0, 1.0) * PI)
		swift = 8.0
	elif is_shut:
		wanted = 0.0
		swift = 34.0
	elif _dead > 0.0 or (_creature != null and _creature._stun > 0.0):
		wanted = GAPE * 0.78 + sin(_seconds * 17.0) * 6.0 * (1.0 - _dead)
	elif move != &"":
		var info: Dictionary = _artist()._move
		swift = 52.0
		if info.has("tongue"):
			wanted = lerpf(AJAR, GAPE * 0.88, maxf(_coil, _tongue_share(info, _artist()._clock)))
		elif move == &"hop_back":
			wanted = lerpf(AJAR, GAPE * 0.55, sin(_move_progress * PI))
		elif move in [&"gulp", &"chomp", &"triple_snap"]:
			swift = 65.0
			wanted = JawArts.bite(_artist(), _coil, _since(), _hit_index, AJAR, GAPE)
		elif _strike > 0.65 or _through > 0.2:
			wanted = 2.0 * (1.0 - _strike)
		else:
			wanted = lerpf(AJAR, GAPE, _coil)
	_jaw = lerpf(_jaw, wanted, minf(delta * swift, 1.0)) if delta > 0.0 else wanted
	_lid.rotation_degrees.x = -_jaw


func _pose_parts() -> void:
	var up: float = smoothstep(0.0, 1.0, _risen)
	var peek: float = maxf(up, clampf(_jaw / BREATH, 0.0, 1.0) * 0.55)
	var jaw_open: float = clampf(_jaw / GAPE, 0.0, 1.0)
	var flare: float = clampf(_coil + _strike * 0.5, 0.0, 1.0)

	var gum_s: Vector3 = Vector3(1.0, maxf(up, 0.05), 1.0)

	_gum_low.scale = gum_s
	_gum_high.scale = gum_s
	_belly.visible = up > 0.05
	_belly.scale = Vector3(1.0, gum_s.y * (1.0 + 0.08 * sin(_seconds * 4.0)), 1.0)
	for index in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var ey: Node3D = _eyes[index]
		var ex: float = lerpf(0.32, 0.46 + 0.08 * flare * jaw_open, up) * side
		var ey_y: float = lerpf(0.45, 0.51 + 0.04 * jaw_open, up)
		var ez: float = lerpf(0.28, 0.32 + 0.04 * flare * jaw_open, up)
		var rz: float = -side * lerpf(0.55, 0.78, flare) * up

		var ry: float = sin(_seconds * 1.7 + index) * 0.25 + 0.2 * _arc

		ey.visible = peek > 0.05
		ey.scale = Vector3.ONE * lerpf(0.55, 1.0 + 0.12 * flare, up)
		ey.position = Vector3(ex, ey_y, ez)
		ey.rotation = Vector3((0.1 + 0.25 * flare) * up, ry, rz)


func _reach() -> void:
	var out: float = 0.0
	var is_seen: bool = _jaw > AJAR * 0.55 and _risen > 0.45
	var move: StringName = _move_name()
	var has_tongue: bool = move != &"" and _artist()._move.has("tongue")
	var long: float = TONGUE_COIL
	var sweep: float = 0.0
	var spiral: float = 0.0
	var high_shift: float = 0.0

	if has_tongue:
		var info: Dictionary = _artist()._move

		out = _tongue_share(info, _artist()._clock)
		long = lerpf(TONGUE_COIL, info["tongue"], out)
		high_shift = _hit_height * 0.16 * out
		if move == &"tongue_twice":
			sweep = _arc * 1.25 * out
		elif move == &"tongue_round" or move == &"clam":
			spiral = -0.65 * out

	var torso_in_c: Transform3D = _body_in_creature * _torso.transform
	var z_scale: float = maxf(long / (LINKS - 1) / LINK_LONG * 1.25, 0.6)
	var cos_sw: float = cos(clampf(absf(sweep) * 0.45, 0.0, 0.7))
	var curve_k: float = (sweep * 0.32 + spiral * 0.45) * long
	var dy_k: float = high_shift - lerpf(0.06, 0.02, out)

	for index in LINKS:
		var share: float = float(index) / (LINKS - 1)
		var wave: float = sin(_seconds * 11.0 - share * 5.5)
		var link: Node3D = _links[index]
		var bx: float = wave * lerpf(0.04, 0.08, out) * share + curve_k * share * share
		var ly: float = 0.56 + sin(share * PI) * lerpf(0.04, 0.22, out) + dy_k * share
		var spot: Vector3 = Vector3(bx, ly, 0.05 + share * long * cos_sw)
		var world_spot: Vector3 = torso_in_c * spot

		if world_spot.y < TONGUE_CLEAR:
			world_spot.y = TONGUE_CLEAR
			spot = torso_in_c.affine_inverse() * world_spot
		link.visible = is_seen
		link.position = spot
		link.scale = Vector3(lerpf(1.0, 0.55, share), 1.0, z_scale)

	# Cada elo se deita na curva: retos, viravam uma escada.
	for index in LINKS:
		var from: Vector3 = _links[maxi(index - 1, 0)].position
		var way: Vector3 = (_links[mini(index + 1, LINKS - 1)].position - from).normalized()
		var end: Vector3 = torso_in_c * (_links[index].position + way * 0.34 * z_scale)

		if end.y < TONGUE_CLEAR:
			end = torso_in_c.affine_inverse() * Vector3(end.x, TONGUE_CLEAR, end.z)
			way = (end - _links[index].position).normalized()

		_links[index].rotation = Vector3(-asin(way.y), atan2(way.x, way.z), 0.0)

	var is_cutting: bool = _move_cutting or move == &"tongue_round" or move == &"clam"

	is_cutting = is_cutting and is_seen and out > 0.22 and _creature._stun <= 0.0
	_drive_ribbon(0, is_cutting, _tongue_base, _tongue_tip, TONGUE_TRAIL, true)


func _tongue_share(move: Dictionary, clock: float) -> float:
	var out: float = 0.0
	var spin: Vector3 = move.get("spin", Vector3.ZERO)

	for strike: Vector4 in move["strikes"]:
		var reach: float = smoothstep(strike.x - TONGUE_OUT, strike.x, clock)

		if clock > strike.x:
			reach = 1.0 - smoothstep(strike.x + 0.05, strike.x + TONGUE_BACK, clock)
		out = maxf(out, reach)
	if spin.y > 0.0:
		var s_in: float = smoothstep(spin.x, spin.x + 0.12, clock)

		out = maxf(out, s_in * (1.0 - smoothstep(spin.y, spin.y + 0.2, clock)))
	return out


func _pose_legs(is_asleep: bool, is_shut: bool, delta: float) -> void:
	var up: float = smoothstep(0.0, 1.0, _risen)
	var lift_y: float = _lift_transform().origin.y
	var airborne: bool = lift_y > 0.16 or is_shut or is_asleep
	var move: StringName = _move_name()
	var is_spin: bool = (move == &"tongue_round" or move == &"clam") and not is_shut
	var spinning: bool = is_spin and _artist()._clock > 0.2
	var rearing: bool = (
		(move == &"gulp" or move == &"chomp" or move == &"triple_snap") and _coil > 0.25
	)
	var xform: Transform3D = _creature_transform()
	var inv: Transform3D = xform.affine_inverse()
	var leg_scale: float = maxf(up, 0.05)

	if not _planted.is_ready():
		_planted.reset(xform)
	_planted.begin_pose(_body_in_creature)
	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var home: Vector3 = _planted.homes[index]
		var is_ground: bool = false
		var wanted: Vector3

		_thighs[index].visible = up > 0.05
		if up <= 0.05:
			continue
		if _dead > 0.05:
			wanted = Vector3(home.x * 1.15, FOOT_CLEAR + 0.03, home.z)
			_planted.mark_free(index)
		elif spinning:
			var sy: float = FOOT_CLEAR + 0.08 + 0.08 * maxf(sin(_seconds * 18.0 + index), 0.0)

			wanted = Vector3(home.x * 1.06, sy, home.z)
			_planted.sync(index, xform)
		elif airborne:
			wanted = Vector3(side * 0.72, maxf(lift_y + 0.22, FOOT_CLEAR + 0.08), home.z * 0.8)
			_planted.sync(index, xform)
		elif rearing and index % 3 == 0:
			var fy: float = FOOT_CLEAR + (0.34 + 0.1 * _hit_height) * _coil

			wanted = Vector3(home.x * 1.12, fy, home.z + 0.22 * _coil)
			_planted.sync(index, xform)
		else:
			wanted = _planted.step(index, xform, inv, _vel, delta)
			is_ground = true
		if up < 0.85:
			var hip_y: float = (_body_in_creature * _thighs[index].position).y

			wanted.y = lerpf(maxf(hip_y, FOOT_CLEAR + 0.04), wanted.y, smoothstep(0.1, 0.85, up))
			is_ground = false
		var foot_c: Vector3 = _planted.blend(index, wanted, is_ground, delta)

		_planted.apply(_thighs[index], _shins[index], foot_c, leg_scale)


static func _piece(piece: StringName) -> Mesh:
	if _meshes.is_empty():
		var source: Node = MODEL.instantiate()

		TowerRoc.paint(source)
		for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(mesh.name)] = mesh.mesh
		source.free()

	return _meshes[piece]


static func _put(mesh: Mesh, parent: Node3D, spot: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = mesh
	shown.position = spot
	parent.add_child(shown)
	return shown
