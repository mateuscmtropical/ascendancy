class_name CreatureArtist
extends RefCounted
## Quem luta pelo bicho comum (Creature): escolhe um golpe do repertório da espécie (ArtBook) pela
## distância, pelo que o herói está fazendo e pelo peso, nunca o mesmo duas vezes seguidas, e liga
## o próximo direto do acerto, sem voltar à guarda. O ritmo varia de golpe para golpe e às vezes a
## arma fica um instante a mais no alto. Referências, para o ritmo: os lobos e soldados de Elden
## Ring, as cadeias de Devil May Cry, os hilichurls de Genshin Impact. Números do Claude.
##
## Enquanto age, escreve os relógios que o resto do jogo lê no bicho: _windup (quanto falta para o
## acerto) e _recover (a abertura no fim da cadeia).

## Daqui (segundos de verdade) para o acerto ele não vira mais: sair de lado funciona.
const COMMIT_SECONDS: float = 0.16
## Chance de ligar outro golpe quando algum alcança.
const GO_ON: float = 0.75
const PACE_SPREAD: float = 0.1
## A arma presa no alto antes do acerto: a chance, e quanto dura.
const HOLD_CHANCE: float = 0.18
const HOLD_SECONDS: Vector2 = Vector2(0.14, 0.3)
const HOLD_AHEAD: float = 0.2
## Do último acerto até o golpe ligado, no tempo do golpe (carry troca).
const CARRY: float = 0.14
## Quanto o golpe que responde ao herói pesa a mais na escolha.
const ANSWER: float = 3.0
## O herói mais longe que isto (graus) da frente dele está nas costas.
const BEHIND: float = 100.0
## Um golpe cansa: cada vez que saiu entre os últimos LATELY, pesa isto a menos na escolha. Sem isso
## a sorte abria seis das nove cadeias da assassina com o mesmo salto.
const STALE: float = 0.3
const LATELY: int = 6
## Quem acabou uma cadeia espera até isto para voltar a fechar distância de longe com um golpe.
const LEAP_PATIENCE: float = 1.8
const WAITS_LESS: float = 2.4
## Do último acerto da cadeia até ele se largar no descanso dela (ends, no livro), e de até onde (m)
## o herói o aproveita: mais longe, nem para.
const ENDS_AFTER: float = 0.3
const ENDS_WITHIN: float = 6.5

## Quantos golpes ele liga no máximo, seja qual for o livro (o guarda de um chefe liga menos).
var longest: int = 99
## A parte da força do livro que vale para ele (o guarda de um chefe bate mais leve; ArmorRank).
var share: float = 1.0
## Quanto da pausa entre duas cadeias ele cumpre (ArmorRank).
var patience: float = 1.0
## De mais longe que isto (m) ele ainda não abre a cadeia: quem persegue sorteia a cada investida,
## senão abria sempre com o golpe de maior alcance. Afrouxa WAITS_LESS a cada segundo de espera.
var opens_from: float = INF

## Quando (segundos do bicho) saiu o último acerto dele, pegasse ou não.
var struck_at: float = -INF
## A última coisa que ela fez foi um descanso, até o fim.
var is_rested: bool = false

var _creature: Creature
var _book: Dictionary
var _moves: Dictionary
var _move: Dictionary = {}
var _name: StringName = &""
## Os últimos golpes, do mais novo ao mais velho.
var _lately: Array[StringName] = []
var _clock: float = 0.0
var _pace: float = 1.0
## O ritmo em que o clipe deste golpe entrou no corpo.
var _clip_pace: float = 1.0
## A cadeia já acertou uma vez e apertou (rush, no livro).
var _is_rushing: bool = false
var _done: int = 0
## O corpo está parado na pose do último acerto: no próximo passo volta ao relógio.
var _is_at_contact: bool = false
var _chain: int = 0
var _has_linked: bool = false
var _hold_left: float = 0.0
var _hold_at: float = INF
## Para que lado (o esquerdo dele, 1) sai o golpe que sai de lado.
var _side: float = 1.0
var _leap_wait: float = 0.0
var _steps: BossSteps = BossSteps.new()
var _combat: PlayerCombat
var _ribbons: BlowRibbons
var _feet: CreatureFeet


