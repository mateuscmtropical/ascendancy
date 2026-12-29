class_name HoarskullModel
extends ArtModel
## O corpo da Hoarskull (tools_src/build_hoarskull.py): a caveira de um lobo e vinte e dois cacos de
## gelo soltos no ar. Mantém missile(), muzzle(), is_bare() e a saraivada (volley) intactos, e
## encena os golpes corpo a corpo (cleave, halo, lance, thorns, shatter, drift) com corpo inteiro,
## espada/lança/anel sincronizados ao segundo exato do acerto, alternância e rastro de gelo.

const MODEL: PackedScene = preload("res://art/creatures/hoarskull/hoarskull.glb")
const GLOW: String = "M_HoarGlow"
const ICE: String = "M_HoarIce"
const HOVER: float = 1.35
const FALLEN: float = 0.24
const TOP: float = 2.1
const LONGS: int = 6
const MIDS: int = 8
const CHIPS: int = 8
const SKULL_SPOT: Vector3 = Vector3(0.0, 0.12, 0.12)
const SKULL_SIZE: Vector3 = Vector3(1.5, 1.45, 1.12)
const JAW_SPOT: Vector3 = Vector3(0.0, 0.05, -0.08)
const SWIFT: Vector3 = Vector3(8.0, 28.0, 36.0)
const SHINE: Vector2 = Vector2(1.6, 8.0)
const ICE_SHINE: Vector2 = Vector2(0.35, 1.7)
const SHINES_BEFORE: float = 0.5
const LIGHT_COLOR: Color = Color(0.45, 0.8, 1.0)
const LIGHT_RANGE: float = 5.0
const BARE_SECONDS: float = 1.0
const SHATTER_REACH: float = 2.8
const HAND: Vector3 = Vector3(0.24, -0.08, 0.28)
## Na saraivada (volley): preservado do commit bd554e6c.
const SHOT_SECONDS: float = 0.1
const KICK: float = 0.34
const LOADED: Vector3 = Vector3(0.0, 0.55, -0.35)
const AIMED: Vector3 = Vector3(0.0, 0.3, 0.55)
const RING_COUNTS: Array[int] = [LONGS, MIDS, CHIPS]
const RING_RADII: Array[float] = [1.75, 1.25, 0.8]
const SHARD_HALF: Array[float] = [0.48, 0.27, 0.13]
const FLOOR_MARGIN: float = 0.04
const BLADE_TRAIL: Color = Color(0.58, 0.9, 1.0, 0.6)
const HALO_TRAIL: Color = Color(0.45, 0.84, 1.0, 0.48)

static var _meshes: Dictionary[StringName, Mesh] = {}

var _body: Node3D = Node3D.new()
var _skull: MeshInstance3D
var _jaw: MeshInstance3D
var _shards: Array[MeshInstance3D] = []
var _sword_base: Node3D = Node3D.new()
var _sword_tip: Node3D = Node3D.new()
var _halo_bases: Array[Node3D] = []
var _halo_tips: Array[Node3D] = []
var _cold: StandardMaterial3D
var _seconds: float = 0.0
var _turn: float = 0.0
var _kick: float = 0.0
var _skull_q: Quaternion = Quaternion.IDENTITY
var _last_spot: Vector3
var _last_move: StringName = &""
var _dead: float = 0.0


