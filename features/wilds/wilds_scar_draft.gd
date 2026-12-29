class_name WildsScarDraft
extends RefCounted
## O chão de cratera de uma explosão que ainda não veio: montado, cavado e queimado numa thread,
## fora da cena. Se ela vier igual, o WildsScars põe este na cena e só troca o chão liso pelo
## cavado; se não, joga fora. Nada no mundo muda antes disso.

## Quanto (m) o centro da explosão de verdade pode cair do previsto.
const CENTER_SLACK: float = 0.05

var scar: WildsScar
var center: Vector3
var fireball: float
## Raio e fundura da cratera.
var crater: Vector2
var caster: Node3D
## A conta, para quem espera por ela (FrameJobs.hold_for). Uma conta só se espera uma vez.
var task: int

## O chão cavado que a thread deixa (WildsScarGround.foresee_blast): altura por amostra, altura por
## célula da colisão, máscara e a parte dela que a explosão muda.
var heights: PackedFloat32Array
var damage_span: Vector2
var cells: PackedFloat32Array
var mask: Image
var mask_area: Rect2i
## A máscara do chão antes de a explosão pintar nela (só o estrago dos chões que ele junta).
var base_mask: PackedByteArray

## Os chões que este vai juntar e o último estrago de cada um quando a conta começou.
var _replaced: Array[WildsScar]
var _damage_times: Array
var _ground_after: WildsForeseenGround


## Começa a conta do chão new_scar, fora da cena, que vai juntar os replaced.
func _init(
	new_scar: WildsScar,
	blast: Vector4,
	blast_crater: Vector2,
	by: Node3D,
	replaced: Array[WildsScar]
) -> void:
	scar = new_scar
	center = Vector3(blast.x, blast.y, blast.z)
	fireball = blast.w
	crater = blast_crater
	caster = by
	_replaced = replaced
	_damage_times = replaced.map(_damage_time)
	scar.ground.keep_clear_of = caster
	scar.ground.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	scar.ground.copy_before_entering(replaced)
	task = OwnThreads.start(scar.ground.foresee_blast.bind(self))


## Serve para a explosão de raio blast_fireball em blast_center, num chão em area no lugar dos
## replaced? Chão que sara muda sem estrago novo.
func serves(
	blast_center: Vector3, blast_fireball: float, area: Rect2, replaced: Array[WildsScar]
) -> bool:
	var offset: Vector3 = blast_center - center

	return (
		is_equal_approx(blast_fireball, fireball)
		and Vector2(offset.x, offset.z).length() < CENTER_SLACK
		and area == scar.rect
		and replaced == _replaced
		and replaced.map(_damage_time) == _damage_times
		and not replaced.any(func(old: WildsScar) -> bool: return old.ground.is_healing())
	)


## O chão depois da explosão, para quem conta fora da cena (com o chão já na cena e task acabada).
## O queimado dos chões juntados ainda muda até o estouro fora do que ela reescreve: quem conta
## leva o de agora (WildsForeseenGround.seen_over).
func ground_after() -> WildsForeseenGround:
	if _ground_after == null:
		_ground_after = scar.ground.foreseen(self)

	return _ground_after


func digs(radius: float, depth: float) -> bool:
	return crater.is_equal_approx(Vector2(radius, depth))


func scorches(radius: float) -> bool:
	return is_equal_approx(radius, scorch_radius())


func scorch_radius() -> float:
	return fireball * ExplosionSpell.SCORCH_SHARE


static func _damage_time(old: WildsScar) -> int:
	return old.last_damage_msec
