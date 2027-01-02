class_name ArmorStalk
extends RefCounted
## A caça da assassina (ArmorTactics): agachada, ela nunca está à espera.
## - Sozinha (ou no meio de guerreiros, ArmorBand), dá voltas curtas em redor do herói que acabam
##   em bote: pelas costas assim que as vê, ou de onde estiver quando a volta acaba. Depois da
##   cadeia fica perto, anda em volta dele e o estuda, de lâminas na mão: é a hora de bater nela.
##   Não recua.
## - Com outra assassina na caça, revezam (item 46 do dono, 01/01: "não dar folga, 1 ataca, recua,
##   na mesma hora que recuou o outro ataca"): uma entra, golpeia e sai num mortal curto, e no
##   instante em que ela sai entra a que esperava, de outro lado. A hora do herói é quando uma
##   entra, antes do primeiro golpe, e quando ela sai (ArmorGuard).
## Se ele corre, ela corre mais. Referências, para o ritmo: a Lâmina Negra de Elden Ring e as lutas
## de Devil May Cry. Números do Claude.

## O quanto as costas do herói contam como costas (cosseno).
const BACK_COS: float = -0.35
## Cada volta: quanto dura, a que distância dele e a que velocidade. A distância muda no meio dela:
## ela entra e sai do alcance dele.
const PASS_SECONDS: Vector2 = Vector2(0.25, 0.7)
const RADIUS: Vector2 = Vector2(2.6, 3.8)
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
const CHASE_FROM: Vector2 = Vector2(3.2, 5.0)
const CHASE_SPEED: float = 5.9
## Sozinha, depois da cadeia: a que distância dele fica, e o passo.
const STUDY: float = 2.3
const STUDY_SPEED: float = 1.6
## No revezamento: quantos golpes liga, sorteado a cada vez, com o que sai, e de que distância
## espera a vez (m). Com dois sempre, o herói só tinha tempo de rolar.
const RELAY_CHAIN: Vector2i = Vector2i(1, 2)
const ALONE_CHAIN: int = 5
const AWAY: StringName = &"slip_away"
const WAITS_AT: Vector2 = Vector2(2.7, 3.5)
## Quanto tempo antes do bote o véu se rasga para o herói reagir, e a espera depois de um golpe
## rasgar o véu antes de sumir de novo.
const REVEAL_SECONDS: float = 0.22
const VEIL_COOLDOWN: float = 1.2
## O herói arma um golpe a menos disto (m), de frente para ela: às vezes (nerve, ArmorGuard) ela
## entra na mesma hora. De quanto em quanto tempo, no máximo.
const MEETS_FROM: float = 3.0
const MEETS_EVERY: float = 2.6

var _pass_left: float = PASS_SECONDS.y
var _weave_left: float = 0.0
var _radius: float = RADIUS.y
var _side: float = 1.0
var _ready_for: float = 0.0
var _is_pouncing: bool = false
var _is_chasing: bool = false
var _reveal_left: float = 0.0
var _veil_wait: float = 0.0
var _was_covering: bool = false
var _veil_health: float = 0.0
## O golpe do herói que ela já viu armar (-1, nenhum), e desde quando pode ir ao encontro de outro.
var _seen_blow: int = -1
var _meets_from: float = 0.0


