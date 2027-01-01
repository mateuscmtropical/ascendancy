extends RefCounted
## Poses de luta do herói. Montadas uma vez, no espaço do esqueleto, antes de tocar
## os clipes. +Z é a frente. O esqueleto de trabalho nunca move o corpo em cena.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const SIDES: Array[String] = ["_l", "_r"]
const TORSO: Array[String] = [
	"root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"
]
const LIMBS: Array[String] = ["thigh", "calf", "foot", "clavicle", "upperarm", "lowerarm", "hand"]
## Afundamento na carga e no contato (m), giro dos quadris na carga e no contato (graus).
const PUNCH: Dictionary[Move, Vector4] = {
	Move.JAB: Vector4(0.078, 0.045, 14, -13),
	Move.CROSS: Vector4(0.104, 0.053, -17, 21),
	Move.HOOK: Vector4(0.115, 0.097, 22, -14),
	Move.UPPERCUT: Vector4(0.143, 0.0, -18, 18),
}
const KickMotion = preload("res://features/player/kick_motion.gd")
const FPS := 60.0

var _bones: Dictionary[String,Transform3D] = {}
var _rest: Dictionary[String,Transform3D] = {}
var _parents: Dictionary[String,String] = {}
var _tracks: Dictionary[String,int] = {}
var _position: int


func _init(body: Skeleton3D) -> void:
	var names := TORSO.duplicate()
	for side in SIDES:
		for part in LIMBS:
			names.append(part + side)
	for bone in names:
		var original := body.find_bone(bone)
		var parent := body.get_bone_parent(original)
		_rest[bone] = body.get_bone_rest(original)
		if parent >= 0:
			_parents[bone] = body.get_bone_name(parent)


func apply(source: Animation, move: int, base: int, duration: float = 0.0) -> Animation:
	var result := source.duplicate() as Animation
	if duration > 0.0:
		# Do chute importado só usamos a duração. A mão fechada vem da guarda.
		result.loop_mode = Animation.LOOP_NONE
		result.length = duration
		for track in result.get_track_count():
			for key in range(result.track_get_key_count(track) - 1, 0, -1):
				result.track_remove_key(track, key)
	_tracks.clear()
	_bones = _rest.duplicate()
	for bone in _bones:
		var path := NodePath("Armature/Skeleton3D:" + bone)
		var track := source.find_track(path, Animation.TYPE_ROTATION_3D)
		if track >= 0:
			_tracks[bone] = track
	_position = source.find_track(^"Armature/Skeleton3D:pelvis", Animation.TYPE_POSITION_3D)
	var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE.get(move, 0.0)
	for frame in range(ceili(result.length * FPS) + 1):
		_pose(source, result, move, base, minf(frame / FPS, result.length), hit)
	if move >= 0:
		_pose(source, result, move, base, hit, hit)
	if move in [Move.FRONT_KICK, Move.ROUNDHOUSE_KICK]:
		_pose(source, result, move, base, MoveTimes.CHAIN_SECONDS_BY_MOVE[move], hit)
	return result


func _pose(
	source: Animation, result: Animation, move: int, base: int, t: float, hit: float
) -> void:
	var kick := FighterMoves.FLYING_BY_KICK.has(base)
	var sample := 0.0 if kick else t
	_bones["pelvis"].origin = source.position_track_interpolate(_position, sample)
	for bone in _tracks:
		_bones[bone].basis = Basis(source.rotation_track_interpolate(_tracks[bone], sample))
	if kick:
		_kick(KickMotion.new(move, t, hit), base)
	elif PUNCH.has(base):
		_punch(base, t, hit)
	else:
		for side in SIDES:
			_guard(side)
	for bone in _tracks:
		var turn := _bones[bone].basis.get_rotation_quaternion()
		result.rotation_track_insert_key(_tracks[bone], t, turn.normalized())
	result.position_track_insert_key(_position, t, _bones["pelvis"].origin)


func _at(bone: String) -> Transform3D:
	var pose := _bones[bone]
	while _parents.has(bone):
		bone = _parents[bone]
		pose = _bones[bone] * pose
	return pose


func _set_turn(bone: String, basis: Basis) -> void:
	_bones[bone].basis = (_at(_parents[bone]).basis.inverse() * basis).orthonormalized()


func _hips(at: Vector3, turn: Basis) -> void:
	var root := _at("root")
	_bones["pelvis"].origin = root.affine_inverse() * at
	_set_turn("pelvis", turn * _at("pelvis").basis)


