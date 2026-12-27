class_name BossRecoil
extends SkeletonModifier3D
## O chefe acusa o golpe com o tronco: a coluna dobra para longe dele, a cabeça chega depois e tudo
## volta balançando, por cima do clipe e sem cortar o golpe que ele está dando (antes só o modelo
## inteiro tremia). Quadril e pernas não se mexem, então os pés ficam no chão. Só desenho: postura,
## vida e tempos são do Boss. Os números ficam em impact_tuning.tres (Boss flinch).

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
## Quanto de tudo cada osso leva; o último é a cabeça. Em quatro patas só o pescoço e a cabeça:
## as patas da frente saem do peito.
const MAN: Dictionary[String, float] = {
	"spine_01": 0.2, "spine_02": 0.25, "spine_03": 0.3, "neck_01": 0.25, "Head": 0.5
}
const GOBLIN: Dictionary[String, float] = {"spine": 0.35, "chest": 0.4, "neck": 0.3, "head": 0.5}
const BEAST: Dictionary[String, float] = {"neck": 0.6, "head": 0.7}
const FOREPAW: String = "forefoot.L"
## A cabeça segue o tronco com este atraso.
const HEAD_LAG: float = 0.05

var _creature: Creature
var _bones: PackedInt32Array = []
var _shares: PackedFloat32Array = []
var _seconds: float = 0.0
## Eixo vezes ângulo (rad), no espaço do esqueleto: de onde partiu e o mais longe a que vai.
var _from: Vector3 = Vector3.ZERO
var _peak: Vector3 = Vector3.ZERO


## O do corpo model, antes dos outros modificadores dele (SpearGrip corrige a haste depois); null
## sem coluna para dobrar.
static func put_on(model: Node3D, creature: Creature) -> BossRecoil:
	var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	var recoil: BossRecoil

	if found.is_empty():
		return null

	recoil = BossRecoil.new()
	recoil._creature = creature
	recoil.active = false
	recoil._learn(found[0])
	found[0].add_child(recoil)
	found[0].move_child(recoil, 0)

	return recoil


## Apanhou: push, para onde o golpe empurra (no mundo) e quanto (m).
func take(push: Vector3) -> void:
	var way: Vector3 = get_skeleton().global_basis.inverse() * push
	var share: float = clampf(push.length() / TUNING.push_most, 0.0, 1.0)
	var degrees: float = lerpf(TUNING.boss_lean_light, TUNING.boss_lean_heavy, share)
	var axis: Vector3

	way.y = 0.0

	if way.is_zero_approx() or _bones.is_empty():
		return

	way = way.normalized()

	# Para a frente ele já está dobrado no golpe, e o que leva na mão raspa no chão.
	if way.z > 0.0:
		degrees *= lerpf(1.0, TUNING.boss_lean_forward_share, way.z)

	if _creature.is_winding_up():
		degrees *= TUNING.boss_lean_striking_share

	axis = Vector3.UP.cross(way) + Vector3.UP * way.x * TUNING.boss_twist_share
	_from = _lean_at(_seconds) if active else Vector3.ZERO
	_peak = axis * deg_to_rad(degrees)
	_seconds = 0.0
	active = true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	# Com o corpo preso no golpe (HitFreeze) ele chega ao mais torto e espera lá.
	if HitFreeze.is_held(_creature):
		_seconds = minf(_seconds + delta, CreatureFlinch.OUT_SECONDS)
	else:
		_seconds += delta

	if _seconds > TUNING.boss_settle_seconds + HEAD_LAG:
		active = false

		return

	for index in _bones.size():
		var is_head: bool = index == _bones.size() - 1
		var lean: Vector3 = _lean_at(_seconds - (HEAD_LAG if is_head else 0.0)) * _shares[index]
		var pose: Transform3D = skeleton.get_bone_global_pose(_bones[index])

		if lean.is_zero_approx():
			continue

		pose.basis = Basis(lean.normalized(), lean.length()) * pose.basis
		skeleton.set_bone_global_pose(_bones[index], pose)


func _lean_at(seconds: float) -> Vector3:
	var out: float = CreatureFlinch.OUT_SECONDS
	var back: float = clampf((seconds - out) / (TUNING.boss_settle_seconds - out), 0.0, 1.0)

	if seconds <= out:
		return _from.lerp(_peak, clampf(seconds / out, 0.0, 1.0))

	return _peak * pow(1.0 - back, 2.0) * cos(back * TAU * TUNING.boss_swings)


func _learn(skeleton: Skeleton3D) -> void:
	var shares: Dictionary[String, float] = GOBLIN

	if skeleton.find_bone(FOREPAW) >= 0:
		shares = BEAST
	elif skeleton.find_bone(MAN.keys()[0]) >= 0:
		shares = MAN

	for bone in shares:
		if skeleton.find_bone(bone) >= 0:
			_bones.append(skeleton.find_bone(bone))
			_shares.append(shares[bone])