## Um passo da caça (ArmorTactics.hunt_of); entre um golpe e outro, nunca no meio deles.
func hunt(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var band: ArmorBand = ArmorBand.of(creature)
	var is_relaying: bool = band.relays(creature)

	creature._artist.ending = AWAY if is_relaying else &""
	_keep_veil(delta, creature)

	if _is_pouncing:
		_is_pouncing = false
		_veil_wait = maxf(_veil_wait, VEIL_COOLDOWN)
		_start_pass(creature)

	if is_relaying:
		_take_turns(delta, creature, to_prey, band)
	elif not creature.tactics.guard.is_open():
		_stalk(delta, creature, to_prey, band)
	elif not _keeps_up(delta, creature, to_prey):
		ArmorBand.go_round(creature, STUDY, STUDY_SPEED, delta)


## Sozinha: a volta, e o bote.
func _stalk(delta: float, creature: Creature, to_prey: Vector3, band: ArmorBand) -> void:
	var is_seen: bool = _is_seen(creature, to_prey)

	_pass_left -= delta * (1.0 if is_seen or _pass_left < 0.0 else UNSEEN_SHARE)
	_ready_for += delta if creature._cooldown <= 0.0 else 0.0

	if (
		(_meets_his_blow(creature, to_prey) or _may_pounce(creature, to_prey))
		and band.lets_in(creature, _ready_for)
		and creature._artist.opens(delta)
	):
		_ready_for = 0.0
		_is_pouncing = true
		creature._artist.longest = ALONE_CHAIN
		band.join(creature)

		return

	if _keeps_up(delta, creature, to_prey):
		return

	_prowl(delta, creature, to_prey, is_seen)


## No revezamento: é a vez dela, entra já; senão espera perto, pronta, do lado que ele não vê.
func _take_turns(delta: float, creature: Creature, to_prey: Vector3, band: ArmorBand) -> void:
	if creature._is_closing and ArmorBand.has_missed_turn(creature):
		creature._is_closing = false

	if not creature._is_closing and band.is_turn_of(creature):
		band.take_turn(creature)
		creature._artist.longest = creature._random.randi_range(RELAY_CHAIN.x, RELAY_CHAIN.y)
		creature._artist.be_eager()

	if creature._is_closing:
		ShadowVeil.of(creature).tear()
		creature._cooldown = 0.0
		_is_pouncing = creature._artist.opens(delta)

		if not _is_pouncing:
			_chase(delta, creature)

		return

	if not _keeps_up(delta, creature, to_prey):
		_wait_her_turn(delta, creature, to_prey)


## Em volta dele, para as costas dele pelo lado vazio; só some no véu quem ele não está vendo.
func _wait_her_turn(delta: float, creature: Creature, to_prey: Vector3) -> void:
	var is_seen: bool = _is_seen(creature, to_prey)

	_weave_left -= delta

	if _weave_left <= 0.0:
		_weave_left = _between(creature, WEAVE_SECONDS)
		_radius = _between(creature, WAITS_AT)

	if is_seen:
		ShadowVeil.of(creature).tear()
	else:
		_hide(creature)

	ArmorBand.go_round(creature, _radius, PROWL_SPEED if is_seen else UNSEEN_SPEED, delta)


## Ele se afastou: ela corre atrás. Falso se já está perto.
func _keeps_up(delta: float, creature: Creature, to_prey: Vector3) -> bool:
	_is_chasing = (
		to_prey.length() > (CHASE_FROM.x if _is_chasing else CHASE_FROM.y)
		or not ArmorTactics.sees(creature)
		or ArmorPost.is_on_other_floor(creature)
	)

	if _is_chasing:
		_chase(delta, creature)

	return _is_chasing


static func _chase(delta: float, creature: Creature) -> void:
	creature._move_along(
		ArmorPost.way_to(creature, creature.prey.global_position), CHASE_SPEED, delta
	)


static func _is_seen(creature: Creature, to_prey: Vector3) -> bool:
	return ArmorTactics.front_of(creature.prey).dot(-to_prey.normalized()) > SEEN_COS


## Um sorteio por golpe dele.
func _meets_his_blow(creature: Creature, to_prey: Vector3) -> bool:
	var combat: PlayerCombat = creature.prey.get_node_or_null(^"PlayerCombat") as PlayerCombat
	var blow: int = -1
	var is_new: bool

	if combat != null and combat.fighter.is_attacking():
		blow = combat.fighter.current_move()

	is_new = blow >= 0 and blow != _seen_blow
	_seen_blow = blow

	if (
		not is_new
		or creature._seconds < _meets_from
		or to_prey.length() > MEETS_FROM
		or not _is_seen(creature, to_prey)
		or creature._random.randf() >= creature.tactics.guard.nerve
	):
		return false

	_meets_from = creature._seconds + MEETS_EVERY

	return true


## Já o estudou, e lhe vê as costas ou a volta acabou. Se ainda está no véu, rasga-o um instante
## antes do bote para o jogador ter tempo de reagir.
func _may_pounce(creature: Creature, to_prey: Vector3) -> bool:
	var is_behind: bool = ArmorTactics.front_of(creature.prey).dot(-to_prey.normalized()) < BACK_COS
	var veil: ShadowVeil = ShadowVeil.of(creature)

	if _reveal_left > 0.0 or ArmorPost.is_on_other_floor(creature):
		return false

	if creature._cooldown > 0.0 or not (is_behind or _pass_left <= 0.0):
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


func _start_pass(creature: Creature) -> void:
	creature._artist.opens_from = _between(creature, POUNCE_FROM)
	_pass_left = _between(creature, PASS_SECONDS)
	_side = -_side if creature._random.randf() < 0.5 else _side


## Agachada em redor dele, de frente para ele, para as costas pelo lado mais curto. Some no véu ao
## dar a volta (fora do aviso de bote e da pausa após ser descoberta); barrada por parede, vira.
func _prowl(delta: float, creature: Creature, to_prey: Vector3, is_seen: bool) -> void:
	var out: Vector3 = -to_prey.normalized()
	var way: Vector3

	_weave_left -= delta

	if _weave_left <= 0.0:
		_weave_left = _between(creature, WEAVE_SECONDS)
		_radius = _between(creature, RADIUS)

	if not is_seen:
		_side = signf(_angle_to_back(creature))

	_hide(creature)
	way = (Vector3.UP.cross(out) * -_side - out * ArmorBand.closing(to_prey.length(), _radius))
	creature._is_wary = true
	creature._move_along(way, PROWL_SPEED if is_seen else UNSEEN_SPEED, delta, false)
	creature._face(to_prey, delta)

	if creature.drive != null and creature.drive.is_blocked:
		_side = -_side


func _hide(creature: Creature) -> void:
	var veil: ShadowVeil = ShadowVeil.of(creature)

	if _reveal_left > 0.0 or _veil_wait > 0.0 or veil.is_covering():
		return

	veil.cover()
	_was_covering = veil.is_covering()
	_veil_health = creature.vitals.value(Vitals.Pool.HEALTH)


## Um golpe do herói rasgou o véu: ela não some de novo tão cedo.
func _keep_veil(delta: float, creature: Creature) -> void:
	var is_covering: bool = ShadowVeil.of(creature).is_covering()
	var is_hurt: bool = creature.vitals.value(Vitals.Pool.HEALTH) < _veil_health - 0.01

	_reveal_left = maxf(_reveal_left - delta, 0.0)
	_veil_wait = maxf(_veil_wait - delta, 0.0)

	if _was_covering and not is_covering and is_hurt:
		_veil_wait = VEIL_COOLDOWN

	_was_covering = is_covering


## Do rumo das costas do herói ao rumo em que ela está, com sinal.
static func _angle_to_back(creature: Creature) -> float:
	var back: Vector3 = -ArmorTactics.front_of(creature.prey)
	var from_prey: Vector3 = creature._flat(
		creature.global_position - creature.prey.global_position
	)

	return back.signed_angle_to(from_prey, Vector3.UP)


static func _between(creature: Creature, span: Vector2) -> float:
	return creature._random.randf_range(span.x, span.y)