func _init() -> void:
	add_child(_body)
	_body.position.y = HOVER
	_skull = _put(&"skull", _body, SKULL_SPOT)
	_skull.scale = SKULL_SIZE
	_jaw = _put(&"jaw", _skull, JAW_SPOT)

	for index in LONGS + MIDS + CHIPS:
		var kind: StringName = &"shard_long"

		if index >= LONGS:
			kind = &"shard_mid" if index < LONGS + MIDS else &"shard_chip"
		_shards.append(_put(kind, _body, Vector3.ZERO))
	_sword_base.position = Vector3(0.0, -0.35, 0.0)
	_sword_tip.position = Vector3(0.0, 0.47, 0.0)
	_shards[0].add_child(_sword_base)
	_shards[LONGS - 1].add_child(_sword_tip)
	for idx in [0, 3]:
		var b: Node3D = Node3D.new()
		var t: Node3D = Node3D.new()

		b.position = Vector3(0.0, -0.35, 0.0)
		t.position = Vector3(0.0, 0.47, 0.0)
		_shards[idx].add_child(b)
		_shards[idx].add_child(t)
		_halo_bases.append(b)
		_halo_tips.append(t)
	_carry_light(_body, Vector3(0.0, 0.2, 0.6), LIGHT_COLOR, LIGHT_RANGE)
	_shine = _own_look(GLOW)
	_cold = _own_look(ICE)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_last_spot = global_position
	for index in _shards.size():
		_shards[index].transform = _place(index)
	pose(0.0)


func missile() -> Mesh:
	return _meshes[&"shard_long"]


func muzzle() -> Vector3:
	return _shards[clampi(_artist()._done - 1, 0, LONGS - 1)].global_position


func is_bare() -> bool:
	return _move_name() == &"shatter" and _since() < BARE_SECONDS


func top() -> float:
	return TOP


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var moved: float = global_position.distance_to(_last_spot)
	var speed: float = moved / maxf(delta, 0.001) if delta > 0.0 else 0.0
	var alarm: float = _alarm(SHINES_BEFORE)

	_last_spot = global_position
	_seconds += delta

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.4)
	_track_move(delta)
	_turn += delta * (15.0 + 5.0 * _strike if _move_name() == &"halo" else 0.9) * _base_side
	_warn_of_the_burst()
	_pose_torso(delta, speed, alarm)
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - _dead)
	_cold.emission_energy_multiplier = lerpf(ICE_SHINE.x, ICE_SHINE.y, alarm) * (1.0 - _dead)
	_light.light_energy = lerpf(0.7, 2.8, alarm) * (1.0 - _dead)
	if _is_near():
		_fly(delta)
	_update_ribbons()


func _left() -> float:
	return _artist().seconds_to_strike()


func _warn_of_the_burst() -> void:
	var move: StringName = _move_name()

	if move == &"shatter" and _last_move != move and is_inside_tree():
		var reach: float = SHATTER_REACH * _creature.size

		WarnRing.lay(_creature.get_parent(), _creature.global_position, reach, _left())
	_last_move = move