func _kick(motion: KickMotion, base: int) -> void:
	var active := "_l" if base == Move.SIDE_KICK else "_r"
	var other := "_r" if active == "_l" else "_l"
	var sign_x := 1.0 if active == "_l" else -1.0
	var foot := _at("foot" + active)
	var planted := _at("foot" + other)
	var spine := _at("spine_01")
	var neck := _at("neck_01")
	var lift := motion.lift
	var lean := deg_to_rad(-motion.lean * lift)
	var turn := Basis(Vector3.UP, deg_to_rad(motion.yaw * lift))
	var hip := _at("pelvis").origin.lerp(motion.hip, lift)
	hip.y += 0.31 * motion.air - 0.092 * sin(lift * PI) * (1.0 - motion.air)
	_hips(hip, Basis(Vector3.RIGHT, lean * 0.72) * turn)
	_set_turn(
		"spine_01",
		(
			Basis(Vector3.RIGHT, lean * 1.16)
			* Basis(Vector3.UP, deg_to_rad(motion.twist * lift))
			* spine.basis
		)
	)
	_set_turn("neck_01", Basis(Vector3.RIGHT, lean * 0.25) * neck.basis)
	var pivot := Basis(Vector3.UP, deg_to_rad(motion.pivot * lift))
	var knee := pivot * Vector3(-sign_x * 0.35, 0.0, 1.0)
	_leg(other, planted.origin + motion.support, knee, pivot * planted.basis)
	var target := (foot.origin + motion.step).lerp(motion.ankle, lift)
	# O plano de dobra acompanha a linha quadril–tornozelo. Com um polo fixo
	# o joelho vira para trás quando o pé recolhido passa sob o quadril.
	var axis := target - _at("thigh" + active).origin
	var pole := Vector3(sign_x * 0.16, maxf(0.0, axis.z), -axis.y)
	if base == Move.ROUNDHOUSE_KICK:
		var wind := motion.wind * lift
		pole.z = maxf(pole.z, 0.34 * (1.0 - motion.extension) * wind)
		pole.y += 0.28 * wind
	pole = Vector3(sign_x * 0.35, 0.0, 1.0).lerp(pole, lift)
	var align := Quaternion(foot.basis.y.normalized(), motion.toes.normalized())
	_leg(active, target, pole, Basis(Quaternion.IDENTITY.slerp(align, lift)) * foot.basis)
	_guard(other)
	_counterweight(active, sign_x, motion.opening)


## Girar o braço pela lateral. Interpolar a mão em linha reta atravessava
## o ombro no chute de perfil, invertendo a dobra do cotovelo.
func _counterweight(side: String, sign_x: float, weight: float) -> void:
	var upper := "upperarm" + side
	var fore := "lowerarm" + side
	var hand := "hand" + side
	var shoulder := _at(upper).origin
	var away := Vector3(sign_x * 0.34, -0.18, -0.29)
	var target := _guard_point(sign_x).lerp(shoulder + away, weight)
	target.x += sign_x * 0.22 * sin(PI * weight)
	var pole := Vector3(sign_x * 0.65, -1, -0.25).lerp(Vector3(sign_x, -1, 0), weight)
	_solve(upper, fore, hand, target, pole)
	var direction := Vector3(sign_x * 0.7, -0.1, -0.7).normalized()
	_align_hand(side, _guard_axis(sign_x).slerp(direction, weight))


func _leg(side: String, target: Vector3, pole: Vector3, foot: Basis) -> void:
	_solve("thigh" + side, "calf" + side, "foot" + side, target, pole)
	_set_turn("foot" + side, foot)


## O pé traseiro continua no chão na carga. A extensão da mão começa depois
## do giro do quadril. No uppercut o impulso sobe do joelho até o ombro.
func _punch(move: int, t: float, hit: float) -> void:
	var shape := PUNCH[move]
	var up := move == Move.UPPERCUT
	var cross := move == Move.CROSS
	var hook := move == Move.HOOK
	var release := smoothstep(hit - 0.13, hit - 0.016, t)
	var load := smoothstep(0.0, hit - 0.11, t) * (1.0 - release)
	var drive := (
		release * (1.0 - smoothstep(hit + 0.085, hit + (0.15 if move == Move.JAB else 0.27), t))
	)
	var turn := Basis(Vector3.UP, deg_to_rad(shape.z * load + shape.w * drive))
	var lean := Basis(Vector3.RIGHT, deg_to_rad(12 * load + (-6 if up else 8) * drive))
	var neck := _at("neck_01")
	var spine := _at("spine_01")
	var left := _at("foot_l")
	var right := _at("foot_r")
	var hip := _at("pelvis").origin
	hip.y -= shape.x * load + shape.y * drive
	hip.x += (0.062 if cross or up else -0.065) * (drive - load)
	hip.z += (0.13 if hook or up else 0.035) * drive
	_hips(hip, turn)
	_set_turn("spine_01", lean * spine.basis)
	_set_turn("neck_01", neck.basis)
	_plant("_l", left)
	_plant("_r", right)
	var side := "_r" if cross or up else "_l"
	_guard("_l" if side == "_r" else "_r")
	_strike(move, side, t - hit, load)