func _init(creature: Creature, book: Dictionary) -> void:
	_creature = creature
	_ribbons = BlowRibbons.new(creature._body)
	_book = book
	_moves = _book.get("moves", {})

	if ArmorRank.held_by(creature) != null:
		share = creature.tactics.rank.blow
		patience = creature.tactics.rank.rest

	if not _moves.is_empty():
		_leap_wait = creature._random.randf() * LEAP_PATIENCE
		ArtBody.learn(creature._body, _book)
		_feet = CreatureFeet.new(creature)
		creature._body._feet = _feet
		ShotCharge.give(creature, _moves)


func is_busy() -> bool:
	return not _move.is_empty()


## O golpe de agora (vazio fora de um).
func current() -> StringName:
	return _name if is_busy() else &""


## Golpes ligados na cadeia de agora, contando este.
func chain() -> int:
	return _chain


## A cadeia ainda não acabou: a vez do bando é dele.
func holds_turn() -> bool:
	return is_busy() and not _has_linked


func knows(move: StringName) -> bool:
	return _moves.has(move)


## Abre com este golpe na hora, sem esperar a vez nem o descanso: a resposta a um golpe do herói.
func answer(move: StringName) -> void:
	_creature._is_closing = true
	_chain = 0
	_is_rushing = false
	_begin(move)


## Falta acerto no golpe de agora.
func is_striking() -> bool:
	return is_busy() and _done < _strikes().size()


## Abre com um golpe que alcança o herói a esta distância; falso, nenhum alcança.
func opens(delta: float) -> bool:
	var move: StringName

	_leap_wait -= delta
	opens_from += WAITS_LESS * delta

	if _creature._distance_to_prey() > opens_from:
		return false

	move = _pick(_moves.keys(), _leap_wait <= 0.0)

	if move == &"":
		return false

	_chain = 0
	_is_rushing = false
	_begin(move)

	return true


## Larga o golpe no meio (atordoado, morto, caça perdida).
func drop() -> void:
	if not is_busy():
		return

	_move = {}
	_feet.release()
	_creature._windup = 0.0
	# De um descanso cortado não fica devendo o resto.
	_creature._recover = 0.0 if is_rested else _creature._recover
	is_rested = false
	_ribbons.cut(false, _name)
	ArtBody.settle(_creature._body)


## Trocou de presa: o que sabia do herói não vale para ela.
func forget_prey() -> void:
	_combat = null


func act(delta: float) -> void:
	var step: float = delta * _pace

	if _clock >= _hold_at and _hold_left > 0.0:
		_hold_left -= delta
		step = 0.0
		ArtBody.hold(_creature._body, _hold_left > 0.0)

	_clock += step

	# A pausa do acerto (HitFreeze) solta o corpo um quadro depois do relógio: num clipe de quatro
	# acertos, o clarão do terceiro abria com a lâmina ainda atrás.
	if _is_at_contact:
		_is_at_contact = false
		ArtBody.show_at(_creature._body, _name, _move, _clock)

	if _move.has("roams"):
		_roam(delta)
	else:
		_track(delta)
		_walk(step)
		_feet.follow(delta, seconds_to_strike())

	ArtBody.shape(_creature._body, _move, _clock, _side)
	_draw_cut()

	while _done < _strikes().size() and _clock >= _strikes()[_done].x:
		_land(_strikes()[_done])

		# O herói segurou na hora e ele cambaleou: o golpe foi largado no meio.
		if not is_busy():
			return

	if _done >= _strikes().size() and _clock >= _last_second() + _move.get("carry", CARRY):
		if _links():
			return

		if _may_rest():
			rest(_book["ends"])

	_show_times()

	if _clock >= _end():
		_finish()


## Com o que ele dá o acerto de número index (a chave with do golpe); sem dizer, com a arma.
func iron_of(index: int) -> StringName:
	var ways: Array = _move.get("with", [ArmorIron.MAIN])

	return ways[mini(index, ways.size() - 1)]


## Larga-se em move, um descanso do livro, que não liga a golpe nenhum.
func rest(move: StringName) -> void:
	_begin(move)
	_has_linked = true
	is_rested = true
	_lately.pop_front()


## Quanto falta para o próximo acerto, em segundos de verdade; INF sem nenhum a caminho.
func seconds_to_strike() -> float:
	return (_strikes()[_done].x - _clock) / _pace if is_striking() else INF