func _pose_torso(delta: float, speed: float, alarm: float) -> void:
	var move: StringName = _move_name()
	var is_loose: bool = _creature != null and _creature._stun > 0.0
	var shake: float = 0.0
	var hover_y: float = HOVER + 0.07 * sin(_seconds * 1.9)

	_pose_pos = Vector3(0.0, hover_y, 0.0)
	_pose_rot = Vector3(0.28 * clampf(speed / 4.0, 0.0, 1.0), 0.0, 0.08 * sin(_seconds * 1.3))
	_pose_scl = Vector3.ONE

	if _dead > 0.0:
		_pose_pos.y = lerpf(hover_y, FALLEN, _dead * _dead)
		_pose_rot = Vector3(0.2 * _dead, 0.0, 1.1 * _dead)
	elif is_loose:
		_pose_rot = Vector3(sin(_seconds * 16.0) * 0.4, 0.0, cos(_seconds * 14.0) * 0.25)
	elif move == &"volley":
		var fired: bool = _fires(SHOT_SECONDS)
		var wanted_kick: float = KICK if fired else -0.15 * alarm

		_kick = lerpf(_kick, wanted_kick, minf(delta * 22.0, 1.0)) if delta > 0.0 else wanted_kick
		_pose_pos = Vector3(0.0, HOVER + 0.2, -_kick)
		_pose_rot = Vector3(0.5 if fired else -0.45 * alarm, 0.0, 0.0)
	elif move != &"":
		_kick = lerpf(_kick, 0.0, minf(delta * 16.0, 1.0))
		shake = _fill_move_torso(move, alarm)
	else:
		_kick = lerpf(_kick, 0.0, minf(delta * 12.0, 1.0))

	if _hold > 0.0 and not is_loose and _dead <= 0.0:
		shake += CADENCE.hold_tremble * _hold
	_apply_body(_body, _pose_pos, Basis.IDENTITY, delta, Vector3.ONE)
	var want_q: Quaternion = Basis.from_euler(_pose_rot).get_rotation_quaternion()
	var s_rate: float = 1.0 - exp(-22.0 * delta) if delta > 0.0 else 1.0

	_skull_q = _skull_q.slerp(want_q, s_rate).normalized()
	_skull.position = SKULL_SPOT + Vector3(sin(_seconds * 71.0), cos(_seconds * 83.0), 0.0) * shake
	_skull.basis = Basis(_skull_q).scaled_local(SKULL_SIZE * _pose_scl)
	var jaw_want: float = 0.08 + 0.05 * sin(_seconds * 2.2)

	if _dead > 0.0:
		jaw_want = 0.48
	elif move == &"shatter" and is_bare():
		jaw_want = 0.85
	elif move != &"":
		jaw_want = lerpf(0.1, 0.78, maxf(alarm, clampf(_coil + _strike * 0.6, 0.0, 1.0)))
	_jaw.rotation.x = lerpf(_jaw.rotation.x, jaw_want, s_rate)


func _fill_move_torso(move: StringName, alarm: float) -> float:
	var h: float = _hit_height * CADENCE.height_shift
	var c: float = _coil
	var s: float = _strike
	var th: float = _through
	var swg: float = _swing
	var a: float = _arc
	var shake: float = 0.0

	match move:
		&"cleave":
			var ov: bool = _hit_index == 2
			var yaw_k: float = 0.2 if ov else 1.0
			var cy: float = HOVER + (0.32 if ov else 0.08 + 0.1 * h) * c - (0.2 if ov else 0.06) * s

			_pose_pos = Vector3(0.14 * a * yaw_k, cy, -0.2 * c + 0.24 * swg)
			_pose_rot = Vector3(
				(-0.42 if ov else -0.18) * c + (0.44 if ov else 0.24) * s,
				0.54 * a * yaw_k,
				-0.28 * a * yaw_k
			)
		&"halo":
			var ry: float = -0.45 * _hit_side * c + 0.35 * a

			_pose_pos = Vector3(0.0, HOVER - 0.14 * c + 0.12 * h * s, -0.14 * c + 0.14 * s)
			_pose_rot = Vector3(-0.24 * c + 0.2 * s, ry, -0.22 * _hit_side * s)
		&"lance":
			var ly: float = HOVER + 0.1 * h * c - 0.18 * s

			_pose_pos = Vector3(0.08 * _hit_side * c, ly, -0.28 * c + 0.3 * swg)
			_pose_rot = Vector3(-0.38 * c + 0.44 * s - 0.16 * th, 0.18 * a, -0.2 * _hit_side * c)
		&"thorns":
			var sl: bool = _since() < 0.6
			var ty: float = HOVER - 0.34 if sl else HOVER + 0.36 * c - 0.28 * s
			var tz: float = 0.22 if sl else -0.2 * c + 0.22 * s

			_pose_pos = Vector3(0.0, ty, tz)
			_pose_rot = Vector3(0.55 if sl else -0.54 * c + 0.56 * s, 0.14 * _hit_side * c, 0.0)
		&"shatter":
			var bare: bool = is_bare()
			var rz: float = 0.14 * sin(_seconds * 12.0) if bare else 0.0

			shake = 0.03 * maxf(alarm, c) if not bare else 0.0
			_pose_pos = Vector3(0.0, HOVER + (0.22 if bare else -0.18 * c), -0.2 * _through)
			_pose_rot = Vector3(-0.62 if bare else 0.28 * c, 0.0, rz)
		&"drift":
			var glide: float = sin(_move_progress * PI)

			_pose_pos = Vector3(0.1 * _hit_side * glide, HOVER + 0.14 * glide, 0.0)
			_pose_rot = Vector3(-0.46 * glide, 0.22 * _hit_side * glide, -0.24 * _hit_side * glide)

	return shake


