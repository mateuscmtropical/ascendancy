class_name ArmorBand
extends RefCounted
## Como as armaduras de lâmina de um mesmo grupo dividem o herói (itens 45 e 46 do dono, 01/01).
## - Os guerreiros atacam juntos ("se tem 3, juntar o grupo pra atacar"): cercam o herói e, com
##   todos ali, entram até MOST quase ao mesmo tempo, cada golpe no instante dele; acabada a
##   investida, estudam-no de perto. A assassina que está sozinha entra com eles.
## - Duas assassinas ou mais se revezam ("não dar folga: 1 ataca, recua, na mesma hora que recuou o
##   outro ataca"): entra a que espera há mais tempo, no instante em que a outra sai.
## - Arqueiras e magas atiram uma por vez, e menos enquanto uma lâmina está em cima dele. Cada uma
##   atirando quando queria, três arqueiras cobriam o herói de virotes: na galeria, mais da metade
##   do dano da luta vinha deles (medido com o piloto dos filmes, 01/01).
## Ninguém foge: antes uma só atacava por vez, e as outras rodeavam a 5 ou 6 m, andando para trás
## quando ele avançava. Números do Claude, o dono não escolheu.

## Quantos entram na mesma investida; os outros apertam o cerco e entram no lugar de quem acaba.
const MOST: int = 3
## Um entra depois do outro com esta folga (s).
const BETWEEN: Vector2 = Vector2(0.2, 0.45)
## Com todos a menos disto (m) do herói a investida sai; senão, quem está pronto espera por eles
## GATHERS segundos no máximo.
const GATHERED: float = 4.8
const GATHERS: float = 1.5
## De mais longe que isto (m) ninguém entra: chega primeiro.
const ENTERS_FROM: float = 7.4
## Quem entrou e não alcança o herói nisto (s) perde a vez.
const TAKES: float = 1.7
## Os acertos de duas delas caem a pelo menos isto (s) um do outro, para uma esquiva dar conta de
## cada um: quem vem depois segura a arma no alto, no máximo MOST_HELD.
const APART: float = 0.3
const MOST_HELD: float = 0.55
const HELD_STEP: float = 0.05
## Andando em volta, quanto ela fecha quando ele se afasta (m/s por m/s do passo). Só a menos de
## TIGHT (m) dele, corpo contra corpo, ela cede um pouco, para ter onde girar a arma.
const CLOSES: float = 1.5
const TIGHT: float = 1.5
const GIVES: float = 0.2
## Com as outras todas do mesmo lado, aperta o passo para o lado vazio até esta velocidade (m/s).
const SPREADS_AT: float = 3.4
## Do último tiro do grupo ao começo do próximo (s); com uma lâmina a menos de GATHERED dele a folga
## é maior, e sai um golpe só por vez, sem cadeia.
const SHOTS_APART: float = 1.0
const COVER_APART: float = 2.4
const WHOLE_CHAIN: int = 99
## Cada outra que espera há mais tempo passa na frente dela por isto (s).
const YIELDS: float = 0.25
## De quem chega a menos disto (m) ela se defende sem esperar a vez.
const DEFENDS: float = 4.0

## As assassinas do grupo estão se revezando.
var is_relaying: bool = false

var _assault: int = 0
var _entries: int = 0
## A folga sorteada para o próximo a entrar, e se já havia alguém dentro na última pergunta.
var _between: float = BETWEEN.x
var _is_under_way: bool = false


## O do grupo de creature: o mesmo para todas.
static func of(creature: Creature) -> ArmorBand:
	if creature.tactics.band == null:
		var known: int = creature.group.find_custom(
			func(member: Variant) -> bool: return _is_armor(member) and member.tactics.band != null
		)

		creature.tactics.band = (
			ArmorBand.new() if known < 0 else creature.group[known].tactics.band
		)

	return creature.tactics.band


## creature, pronta há ready_for segundos, pode entrar agora? Com a investida em curso, só quem
## ainda não entrou nela; senão começa outra, se ninguém mais o está estudando.
func lets_in(creature: Creature, ready_for: float) -> bool:
	var inside: int = 0
	var since: float = INF
	var is_calm: bool = true
	var are_all_here: bool = true

	if away(creature) > ENTERS_FROM:
		return false

	for member in creature.group:
		if member == creature or not _is_in_assaults(member):
			continue

		if member.has_lunge_turn():
			inside += 1
			since = minf(since, member._seconds - member.tactics.entered_at)
		else:
			is_calm = is_calm and not member.tactics.guard.is_open()
			are_all_here = are_all_here and away(member) <= GATHERED

	_is_under_way = inside > 0

	if _is_under_way:
		return inside < MOST and creature.tactics.entered != _assault and since >= _between

	return is_calm and (are_all_here or ready_for >= GATHERS)


## Entra na investida que lets_in lhe abriu.
func join(creature: Creature) -> void:
	_assault += 0 if _is_under_way else 1
	_step_in(creature, _assault)


## Há outra assassina na caça: as duas se revezam.
func relays(creature: Creature) -> bool:
	is_relaying = creature.group.any(_is_sister.bind(creature))

	return is_relaying


