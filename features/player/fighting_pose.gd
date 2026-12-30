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
## Abertura no quadril, contrapeso do peito e instante da dobra do joelho.
const KICK: Dictionary[Move, Vector3] = {
	Move.FRONT_KICK: Vector3(41, 29, 0.18),
	Move.ROUNDHOUSE_KICK: Vector3(34, 33, 0.17),
	Move.SIDE_KICK: Vector3(39, 18, 0.21),
}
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


func apply(source: Animation, move: int, base: int) -> Animation:
	var result := source.duplicate() as Animation
	_tracks.clear()
	_bones = _rest.duplicate()
	for bone in _bones:
		var path := NodePath("Armature/Skeleton3D:" + bone)
		var track := source.find_track(path, Animation.TYPE_ROTATION_3D)
		if track >= 0:
			_tracks[bone] = track
	_position = source.find_track(^"Armature/Skeleton3D:pelvis", Animation.TYPE_POSITION_3D)
	var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE.get(move, 0.0)
	for frame in range(ceili(source.length * FPS) + 1):
		_pose(source, result, move, base, minf(frame / FPS, source.length), hit)
	if move >= 0:
		_pose(source, result, move, base, hit, hit)
	if base == Move.ROUNDHOUSE_KICK:
		_swing(result, "_r", hit + 0.05, hit + 0.20)
	elif base == Move.SIDE_KICK:
		_swing(result, "_l", hit - 5.0 / FPS, hit)
	return result


## A dobra do joelho importado inverte em um quadro ao sair do circular
## e ao esticar o lateral. Ligar as duas poses pelo arco curto da articulação.
func _swing(clip: Animation, side: String, first: float, last: float) -> void:
	for part in ["thigh", "calf", "foot"]:
		var track := _tracks[part + side]
		var start := clip.rotation_track_interpolate(track, first)
		var end := clip.rotation_track_interpolate(track, last)
		for key in clip.track_get_key_count(track):
			var t := clip.track_get_key_time(track, key)
			if t > first and t < last:
				clip.track_set_key_value(track, key, start.slerp(end, smoothstep(first, last, t)))


func _pose(
	source: Animation, result: Animation, move: int, base: int, t: float, hit: float
) -> void:
	_bones["pelvis"].origin = source.position_track_interpolate(_position, t)
	for bone in _tracks:
		_bones[bone].basis = Basis(source.rotation_track_interpolate(_tracks[bone], t))
	var guard := 1.0
	if PUNCH.has(base):
		guard = _punch(base, t, hit)
	elif KICK.has(base):
		guard = _kick(base, t, hit, move != base)
	for side in SIDES:
		_guard(side, guard if _strikes(base, side) else 1.0)
	for bone in _tracks:
		var turn := _bones[bone].basis.get_rotation_quaternion()
		result.rotation_track_insert_key(_tracks[bone], t, turn.normalized())
	result.position_track_insert_key(_position, t, _bones["pelvis"].origin)


func _strikes(move: int, side: String) -> bool:
	if KICK.has(move):
		# Esquerda alta, direita livre para o contrapeso.
		return side == "_r"
	return move in [Move.JAB, Move.HOOK] if side == "_l" else move in [Move.CROSS, Move.UPPERCUT]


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


## Na perna de apoio a coxa gira no sentido contrário. Assim a sola conserva
## o lugar e a orientação enquanto a bacia leva a outra perna até a altura da cabeça.
func _kick(move: int, t: float, hit: float, flying: bool) -> float:
	var shape := KICK[move]
	var reach := smoothstep(shape.z, hit - 0.012, t) * (1.0 - smoothstep(hit + 0.06, hit + 0.20, t))
	var leg := "thigh_r" if move == Move.SIDE_KICK else "thigh_l"
	var pivot := _at(leg)
	var spine := _at("spine_01")
	var neck := _at("neck_01")
	var lift := Basis(Vector3.RIGHT, -deg_to_rad(shape.x + (1.0 if flying else 0.0)) * reach)
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(shape.y) * reach)
	var support := _at("foot_l")
	var hip := pivot.origin + lift * (_at("pelvis").origin - pivot.origin)
	var roundhouse := move == Move.ROUNDHOUSE_KICK and not flying
	if roundhouse:
		# O quadril passa sobre o apoio e leva o peito do pé até o adversário que recuou.
		hip += Vector3(0.0, -0.035, 0.24) * reach
	_hips(hip, lift)
	_set_turn(leg, pivot.basis)
	if roundhouse and reach > 0.0:
		_plant("_l", support)
	_set_turn("spine_01", lean * spine.basis)
	_set_turn("neck_01", neck.basis)
	return 1.0 - reach


