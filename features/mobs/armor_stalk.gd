class_name ArmorStalk
extends RefCounted
## A caça da assassina (ArmorTactics): agachada ela nunca está à espera. Cada volta em redor do
## herói é curta e acaba em bote: pelas costas assim que as vê, ou de onde estiver quando a volta
## acaba. Depois da cadeia recobra o fôlego diante dele, é a hora de bater nela, e já entra na
## próxima volta; se ele corre, ela corre mais. Antes, com o herói de frente, passava 6,2 s
## agachada entre um ataque e outro (o dono, 31/12: "ele agacha mas não ataca muitas vezes").
## Referências, para o ritmo: a Lâmina Negra de Elden Ring e as lutas de Devil May Cry. Números do
## Claude.

## O quanto as costas do herói contam como costas (cosseno).
const BACK_COS: float = -0.35
## Cada volta: quanto dura, a que distância dele e a que velocidade. A distância muda no meio dela:
## ela entra e sai do alcance dele.
const PASS_SECONDS: Vector2 = Vector2(0.35, 1.0)
const RADIUS: Vector2 = Vector2(2.7, 4.4)
## De que distância sai o bote, sorteada a cada volta: perseguindo, abria sempre com o salto.
const POUNCE_FROM: Vector2 = Vector2(4.0, 6.2)
const WEAVE_SECONDS: Vector2 = Vector2(0.25, 0.55)
const PROWL_SPEED: float = 3.0
## Com o herói virado para ela até isto (cosseno), ela é vista: roda para o lado que sorteou. Senão
## aperta o passo pelo lado mais curto até as costas dele, e a volta dura mais: vale a espera.
const SEEN_COS: float = 0.5
const UNSEEN_SPEED: float = 4.4
const UNSEEN_SHARE: float = 0.35
## Mais longe que CHASE_FROM.y ela corre em pé, mais depressa que o herói (5,2 m/s), até
## CHASE_FROM.x dele: parando logo na beira, quem corria escapava sempre.
const CHASE_FROM: Vector2 = Vector2(3.4, 6.0)
const CHASE_SPEED: float = 5.9
## A saída depois da cadeia: quanto dura, a que velocidade e quanto dela é para trás.
const LEAVE_SECONDS: Vector2 = Vector2(0.22, 0.45)
const LEAVE_SPEED: float = 3.8
const LEAVE_BACK: float = 0.9
## Outra do bando no meio da cadeia: espera a vez rodeando, no máximo isto além da volta.
const TURN_SECONDS: float = 1.0
## Quanto tempo antes do bote o véu se rasga para o herói reagir, e a espera depois de um golpe
## rasgar o véu antes de sumir de novo.
const REVEAL_SECONDS: float = 0.22
const VEIL_COOLDOWN: float = 1.2
## O herói arma um golpe a menos disto (m), de frente para ela: às vezes (nerve, ArmorGuard) ela já
## não está lá, e de onde o mortal acaba volta em bote. De quanto em quanto tempo, no máximo.
const SLIP_FROM: float = 3.0
const SLIP_EVERY: float = 2.6
const SLIP: StringName = &"slip_away"

var _pass_left: float = PASS_SECONDS.y
var _leave_left: float = 0.0
var _weave_left: float = 0.0
var _radius: float = RADIUS.y
var _side: float = 1.0
var _is_pouncing: bool = false
var _is_chasing: bool = false
var _reveal_left: float = 0.0
var _veil_wait: float = 0.0
var _was_covering: bool = false
var _veil_health: float = 0.0
## O golpe do herói que ela já viu armar (-1, nenhum), e desde quando pode se esquivar de novo.
var _seen_blow: int = -1
var _slips_from: float = 0.0