## Ninguém está dentro (a última já saltou para fora), e das que esperam prontas foi ela quem saiu
## há mais tempo.
func is_turn_of(creature: Creature) -> bool:
	if away(creature) > ENTERS_FROM:
		return false

	for member in creature.group:
		if not _is_sister(member, creature):
			continue

		if member.has_lunge_turn() or member._artist.is_yet_to_leave():
			return false

		if member.tactics.entered < creature.tactics.entered and _is_ready(member):
			return false

	return true


func take_turn(creature: Creature) -> void:
	_entries += 1
	_step_in(creature, _entries)


## creature, que luta de longe, pode atirar agora?
func lets_shoot(creature: Creature) -> bool:
	var is_covering: bool = creature.group.any(_is_on_him)
	var apart: float = COVER_APART if is_covering else SHOTS_APART
	var mine: float = _silence(creature)
	var least: float = mine

	creature._artist.longest = 1 if is_covering else WHOLE_CHAIN

	if away(creature) < DEFENDS:
		return true

	for member in creature.group:
		if member == creature or not _is_shooter(member):
			continue

		if member._artist.is_busy():
			return false

		least = minf(least, _silence(member))
		apart += YIELDS if _silence(member) > mine else 0.0

	return least >= apart


## Entrou e não alcançou o herói: a vez passa.
static func has_missed_turn(creature: Creature) -> bool:
	return creature._seconds - creature.tactics.entered_at > TAKES


static func away(creature: Creature) -> float:
	return creature._flat(creature.prey.global_position - creature.global_position).length()


## Quanto (s) ela segura a arma no alto para os acertos do golpe que começa (landings, daqui a
## quantos segundos cada um) não caírem junto dos de quem já está dentro.
static func wait_for(creature: Creature, landings: Array) -> float:
	var theirs: Array = []
	var best: float = 0.0
	var widest: float = -INF

	for member in creature.group:
		if member != creature and is_blade(member):
			theirs.append_array(member._artist.landings())

	if theirs.is_empty() or landings.is_empty():
		return 0.0

	for index in int(MOST_HELD / HELD_STEP) + 1:
		var gap: float = _narrowest(landings, theirs, index * HELD_STEP)

		if gap > widest:
			widest = gap
			best = index * HELD_STEP

		if gap >= APART:
			break

	return best


## Quanto do passo de quem está a distance dele e quer estar a radius é na direção dele.
static func closing(distance: float, radius: float) -> float:
	return -GIVES if distance < TIGHT else clampf(distance - radius, 0.0, CLOSES)


## Em volta do herói a radius metros, de olhos nele: para ele se está longe, de lado quando já
## chegou, e nunca para trás, venha ele ou não. Afasta-se das que estão do mesmo lado.
static func go_round(creature: Creature, radius: float, speed: float, delta: float) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var ahead: Vector3 = to_prey.normalized()
	var crowd: float = clampf(absf(PackSpread.crowding(creature)), 0.0, 1.0)
	var aside: Vector3 = ahead.cross(Vector3.UP) * PackSpread.side(creature)

	creature._is_wary = true
	creature._move_along(
		aside + ahead * closing(to_prey.length(), radius),
		lerpf(speed, maxf(speed, SPREADS_AT), crowd),
		delta,
		false
	)
	creature._face(to_prey, delta)

	if creature.drive != null and creature.drive.is_blocked:
		creature._strafe_side = -creature._strafe_side


## Viva, à caça e de lâmina na mão.
static func is_blade(member: Variant) -> bool:
	return (
		_is_armor(member)
		and member.tactics.guard != null
		and member.mood() == Creature.Mood.HUNT
		and not member.vitals.is_dead()
	)


## Há quanto tempo (s) saiu o último tiro dela.
static func _silence(member: Creature) -> float:
	return member._seconds - member._artist.struck_at


static func _is_shooter(member: Variant) -> bool:
	return (
		_is_armor(member)
		and ArmorSkirmish.KEEP.has(member.tactics.role)
		and member.mood() == Creature.Mood.HUNT
		and not member.vitals.is_dead()
	)


static func _is_on_him(member: Variant) -> bool:
	return is_blade(member) and not member.is_stunned() and away(member) <= GATHERED


func _step_in(creature: Creature, turn: int) -> void:
	creature.tactics.entered = turn
	creature.tactics.entered_at = creature._seconds
	creature._is_closing = true
	_between = creature._random.randf_range(BETWEEN.x, BETWEEN.y)


static func _narrowest(mine: Array, theirs: Array, wait: float) -> float:
	return mine.map(func(at: float) -> float: return _nearest(at + wait, theirs)).min()


static func _nearest(at: float, theirs: Array) -> float:
	return theirs.map(func(other: float) -> float: return absf(other - at)).min()


static func _is_armor(member: Variant) -> bool:
	return is_instance_valid(member) and member.tactics != null


func _is_in_assaults(member: Variant) -> bool:
	return (
		is_blade(member)
		and not member.is_stunned()
		and not (is_relaying and member.tactics.role == ArmorTactics.ASSASSIN)
	)


static func _is_sister(member: Variant, creature: Creature) -> bool:
	return member != creature and is_blade(member) and member.tactics.role == ArmorTactics.ASSASSIN


static func _is_ready(member: Creature) -> bool:
	return not member._artist.is_busy() and not member.is_stunned() and away(member) <= ENTERS_FROM
