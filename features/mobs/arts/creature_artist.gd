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
## Depois do impacto, volta ao passo sem adiantar o fim da abertura.
const FOLLOW_THROUGH: float = 0.44
## Quem acabou uma cadeia espera até isto para voltar a fechar distância de longe com um golpe.
const LEAP_PATIENCE: float = 1.8
const WAITS_LESS: float = 2.4
## Do último acerto da cadeia até ela sair de perto com o golpe ending, se ainda está a menos de
## ENDS_NEAR (m) dele: de mais longe o salto parecia fuga.
const ENDS_AFTER: float = 0.34
const ENDS_NEAR: float = 2.3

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
## Com o que ela sai de perto dele, acabada a cadeia (a assassina que reveza, ArmorStalk); vazio, só
## volta à guarda.
var ending: StringName = &""

var _creature: Creature
var _book: Dictionary
var _moves: Dictionary
var _move: Dictionary = {}
var _name: StringName = &""
## Os últimos golpes (ArtChoice.LATELY), do mais novo ao mais velho.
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
var _is_circling: bool = false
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

	move = ArtChoice.of(self, _moves.keys(), _leap_wait <= 0.0)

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

	if _is_circling:
		_creature._strafe(
			_creature._flat(_creature.prey.global_position - _creature.global_position), delta
		)
	elif _move.has("roams"):
		_roam(delta)
	else:
		_track(delta)
		_walk(step)
		_feet.follow(delta, seconds_to_strike())

	if not _is_circling:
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

		if _may_leave():
			_leave()
		elif not _is_circling and _can_circle():
			_is_circling = true
			_feet.release()
			ArtBody.settle(_creature._body)

	_show_times()

	if _clock >= _end():
		_finish()


## Com o que ele dá o acerto de número index (a chave with do golpe); sem dizer, com a arma.
func iron_of(index: int) -> StringName:
	var ways: Array = _move.get("with", [ArmorIron.MAIN])

	return ways[mini(index, ways.size() - 1)]


## A vez é dela: entra já, do golpe que alcançar, sem esperar para fechar distância de longe.
func be_eager() -> void:
	_leap_wait = 0.0
	opens_from = INF


## Quanto falta para o próximo acerto, em segundos de verdade; INF sem nenhum a caminho.
func seconds_to_strike() -> float:
	return (_strikes()[_done].x - _clock) / _pace if is_striking() else INF


## Daqui a quantos segundos cai cada acerto do golpe de agora; o que acabou de cair também conta, e
## é negativo.
func landings() -> Array:
	var left: Array = _strikes().slice(maxi(_done - 1, 0))

	return left.map(func(strike: Vector4) -> float: return _seconds_to(strike.x))


## Depois do primeiro acerto a cadeia aperta (rush).
func _seconds_to(second: float) -> float:
	var first: float = _strikes()[0].x
	var rush: float = 1.0 if _is_rushing else _book.get("rush", 1.0)
	var slow: float = minf(second, first) - minf(_clock, first)
	var fast: float = maxf(second, first) - maxf(_clock, first)

	return slow / _pace + fast / (_pace * rush) + maxf(_hold_left, 0.0)


## Já deu o primeiro golpe desta cadeia.
func is_engaged() -> bool:
	return is_busy() and (_done > 0 or _chain > 1)


func _begin(move: StringName) -> void:
	var is_linked: bool = _chain > 0
	var strikes: Array

	if not is_busy() and not _moves[move].has("roams"):
		_feet.plant()

	_move = _moves[move]
	_name = move
	_lately.push_front(move)
	_lately.resize(mini(_lately.size(), ArtChoice.LATELY))
	_chain += 1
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
	_is_circling = false
	_steps.restart()

	if _move.has("aside"):
		_side = -1.0 if _creature._random.randf() < 0.5 else 1.0

	strikes = _strikes()
	_hold_left = 0.0
	_hold_left = _seconds_held(strikes)
	_hold_at = strikes[0].x - HOLD_AHEAD * _pace if _hold_left > 0.0 else INF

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
		next = ArtChoice.of(self, _move.get("then", []), true)

	if next == &"":
		_creature._is_closing = false
		_rush(false)

		return false

	_begin(next)

	return true


## Quanto a arma espera no alto antes do primeiro acerto: às vezes por gosto (holds), e na caça em
## conjunto para não bater junto com outra (ArmorBand).
func _seconds_held(strikes: Array) -> float:
	var wait: float = 0.0

	if strikes.is_empty():
		return wait

	if ArmorGuard.held_by(_creature) != null:
		wait = ArmorBand.wait_for(_creature, landings())

	if _move.get("holds", false) and _creature._random.randf() < HOLD_CHANCE:
		wait = maxf(wait, _creature._random.randf_range(HOLD_SECONDS.x, HOLD_SECONDS.y))

	return wait


## Acabou a cadeia e ainda está diante dele: sai daqui a pouco.
func is_yet_to_leave() -> bool:
	return (
		_moves.has(ending)
		and _name != ending
		and is_busy()
		and _has_linked
		and _creature._distance_to_prey() < ENDS_NEAR
	)


## As armaduras já têm a saída de guarda própria. Respeita também o fim do salto ou avanço.
func _can_circle() -> bool:
	if _done == 0 or _creature.species == Creature.Species.LIVING_ARMOR:
		return false
	var steps: Array = _move.get("steps", [])
	return _clock >= _last_second() + FOLLOW_THROUGH and (steps.is_empty() or _clock >= steps[-1].y)


func _may_leave() -> bool:
	return is_yet_to_leave() and _clock >= minf(_last_second() + ENDS_AFTER, _end())


## Sai de perto dele sem segurar a vez nem ligar golpe.
func _leave() -> void:
	_begin(ending)
	_has_linked = true
	_lately.pop_front()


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