## O pé traseiro continua no chão na carga. A extensão da mão começa depois
## do giro do quadril. No uppercut o impulso sobe do joelho até o ombro.
func _punch(move: int, t: float, hit: float) -> float:
	var shape := PUNCH[move]
	var up := move == Move.UPPERCUT
	var cross := move == Move.CROSS
	var hook := move == Move.HOOK
	var release := smoothstep(hit - 0.13, hit - 0.016, t)
	var load := smoothstep(0.0, hit - 0.11, t) * (1.0 - release)
	var drive := (
		release * (1.0 - smoothstep(hit + 0.085, hit + (0.15 if move == Move.JAB else 0.27), t))
	)
	var reach := (
		smoothstep(hit - 0.115, hit - 0.01, t) * (1.0 - smoothstep(hit + 0.095, hit + 0.22, t))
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
	hip.z += (0.10 if hook else 0.035) * drive
	_hips(hip, turn)
	_set_turn("spine_01", lean * spine.basis)
	_set_turn("neck_01", neck.basis)
	_plant("_l", left)
	_plant("_r", right)
	var side := "_r" if cross or up else "_l"
	var shoulder := _at("upperarm" + side).origin
	var aim := Vector3(-0.02, 1.43, 1.14)
	if up:
		aim = Vector3(0.02, 1.65, 0.48)
	elif hook:
		aim = Vector3(-0.14, 1.38, 0.63)
	var direction := (aim - shoulder).normalized()
	var hand := _at("hand" + side)
	# A mão encontra o limite do braço aos poucos, sem travar o cotovelo no arranque.
	var length := (
		(_at("lowerarm" + side).origin - shoulder).length()
		+ (_at("hand" + side).origin - _at("lowerarm" + side).origin).length()
	)
	var target := hand.origin.lerp(
		shoulder.direction_to(aim) * minf(length - 0.002, shoulder.distance_to(aim)) + shoulder,
		reach
	)
	if up:
		# A mão passa à frente do queixo a caminho da subida.
		target.z += 0.12 * sin(reach * PI)
	var elbow := Vector3.LEFT if side == "_r" else Vector3.RIGHT
	var pole := elbow * 0.45 + Vector3.DOWN
	if hook:
		pole = Vector3.RIGHT + Vector3.DOWN * 0.15
	_solve("upperarm" + side, "lowerarm" + side, "hand" + side, target, pole, reach)
	var wrist := _at("hand" + side).basis
	var correction := Quaternion(wrist.y.normalized(), direction)
	_set_turn("hand" + side, Basis(Quaternion.IDENTITY.slerp(correction, reach)) * wrist)
	return 1.0 - smoothstep(0.0, hit - 0.11, t) * (1.0 - smoothstep(hit + 0.11, hit + 0.28, t))


func _plant(side: String, foot: Transform3D) -> void:
	var knee := Vector3(0.5 if side == "_l" else -0.5, 0.0, 1.0)
	_solve("thigh" + side, "calf" + side, "foot" + side, foot.origin, knee, 0.0)
	_set_turn("foot" + side, foot.basis)


## A manopla tem volume para além do punho. Abrir também o cotovelo evita
## que o antebraço atravesse o queixo ao proteger a face.
func _guard(side: String, weight: float) -> void:
	if weight <= 0.0:
		return
	var sign_x := 1.0 if side == "_l" else -1.0
	var bone := "hand" + side
	var head := _at("Head").origin
	var pad := Vector3(sign_x * 0.215, -0.12, 0.245)
	var upper := "upperarm" + side
	var fore := "lowerarm" + side
	var start := _bones[upper].basis
	var bent := _bones[fore].basis
	_solve(upper, fore, bone, head + pad, Vector3(sign_x * 0.65, -1, -0.25), 1.0)
	_bones[upper].basis = start.slerp(_bones[upper].basis, weight)
	_bones[fore].basis = bent.slerp(_bones[fore].basis, weight)
	var wrist := _at(bone).basis
	var up := Vector3(-sign_x * 0.12, 0.93, 0.35).normalized()
	_set_turn(
		bone, Basis(Quaternion.IDENTITY.slerp(Quaternion(wrist.y.normalized(), up), weight)) * wrist
	)


## Duas articulações com comprimentos reais. Conserva a torção do membro original.
func _solve(
	first: String, mid: String, end: String, target: Vector3, pole: Vector3, share: float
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
	var side := upper.slide(axis).normalized().slerp(pole.slide(axis).normalized(), share)
	var joint := axis * along + side.normalized() * bend
	_set_turn(first, Basis(Quaternion(upper.normalized(), joint.normalized())) * a.basis)
	var shin := axis * length - joint
	_set_turn(mid, Basis(Quaternion(lower.normalized(), shin.normalized())) * b.basis)