## O jab já recolhe quando o direto começa. O gancho passa pela linha do
## alvo e o uppercut continua subindo, mesmo depois do instante de acerto.
func _strike(move: int, side: String, dt: float, load: float) -> void:
	var upper := "upperarm" + side
	var fore := "lowerarm" + side
	var hand := "hand" + side
	var sign_x := 1.0 if side == "_l" else -1.0
	var pole := Vector3(sign_x * 0.65, -1, -0.25)
	var start := _guard_point(sign_x)
	var shoulder := _at(upper).origin
	var aim := Vector3(-0.02, 1.40, 1.15)
	var reach := smoothstep(-0.105, -0.004, dt)
	var back := smoothstep(0.105, 0.235, dt)
	match move:
		Move.JAB:
			back = smoothstep(0.052, 0.155, dt)
		Move.CROSS:
			start += Vector3(-0.045, -0.07, -0.07) * load
		Move.HOOK:
			var sweep := smoothstep(-0.055, 0.087, dt)
			start += Vector3(0.13, -0.06, -0.065) * load
			aim = Vector3(0.23 - 0.58 * sweep, 1.42 - 0.14 * sweep, 0.80 - 0.35 * sweep * sweep)
			pole = pole.lerp(Vector3(1.0, -0.14, 0.0), reach)
			back = smoothstep(0.064, 0.235, dt)
		Move.UPPERCUT:
			var rise := smoothstep(-0.043, 0.085, dt)
			start = start.lerp(shoulder + Vector3(-0.09, -0.19, 0.25), load)
			aim = Vector3(0.005, 1.55 + 0.31 * rise, 0.52 - 0.235 * rise)
			back = smoothstep(0.135, 0.315, dt)
	reach *= 1.0 - back
	var length := _bones[fore].origin.length() + _bones[hand].origin.length()
	var limit := shoulder + (aim - shoulder).limit_length(length - 0.002)
	var target := start.lerp(limit, reach)
	if move == Move.UPPERCUT:
		target.z += 0.104 * sin(PI * reach)
	if move == Move.HOOK:
		target.x += 0.10 * sin(PI * reach)
		pole = pole.lerp(Vector3(0.65, -1, -0.25), back)
	_solve(upper, fore, hand, target, pole)
	var axis := _at(fore).basis.y.normalized()
	_align_hand(side, _guard_axis(sign_x).slerp(axis, reach))


func _plant(side: String, foot: Transform3D) -> void:
	_solve("thigh" + side, "calf" + side, "foot" + side, foot.origin)
	_set_turn("foot" + side, foot.basis)


## A manopla tem volume para além do punho. Abrir também o cotovelo evita
## que o antebraço atravesse o queixo ao proteger a face.
func _guard(side: String) -> void:
	var sign_x := 1.0 if side == "_l" else -1.0
	_solve(
		"upperarm" + side,
		"lowerarm" + side,
		"hand" + side,
		_guard_point(sign_x),
		Vector3(sign_x * 0.65, -1, -0.25)
	)
	_align_hand(side, _guard_axis(sign_x))


func _guard_point(sign_x: float) -> Vector3:
	return _at("Head").origin + Vector3(sign_x * 0.215, -0.12, 0.245)


func _guard_axis(sign_x: float) -> Vector3:
	return Vector3(-sign_x * 0.12, 0.93, 0.35).normalized()


func _align_hand(side: String, axis: Vector3) -> void:
	var bone := "hand" + side
	var wrist := _at("lowerarm" + side).basis
	var tilt := Quaternion(wrist.y.normalized(), axis.normalized())
	var limit := minf(1.0, deg_to_rad(32.0) / maxf(tilt.get_angle(), 0.001))
	_set_turn(bone, Basis(Quaternion.IDENTITY.slerp(tilt, limit)) * wrist)


## Duas articulações com comprimentos reais. Sem polo, conserva a dobra original.
func _solve(
	first: String, mid: String, end: String, target: Vector3, pole: Vector3 = Vector3.ZERO
) -> void:
	var a := _at(first)
	var b := _at(mid)
	var c := _at(end)
	var upper := b.origin - a.origin
	var lower := c.origin - b.origin
	var line := target - a.origin
	var axis := line.normalized()
	var length := clampf(
		line.length(),
		absf(upper.length() - lower.length()) + 0.001,
		upper.length() + lower.length() - 0.0002
	)
	var along := (upper.length_squared() - lower.length_squared() + length * length) / (2 * length)
	var bend := sqrt(maxf(0.0, upper.length_squared() - along * along))
	var side := (upper if pole.is_zero_approx() else pole).slide(axis).normalized()
	var joint := axis * along + side * bend
	var shin := axis * length - joint
	if first.begins_with("upperarm"):
		# No rig do aventureiro o cotovelo dobra em torno do eixo X local.
		# Usar o mesmo eixo nos dois segmentos evita torcer o antebraço.
		var hinge := side.cross(axis).normalized()
		var arm := joint.normalized()
		var fore := shin.normalized()
		_set_turn(first, Basis(hinge, arm, hinge.cross(arm)))
		_set_turn(mid, Basis(hinge, fore, hinge.cross(fore)))
		return
	_set_turn(first, Basis(Quaternion(upper.normalized(), joint.normalized())) * a.basis)
	_set_turn(mid, Basis(Quaternion(lower.normalized(), shin.normalized())) * b.basis)
