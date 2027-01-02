class_name TimelyDefence
extends Node
## Defender na hora, sem botão novo. O escudo erguido pouco antes do golpe o segura inteiro, estala
## e desequilibra quem bateu (o chefe perde postura; o bicho cambaleia); a rolada no último instante
## devolve a estamina e freia o mundo um piscar. Depois de qualquer uma, o golpe do herói dói mais
## por um momento. Quem só deixa o escudo erguido, ou rola cedo, joga como sempre jogou. O golpe que
## pega em volta inteira não se apara (StrikeGlint o mostra vermelho): desse se rola. Referências:
## aparar e contragolpe de Elden Ring, defletir de Sekiro (apertar em seguida encurta a janela), a
## esquiva de Bayonetta e a guarda de Devil May Cry. Números do Claude.

signal deflected(striker: Node)
signal slipped(striker: Node)

## O escudo subiu há menos que isto.
const GUARD_WINDOW: float = 0.2
## Erguido de novo antes de EAGER_WITHIN, a janela encolhe: não adianta piscar o escudo.
const EAGER_WINDOW: float = 0.08
const EAGER_WITHIN: float = 0.7
const SLIP_WINDOW: float = 0.24
const STAMINA_BACK: float = 20.0
const COUNTER_SECONDS: float = 1.8
const COUNTER_SCALE: float = 1.35
## Parte da postura do chefe que cada defesa tira.
const POISE_BY_GUARD: float = 0.3
const POISE_BY_SLIP: float = 0.08
## Bicho mais longe que isto (o arqueiro) não cambaleia.
const NEAR: float = 4.0
const GUARD_STOP: float = 0.09
## Segundos e escala do mundo freado na esquiva.
const SLIP_SLOW: Vector2 = Vector2(0.2, 0.3)
const SPARK_AT: Vector3 = Vector3(0.0, 1.2, 0.55)
const LOUD_DB: float = 3.0

var combat: PlayerCombat

var _raised_for: float = INF
var _lowered_for: float = INF
var _window: float = GUARD_WINDOW
var _rolled_for: float = INF
var _counter: float = 0.0
## Quem já foi esquivado nesta rolada: a onda que fica em cima dela conta uma vez.
var _has_slipped: bool = false


func _physics_process(delta: float) -> void:
	_counter = maxf(_counter - delta, 0.0)
	combat.fighter.is_countering = _counter > 0.0
	_rolled_for = _rolled_for + delta if combat.dodge.is_rolling() else INF

	if combat.dodge.is_rolling() and _rolled_for == INF:
		_rolled_for = 0.0
		_has_slipped = false

	if not combat.fighter.is_blocking():
		_raised_for = INF
		_lowered_for += delta
	elif _raised_for == INF:
		_window = EAGER_WINDOW if _lowered_for < EAGER_WITHIN else GUARD_WINDOW
		_raised_for = 0.0
		_lowered_for = 0.0
	else:
		_raised_for += delta


## Quanto o golpe de mão do autor dói agora.
static func scale_of(author: Node) -> float:
	var defence: TimelyDefence = (
		author.get_node_or_null(^"PlayerCombat/TimelyDefence") as TimelyDefence
		if author != null
		else null
	)

	return COUNTER_SCALE if defence != null and defence._counter > 0.0 else 1.0


func is_countering() -> bool:
	return _counter > 0.0


## O escudo está erguido e virado para quem bate.
func faces(toward_attacker: Vector3) -> bool:
	var flat_toward: Vector3 = Vector3(toward_attacker.x, 0.0, toward_attacker.z).normalized()
	var facing: Vector3 = combat.model.global_basis.z

	return (
		combat.fighter.is_blocking()
		and (
			flat_toward.dot(Vector3(facing.x, 0.0, facing.z).normalized())
			>= PlayerCombat.SHIELD_COSINE
		)
	)


## O golpe de striker chegou ao escudo virado para ele: verdade se foi segurado na hora.
func deflects(striker: Node, impact: Impact) -> bool:
	if _raised_for > _window or not _can_deflect(striker):
		return false

	_counter = COUNTER_SECONDS
	_raised_for = INF
	combat.vitals.restore(Vitals.Pool.STAMINA, STAMINA_BACK)
	combat.camera.impulse.strike(impact.direction, PlayerStagger.TUNING.throw_guard, GUARD_STOP)
	StrikeGlint.flash(
		combat.player.get_parent(), combat.model.to_global(SPARK_AT), StrikeGlint.Kind.CAUGHT
	)
	HitSparks.burst(
		combat.player.get_parent(), combat.model.to_global(SPARK_AT), impact.direction, true
	)
	BlowSounds.play(
		combat.player.get_parent(),
		KeepSounds.pick(striker, "perfect", BlowSounds.PERFECT_GUARD),
		combat.model.to_global(SPARK_AT),
		LOUD_DB
	)
	_unbalance(striker, POISE_BY_GUARD)
	deflected.emit(striker)

	return true


## A rolada passou por dentro do golpe de striker.
func slip(striker: Node) -> void:
	if _has_slipped or _rolled_for > SLIP_WINDOW or not striker is Creature:
		return

	_has_slipped = true
	_counter = COUNTER_SECONDS
	combat.vitals.restore(Vitals.Pool.STAMINA, STAMINA_BACK)
	HitStop.stop(get_tree(), SLIP_SLOW.x, 0.0, SLIP_SLOW.y)
	BlowSounds.play(
		combat.player.get_parent(),
		KeepSounds.pick(striker, "dodge", BlowSounds.PERFECT_DODGE),
		combat.player.global_position + Vector3.UP
	)

	if striker is Boss:
		(striker as Boss).lose_poise(POISE_BY_SLIP)

	slipped.emit(striker)


func _can_deflect(striker: Node) -> bool:
	return striker is Creature and not (striker is Boss and not (striker as Boss).is_deflectable)


func _unbalance(striker: Node, share: float) -> void:
	var creature: Creature = striker as Creature

	if creature is Boss:
		(creature as Boss).lose_poise(share)
	elif creature.global_position.distance_to(combat.player.global_position) < NEAR:
		creature._stagger(false, Creature.BREAK_STUN_SECONDS, combat.player)