## Um passo da caça (ArmorTactics.hunt_of); entre um golpe e outro, nunca no meio deles.
func hunt(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var veil: ShadowVeil = ShadowVeil.of(creature)
	var is_seen: bool

	_reveal_left = maxf(_reveal_left - delta, 0.0)
	_veil_wait = maxf(_veil_wait - delta, 0.0)

	if (
		_was_covering
		and not veil.is_covering()
		and creature.vitals.value(Vitals.Pool.HEALTH) < _veil_health - 0.01
	):
		_veil_wait = VEIL_COOLDOWN

	_was_covering = veil.is_covering()

	if _slips(creature, to_prey):
		return

	if _is_pouncing:
		_is_pouncing = false
		# Acabou a cadeia, e com ela a vez do herói (catch_breath): ela ainda fica à vista. Quem
		# não parou para respirar sai em diagonal.
		_veil_wait = maxf(_veil_wait, VEIL_COOLDOWN)
		_leave_left = 0.0 if creature._artist.is_rested else _between(creature, LEAVE_SECONDS)
		_start_pass(creature)

	if _leave_left > 0.0:
		_leave_left -= delta
		_go_round(delta, creature, to_prey, LEAVE_BACK, LEAVE_SPEED)

		return

	is_seen = ArmorTactics.front_of(creature.prey).dot(-to_prey.normalized()) > SEEN_COS
	_pass_left -= delta * (1.0 if is_seen or _pass_left < 0.0 else UNSEEN_SHARE)

	if _may_pounce(creature, to_prey) and creature._artist.opens(delta):
		_is_pouncing = true
		creature._is_closing = true

		return

	_is_chasing = (
		to_prey.length() > (CHASE_FROM.x if _is_chasing else CHASE_FROM.y)
		or not ArmorTactics.sees(creature)
		or ArmorPost.is_on_other_floor(creature)
	)

	if _is_chasing:
		creature._move_along(
			ArmorPost.way_to(creature, creature.prey.global_position), CHASE_SPEED, delta
		)

		return

	_prowl(delta, creature, to_prey, is_seen)


## Um sorteio por golpe dele.
func _slips(creature: Creature, to_prey: Vector3) -> bool:
	var combat: PlayerCombat = creature.prey.get_node_or_null(^"PlayerCombat") as PlayerCombat
	var guard: ArmorGuard = ArmorGuard.held_by(creature)
	var blow: int = -1
	var is_new: bool

	if combat == null or guard == null:
		return false

	if combat.fighter.is_attacking():
		blow = combat.fighter.current_move()

	is_new = blow >= 0 and blow != _seen_blow
	_seen_blow = blow

	if (
		not is_new
		or creature._seconds < _slips_from
		or to_prey.length() > SLIP_FROM
		or ArmorTactics.front_of(creature.prey).dot(-to_prey.normalized()) < SEEN_COS
		or creature._random.randf() >= guard.nerve
	):
		return false

	_slips_from = creature._seconds + SLIP_EVERY
	_is_pouncing = true
	creature._artist.answer(SLIP)

	return true


## Já descansou da cadeia de antes, e lhe vê as costas ou a volta acabou. Se ainda está no véu,
## rasga-o um instante antes do bote para o jogador ter tempo de reagir.
func _may_pounce(creature: Creature, to_prey: Vector3) -> bool:
	var is_behind: bool = ArmorTactics.front_of(creature.prey).dot(-to_prey.normalized()) < BACK_COS
	var veil: ShadowVeil = ShadowVeil.of(creature)

	if _reveal_left > 0.0 or ArmorPost.is_on_other_floor(creature):
		return false

	if creature._cooldown > 0.0 or not (is_behind or _pass_left <= 0.0):
		return false

	if _pass_left > -TURN_SECONDS and _is_crowded(creature):
		return false

	if veil.is_covering():
		if to_prey.length() > minf(creature._artist.opens_from, POUNCE_FROM.y):
			return false

		veil.tear()
		_was_covering = false
		_reveal_left = REVEAL_SECONDS
		_pass_left = minf(_pass_left, 0.0)

		return false

	return true


## Outra já está no meio da cadeia dela.
static func _is_crowded(creature: Creature) -> bool:
	for member in creature.group:
		if member != creature and is_instance_valid(member) and member.has_lunge_turn():
			return true

	return false


func _start_pass(creature: Creature) -> void:
	creature._artist.opens_from = _between(creature, POUNCE_FROM)
	_pass_left = _between(creature, PASS_SECONDS)
	_side = -_side if creature._random.randf() < 0.5 else _side


## Agachada em redor dele, de frente para ele, para as costas pelo lado mais curto.
func _prowl(delta: float, creature: Creature, to_prey: Vector3, is_seen: bool) -> void:
	_weave_left -= delta

	if _weave_left <= 0.0:
		_weave_left = _between(creature, WEAVE_SECONDS)
		_radius = _between(creature, RADIUS)

	if not is_seen:
		_side = signf(_angle_to_back(creature))

	_go_round(
		delta,
		creature,
		to_prey,
		clampf(_radius - to_prey.length(), -1.2, 1.2),
		PROWL_SPEED if is_seen else UNSEEN_SPEED
	)


## De lado em volta dele, away para fora da roda. Some no véu ao dar a volta nas costas do herói
## (fora do aviso de bote e da pausa após ser descoberta). Barrada por uma parede, vira.
func _go_round(
	delta: float, creature: Creature, to_prey: Vector3, away: float, speed: float
) -> void:
	var out: Vector3 = -to_prey.normalized()
	var way: Vector3 = Vector3.UP.cross(out) * -_side + out * away
	var veil: ShadowVeil = ShadowVeil.of(creature)

	if _reveal_left <= 0.0 and _veil_wait <= 0.0 and not veil.is_covering():
		veil.cover()
		_was_covering = veil.is_covering()
		_veil_health = creature.vitals.value(Vitals.Pool.HEALTH)

	creature._is_wary = true
	creature._move_along(way, speed, delta, false)
	creature._face(to_prey, delta)

	if creature.drive != null and creature.drive.is_blocked:
		_side = -_side


## Do rumo das costas do herói ao rumo em que ela está, com sinal.
static func _angle_to_back(creature: Creature) -> float:
	var back: Vector3 = -ArmorTactics.front_of(creature.prey)
	var from_prey: Vector3 = creature._flat(
		creature.global_position - creature.prey.global_position
	)

	return back.signed_angle_to(from_prey, Vector3.UP)


static func _between(creature: Creature, span: Vector2) -> float:
	return creature._random.randf_range(span.x, span.y)