func _fly(delta: float) -> void:
	var move: StringName = _move_name()
	var swift: float = SWIFT.x

	if move != &"":
		swift = SWIFT.z if (is_bare() and _since() < 0.2) or _strike > 0.2 else SWIFT.y
	var body_y: float = _body_in_creature.origin.y

	for index in _shards.size():
		var shard: MeshInstance3D = _shards[index]
		var place: Transform3D = _place(index)
		var pull: float = 1.0 - exp(-delta * swift * (1.0 - 0.02 * index)) if delta > 0.0 else 1.0
		var pos: Vector3 = shard.position.lerp(place.origin, pull)
		var rot: Quaternion = (
			shard.quaternion.slerp(place.basis.get_rotation_quaternion(), pull).normalized()
		)
		var scl: Vector3 = shard.scale.lerp(Vector3.ONE * _size_of(index), pull)
		var ring_i: int = 0 if index < LONGS else (1 if index < LONGS + MIDS else 2)
		var pad: float = FLOOR_MARGIN + SHARD_HALF[ring_i] * absf((Basis(rot) * Vector3.UP).y)

		pos.y = maxf(pos.y, pad - body_y)
		shard.position = pos
		shard.quaternion = rot
		shard.scale = scl


func _size_of(index: int) -> float:
	return 0.02 if _move_name() == &"volley" and index < _artist()._done else 1.0


func _place(index: int) -> Transform3D:
	var place: Transform3D = _in_guard(index)

	if _dead > 0.0:
		place = _strewn(index, 0.5 + 0.09 * index, -_body_in_creature.origin.y + 0.22)
	else:
		match _move_name():
			&"cleave":
				place = _in_blade(index)
			&"halo":
				place = _in_halo(index)
			&"lance":
				place = _in_lance(index)
			&"volley" when index < LONGS:
				place = _in_fan(index)
			&"volley" when index < LONGS + MIDS:
				place = _in_wing(index)
			&"thorns" when index < LONGS + MIDS and _since() < 0.7:
				place = _in_ground(index)
			&"thorns" when index < LONGS + MIDS and _left() < INF:
				place = _in_claw(index)
			&"shatter":
				var r: float = SHATTER_REACH * (0.6 + 0.4 * fmod(index * 0.37, 1.0))

				place = _strewn(index, r, -0.62) if is_bare() else _clenched(index)

	return place


func _in_guard(index: int) -> Transform3D:
	var loose: float = 1.45 if _creature != null and _creature._stun > 0.0 else 1.0
	var bob: float = 0.03 * sin(_seconds * 2.3 + index * 1.7)
	var trail_z: float = 0.28 * sin(_move_progress * PI) if _move_name() == &"drift" else 0.0

	if index < LONGS:
		var angle: float = lerpf(-1.35, 1.35, index / (LONGS - 1.0))
		var way: Vector3 = Vector3(sin(angle), cos(angle) * 0.9, -0.35 + trail_z)

		return _at(way * (0.52 + bob) * loose + Vector3(0.0, 0.05, -0.12), way)

	if index < LONGS + MIDS:
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var down: float = floorf((index - LONGS) * 0.5) / 3.0
		var sx: float = side * (0.46 + 0.14 * sin(down * PI))
		var spot: Vector3 = Vector3(sx, 0.02 - down * 0.72 + bob, 0.02 + down * 0.38 + trail_z)

		return _at(spot * Vector3(loose, 1.0, loose), Vector3(side * 0.12, -1.0, 0.45 + trail_z))

	var share: float = (index - LONGS - MIDS) / (CHIPS - 1.0)
	var around: float = _turn * 2.0 + share * 5.0
	var wide: float = lerpf(0.26, 0.07, share) * loose
	var cz: float = cos(around) * wide - 0.05 + trail_z

	return _at(
		Vector3(sin(around) * wide, -0.28 - share * 0.72 + bob, cz),
		Vector3(cos(around) * 0.5, -1.0, -sin(around) * 0.5)
	)