func _begin(move: StringName) -> void:
	var is_linked: bool = _chain > 0
	var strikes: Array

	if not is_busy() and not _moves[move].has("roams"):
		_feet.plant()

	_move = _moves[move]
	_name = move
	_lately.push_front(move)
	_lately.resize(mini(_lately.size(), LATELY))
	_chain += 1
	is_rested = false
	_clock = _move.get("link" if is_linked else "from", _move.get("from", 0.0))
	_pace = (
		_move.get("pace", 1.0)
		* (_book.get("rush", 1.0) if _is_rushing else 1.0)
		* _creature._random.randf_range(1.0 - PACE_SPREAD, 1.0 + PACE_SPREAD)
	)
	_clip_pace = _pace
	_done = 0
	_is_at_contact = false
	_has_linked = false
	_steps.restart()

	if _move.has("aside"):
		_side = -1.0 if _creature._random.randf() < 0.5 else 1.0

	strikes = _strikes()
	_hold_left = 0.0
	_hold_at = INF

	if _move.get("holds", false) and _creature._random.randf() < HOLD_CHANCE:
		_hold_left = _creature._random.randf_range(HOLD_SECONDS.x, HOLD_SECONDS.y)
		_hold_at = strikes[0].x - HOLD_AHEAD * _pace

	ArtBody.begin(_creature._body, move, _move, _clock, _pace, is_linked)
	_show_times()

	if not strikes.is_empty():
		_creature._voice.sound(CreatureVoice.Phase.WINDUP)


func _land(strike: Vector4) -> void:
	_done += 1
	_is_at_contact = true
	struck_at = _creature._seconds
	ArtBody.show_at(_creature._body, _name, _move, strike.x, true)
	ArtStrike.land(_creature, _move, strike, _done, _book.get("power", 1.0) * share)

	if not is_busy():
		return

	_rush(true)
	ArtBody.struck(_creature._body, _move, _done, _clock, _pace)


## O risco no ar do acerto que está passando, do que bate nele: a arma, o pé.
func _draw_cut() -> void:
	var strikes: Array = [] if _move.has("shoots") else _strikes()
	var passing: int = strikes.find_custom(
		func(strike: Vector4) -> bool: return _clock <= strike.x + BlowRibbons.SPAN.y
	)
	var is_cutting: bool = passing >= 0 and _clock >= strikes[passing].x - BlowRibbons.SPAN.x

	_ribbons.cut(is_cutting, _name, iron_of(maxi(passing, 0)))


## Do primeiro acerto ao último a cadeia corre mais (rush, no livro): o golpe seguinte chega antes
## do que o herói consegue dar no meio dela. Acabada, a volta à guarda é no passo de sempre.
func _rush(is_on: bool) -> void:
	var rush: float = _book.get("rush", 1.0)

	if rush == 1.0 or is_on == _is_rushing:
		return

	_is_rushing = is_on
	_pace *= rush if is_on else 1.0 / rush
	ArtBody.hurry(_creature._body, _pace / _clip_pace)


## O golpe ligado sai na hora, se a cadeia segue e algum alcança.
func _links() -> bool:
	var next: StringName = &""

	if _has_linked:
		return false

	_has_linked = true

	if (
		_chain < mini(_move.get("chain", _book.get("chain", 1)), longest)
		and _creature._random.randf() < _book.get("go_on", GO_ON)
	):
		next = _pick(_move.get("then", []), true)

	if next == &"":
		_creature._is_closing = false
		_rush(false)

		return false

	_begin(next)

	return true


## A cadeia acabou com o herói perto: a vez é dele, e quem tem um descanso no livro o mostra.
func _may_rest() -> bool:
	return (
		_book.has("ends")
		and _name != _book["ends"]
		and _clock >= minf(_last_second() + ENDS_AFTER, _end())
		and _creature._distance_to_prey() < ENDS_WITHIN
	)


func _finish() -> void:
	var base: float = _book.get("rest", CreatureStats.COOLDOWN_BY_SPECIES[_creature.species])
	var spread: float = Creature.COOLDOWN_SPREAD

	_move = {}
	_feet.release()
	_creature._windup = 0.0
	_creature._recover = 0.0
	_creature._is_closing = false
	_creature._cooldown = (
		base * patience * _creature._random.randf_range(1.0 - spread, 1.0 + spread)
	)
	_ribbons.cut(false, _name)
	_creature._strafe_side = -1.0 if _creature._random.randf() < 0.5 else 1.0
	_leap_wait = _creature._random.randf() * LEAP_PATIENCE
	ArtBody.settle(_creature._body)