## Todos em linha: a espada de gelo sincronizada por CADENCE (cruzado 1, reverso 2, vertical 3).
func _in_blade(index: int) -> Transform3D:
	var way: Vector3 = _blade_way()
	var flat: Vector3 = way.cross(Vector3.UP)

	flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.RIGHT

	var along: float = 0.7 + index * 0.28 if index < LONGS else 0.28 + index * 0.1
	var off: float = (0.06 if index % 2 == 0 else -0.06) * (1.0 - index / 26.0)
	var grip: Vector3 = Vector3(HAND.x * _hit_side, HAND.y, HAND.z)

	if index < LONGS:
		off *= 0.5

	return _at(grip + way * along + flat * off, way)


func _blade_way() -> Vector3:
	if _hit_index == 2:
		var t: float = clampf(_strike + _through * 0.25, 0.0, 1.0)
		var top_v: Vector3 = Vector3(0.06 * _hit_side, 1.0, -0.52).normalized()
		var low_v: Vector3 = Vector3(0.0, -0.28, 1.0).normalized()

		return top_v.slerp(low_v, t)

	var sweep: float = clampf(_arc, -1.15, 1.15)
	var elev: float = 0.32 * _hit_height * (1.0 - absf(sweep) * 0.5)
	var fwd: float = 1.45 - 1.75 * absf(sweep) * 0.65

	return Vector3(-sweep * 1.15, elev, fwd).normalized()


func _in_halo(index: int) -> Transform3D:
	var ring: int = 0 if index < LONGS else (1 if index < LONGS + MIDS else 2)
	var angle: float = _turn + TAU * index / RING_COUNTS[ring]
	var expand: float = lerpf(0.42, 1.08, clampf(_strike + _through * 0.6, 0.0, 1.0))
	var wide: float = RING_RADII[ring] * (expand if _coil < 0.7 else 0.42)
	var out: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
	var tilt: float = 0.28 * _hit_height * sin(angle)

	return _at(
		out * wide + Vector3.UP * (-0.25 - 0.08 * ring + tilt),
		Vector3(out.z, 0.16 * sin(angle * 2.0), -out.x) + out * 0.35
	)


func _in_lance(index: int) -> Transform3D:
	var angle: float = _seconds * 13.0 + index * 2.4
	var back: float = 0.0 if index < LONGS else (index - LONGS) * 0.11
	var wide: float = 0.09 if index < LONGS else 0.16 + back * 0.12
	var thrust: float = -0.55 * _coil + 0.62 * _strike + 0.18 * _through
	var ahead: float = (0.95 - 0.11 * index if index < LONGS else 0.22 - back) + thrust

	return _at(Vector3(sin(angle) * wide, cos(angle) * wide - 0.1, ahead + 0.15), Vector3.BACK)


## O leque da saraivada (volley): preservado intacto do commit bd554e6c.
func _in_fan(index: int) -> Transform3D:
	var angle: float = lerpf(-1.25, 1.25, index / (LONGS - 1.0))
	var out: Vector3 = Vector3(sin(angle), cos(angle) * 0.85 + 0.15, 0.0)
	var loaded: float = _alarm(0.2) if _since() < INF else _alarm(0.45)

	if index == _artist()._done and _left() < INF:
		return _at(
			LOADED.lerp(AIMED, smoothstep(0.75, 1.0, loaded)),
			out.slerp(Vector3(0.0, -0.1, 1.0).normalized(), minf(loaded * 2.0, 1.0))
		)

	return _at(out * 0.95 + Vector3(0.0, 0.1, -0.25), out * 0.6 + Vector3.BACK * 0.5)


func _in_wing(index: int) -> Transform3D:
	var side: float = 1.0 if index % 2 == 0 else -1.0
	var down: float = floorf((index - LONGS) * 0.5) / 3.0

	if _fires(SHOT_SECONDS):
		return _at(
			Vector3(side * (0.5 - 0.12 * down), -0.05 - 0.2 * down, 0.2 + 0.7 * down),
			Vector3(side * -0.15, -0.2, 1.0)
		)

	return _at(
		Vector3(side * (0.5 + 0.5 * down), 0.1 + 0.3 * sin(down * PI), -0.1 - 0.5 * down),
		Vector3(side * 0.7, 0.1 - 0.5 * down, -0.7)
	)


func _in_claw(index: int) -> Transform3D:
	var side: float = 1.0 if index % 2 == 0 else -1.0
	var along: float = floorf(index * 0.5) / ((LONGS + MIDS) * 0.5 - 1.0)
	var shake: float = 0.025 * sin(_seconds * 50.0 + index) * _coil

	return _at(
		Vector3(side * (0.45 + 0.35 * sin(along * PI)) + shake, 0.2 + along * 0.95, along * 0.48),
		Vector3(side * 0.5 * cos(along * PI), 1.0 - along * 0.7, 0.25 + along * 0.8)
	)


func _in_ground(index: int) -> Transform3D:
	var angle: float = lerpf(-0.9, 0.9, fmod(index * 0.37, 1.0))
	var far: float = 0.65 + 0.3 * fmod(index * 0.61, 1.0)
	var half: float = SHARD_HALF[0] if index < LONGS else SHARD_HALF[1]

	return _at(
		Vector3(sin(angle) * far, -_body_in_creature.origin.y + half + 0.05, cos(angle) * far),
		Vector3(-sin(angle) * 0.3, -1.0, 0.35)
	)


func _clenched(index: int) -> Transform3D:
	var angle: float = index * 2.399
	var up: float = 1.0 - 2.0 * (index + 0.5) / _shards.size()
	var rad: float = sqrt(1.0 - up * up)
	var way: Vector3 = Vector3(sin(angle) * rad, up, cos(angle) * rad)
	var tremble: float = 1.0 + 0.14 * sin(_seconds * 64.0 + index) * _coil

	return _at(way * lerpf(0.56, 0.38, _coil) * tremble, way)


func _strewn(index: int, far: float, high: float) -> Transform3D:
	var angle: float = index * 2.399
	var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))

	return _at(way * far + Vector3.UP * high, way + Vector3.UP * 0.15)


func _update_ribbons() -> void:
	var move: StringName = _move_name()
	var ok: bool = move != &"" and _dead <= 0.0 and (_creature == null or _creature._stun <= 0.0)
	var sword_on: bool = ok and _move_cutting and (move == &"cleave" or move == &"lance")
	var halo_on: bool = ok and move == &"halo" and (_move_cutting or _strike > 0.3)

	_drive_ribbon(0, sword_on, _sword_base, _sword_tip, BLADE_TRAIL, true)
	_drive_ribbon(1, halo_on, _halo_bases[0], _halo_tips[0], HALO_TRAIL, true)
	_drive_ribbon(2, halo_on, _halo_bases[1], _halo_tips[1], HALO_TRAIL, true)


static func _at(spot: Vector3, way: Vector3) -> Transform3D:
	var up: Vector3 = way.normalized()
	var q: Quaternion = (
		Quaternion(Vector3.UP, up) if up.y > -0.999 else Quaternion(Vector3.RIGHT, PI)
	)

	return Transform3D(Basis(q), spot)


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