func _strikes() -> Array:
	return _move.get("strikes", [])


func _last_second() -> float:
	return _strikes()[-1].x if not _strikes().is_empty() else _move["recover"]


func _end() -> float:
	return (_strikes()[-1].x if not _strikes().is_empty() else 0.0) + _move["recover"]


func _show_times() -> void:
	var left: float = seconds_to_strike()

	_creature._windup = maxf(left, 0.001) if left < INF else 0.0
	_creature._recover = maxf(_end() - _clock, 0.0) / _pace if left == INF else 0.0


## Vira com o herói até pouco antes do acerto; o golpe em volta inteira não precisa.
func _track(delta: float) -> void:
	if is_striking() and seconds_to_strike() > _move.get("commit", COMMIT_SECONDS):
		_creature._face(
			_creature._flat(_creature.prey.global_position - _creature.global_position), delta
		)


## No golpe que sai andando quem leva o corpo é a tática, e o tronco é que procura o herói.
func _roam(delta: float) -> void:
	var arms: ArmorArms = ArmorArms.of(_creature._body)

	_creature.tactics.roam(delta, _creature)

	if arms != null:
		arms.seek(_creature, _move.get("prey_at", 0.0), delta)


## Os avanços e recuos do golpe; água e cerca seguram o bicho como no passo.
func _walk(step: float) -> void:
	var before: Vector3 = _creature.global_position
	var after: Vector3

	_steps.advance(_creature, null, _move, _clock, step, _creature._distance_to_prey())
	_go_aside(step)
	after = _creature.global_position

	if after == before:
		return

	if _creature.is_water.is_valid() and _creature.is_water.call(after.x, after.z):
		_creature.global_position = before


## O golpe que sai de lado (aside), sem deixar de encarar o herói.
func _go_aside(step: float) -> void:
	var way: Vector3 = _move.get("aside", Vector3.ZERO)
	var part: float = clampf(_clock, way.x, way.y) - clampf(_clock - step, way.x, way.y)

	if part <= 0.0:
		return

	_creature.global_position += CreatureShape.slide_past_walls(
		_creature, _creature.global_basis.x * _side * way.z * part / (way.y - way.x)
	)


## O próximo golpe entre names, pelo peso e pelo que o herói faz; is_leaping deixa os que fecham
## distância de longe entrarem.
func _pick(names: Array, is_leaping: bool) -> StringName:
	var weights: PackedFloat32Array = PackedFloat32Array()
	var choices: Array = []
	var distance: float = _creature._distance_to_prey() / _creature.size

	for move: StringName in names:
		var reach: Vector2 = _moves[move]["range"]
		var is_far: bool = reach.x >= ArtBook.FAR and not is_leaping

		# O tiro comprido vai até onde o posto dela alcança.
		if reach.y >= CreatureArcher.ARROW_RANGE:
			reach.y = ArmorPost.reach_of(_creature, reach.y)

		if distance < reach.x or distance > reach.y or is_far or not _can(_moves[move]):
			continue

		choices.append(move)
		weights.append(_weight_of(move))

	if choices.size() > 1 and choices.has(_name):
		weights[choices.find(_name)] = 0.0

	return choices[_creature._random.rand_weighted(weights)] if not choices.is_empty() else &""


## Quem atira precisa ver; o que só a tática pede (asked) não abre cadeia por sorteio.
func _can(move: Dictionary) -> bool:
	if move.get("asked", false) and not is_busy():
		return false

	return not move.has("shoots") or _creature.tactics == null or ArmorTactics.sees(_creature)


func _weight_of(move: StringName) -> float:
	var info: Dictionary = _moves[move]
	var weight: float = info.get("weight", 1.0) * STALE ** _lately.count(move)
	var way: Vector3 = _creature._flat(_creature.prey.global_position - _creature.global_position)
	var is_behind: bool = _creature.global_basis.z.angle_to(way) > deg_to_rad(BEHIND)

	if _combat == null:
		_combat = _creature.prey.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if is_behind and info.get("rounds", false):
		weight *= ANSWER

	if _combat != null and _combat.fighter.is_blocking() and info.get("breaks", false):
		weight *= ANSWER

	if _combat != null and _combat.dodge.is_rolling() and info.get("chases", false):
		weight *= ANSWER

	return weight
