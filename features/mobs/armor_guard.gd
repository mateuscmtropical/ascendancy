class_name ArmorGuard
extends RefCounted
## O aço da armadura viva diante do golpe de mão do herói (itens 35 e 38 do dono, 01/01: "3 golpes
## e morrem" e "estou conseguindo atacar no meio dos combos; deveria dar tempo de esquivar, mas não
## de atacar"). A luta com ela tem três tempos:
## - no meio da cadeia dela, do aviso do primeiro golpe ao último acerto, o ferro em movimento
##   desvia o golpe do herói: quase nada passa e a espada dele volta. É a hora de esquivar. O da
##   assassina só desvia do primeiro acerto em diante: dá para pegá-la entrando (item 46);
## - depois do último acerto, por open segundos, nada a protege, e ela anda em volta dele sem
##   atacar: é a hora de bater;
## - no resto, o guerreiro anda atrás do escudo erguido, que cobre a frente dele. Cada golpe que ele
##   segura gasta a guarda pelo que pesa; gasta toda, ela quebra, o escudo voa de lado e ele fica
##   aberto.
## O escudo de antes só segurava golpe de até 100 de dano: no nível 7 o do herói já passava disso e
## não havia escudo nenhum. Magia passa por cima de tudo. A assassina não tem escudo: fora da cadeia
## o golpe dele entra inteiro. Referências: os cavaleiros de Lothric (Dark Souls 3) e a postura de
## Sekiro. Números do Claude, o dono não escolheu.

## Um golpe do herói chegou a ela em point, e o que o segurou (ArmorWard).
signal met(hold: Hold, point: Vector3)
signal broke

enum Hold { NONE, STEEL, SHIELD }

## A parte do golpe que passa, e a do golpe forte (HEAVY_FROM).
const SHARES: Dictionary[Hold, Vector2] = {
	Hold.NONE: Vector2.ONE,
	Hold.STEEL: Vector2(0.06, 0.25),
	Hold.SHIELD: Vector2(0.2, 0.45),
}
## Até que ângulo da frente (cosseno) cada um cobre: no meio da cadeia só as costas ficam de fora.
const COVERS: Dictionary[Hold, float] = {Hold.STEEL: -0.6, Hold.SHIELD: 0.34}
## O golpe forte de mão, sem contar nível nem força (Impact.energy): o segurado e o de arma pesada.
const HEAVY_FROM: float = CreatureBlows.GUARD_MAX_ENERGY
## A guarda se mede em golpes leves do herói que começa (J); o forte gasta isto a mais do que pesa.
const LIGHT: float = 60.0
const HEAVY_WEARS: float = 1.5
## Sem apanhar por isto, ela se refaz inteira.
const REFILL_SECONDS: float = 3.5
## Quebrada, ele recua isto (m) aos tropeços e fica aberto por este tempo, de joelho.
const BROKEN_SECONDS: float = 1.7
const THROWN: float = 0.7
## Defender na hora o golpe dela (TimelyDefence) tira esta parte da guarda; o fogo do escudo o
## mostra a esta altura (m).
const RATTLE: float = 0.5
const CHEST: float = 1.3
## Tantos golpes no escudo em seguida, e ela responde com ele (nerve, ArmorRank).
const KNOCKS: int = 2
const KNOCK_CHAIN_SECONDS: float = 1.4
const REPLY: StringName = &"rim_punch"
## De uma armadura sem grau: quantos golpes leves a guarda aguenta, quanto ela fica aberta depois da
## cadeia e a chance de responder.
const PLAIN: Vector3 = Vector3(2.5, 2.0, 0.3)
## A assassina, sem escudo, fica aberta esta parte do tempo do grau.
const NIMBLE: float = 0.7

var has_shield: bool = false
var endures: float = PLAIN.x * LIGHT
var open: float = PLAIN.y
var nerve: float = PLAIN.z

var _creature: Creature
var _left: float = PLAIN.x * LIGHT
var _hurt_at: float = -INF
var _knocks: int = 0
var _knocked_at: float = -INF
## O golpe que já foi julgado: os trechos de um corte (Impact.whole) têm a mesma sorte.
var _blow: Impact
var _hold: Hold = Hold.NONE


static func of(creature: Creature, is_shielded: bool) -> ArmorGuard:
	var guard: ArmorGuard = ArmorGuard.new()
	var rank: ArmorRank = ArmorRank.held_by(creature)

	guard._creature = creature
	guard.has_shield = is_shielded

	if rank != null:
		guard.endures = rank.guard * LIGHT
		guard.open = rank.open * (1.0 if is_shielded else NIMBLE)
		guard.nerve = rank.nerve

	guard._left = guard.endures

	return guard


## A guarda de creature; null para quem não luta com aço na mão.
static func held_by(creature: Creature) -> ArmorGuard:
	return creature.tactics.guard if creature.tactics != null else null


## Magia e golpes nas costas ainda ferem, mas não interrompem a cadeia de aço.
## A defesa na hora tem seu próprio caminho (TimelyDefence).
static func keeps_turn(creature: Creature) -> bool:
	return held_by(creature) != null and creature._artist.holds_turn()


## O que segura este golpe de mão agora.
func hold_of(impact: Impact) -> Hold:
	var blow: Impact = impact.whole if impact.whole != null else impact

	if blow != _blow:
		_blow = blow
		_hold = _judge(impact)

	return _hold


func share_of(impact: Impact) -> float:
	var shares: Vector2 = SHARES[hold_of(impact)]

	return shares.y if impact.energy > HEAVY_FROM else shares.x


## O escudo está erguido: acordada, entre uma cadeia e outra e passada a abertura da última.
func is_raised() -> bool:
	return (
		has_shield
		and _creature.mood() in [Creature.Mood.NOTICE, Creature.Mood.HUNT]
		and not _creature._artist.is_busy()
		and not _creature.is_stunned()
		and not is_open()
	)


## A cadeia dela acabou de acabar: nada a protege.
func is_open() -> bool:
	return (
		not _creature._artist.holds_turn()
		and _creature._seconds - _creature._artist.struck_at < open
	)


## De 0 (a quebrar) a 1 (inteira).
func left() -> float:
	return 1.0 if _is_rested() else _left / endures


## Um golpe novo chegou a ela em point; striker, quem o deu.
func take(impact: Impact, striker: Node, point: Vector3) -> void:
	if _hold != Hold.SHIELD:
		met.emit(_hold, point)

		return

	_wear(_weight_of(impact, striker), point)

	if not _creature.is_stunned():
		_reply()


## O herói defendeu na hora o golpe dela.
func rattle() -> void:
	_wear(
		endures * RATTLE, _creature.global_position + Vector3.UP * CHEST + _creature.global_basis.z
	)


func _judge(impact: Impact) -> Hold:
	var hold: Hold = Hold.NONE

	if impact.is_spell or _creature.is_stunned():
		return Hold.NONE

	# A que espera a vez (HallGuards) não se deixa surpreender: o golpe dado antes da hora bate no
	# aço, de qualquer lado, e a acorda.
	if _creature.tactics.is_waiting:
		return Hold.STEEL

	if _creature._artist.holds_turn() and (has_shield or _creature._artist.is_engaged()):
		hold = Hold.STEEL
	elif is_raised():
		hold = Hold.SHIELD

	if -impact.direction.dot(_creature.global_basis.z) < COVERS.get(hold, INF):
		return Hold.NONE

	return hold


## O nível do herói não conta: a vida dela já acompanha o dele (ArmorRank.settle_on). A força, sim.
static func _weight_of(impact: Impact, striker: Node) -> float:
	var combat: PlayerCombat = (
		striker.get_node_or_null(^"PlayerCombat") as PlayerCombat if striker != null else null
	)
	var strength: float = (
		combat.attributes.damage_scale(HeroAttributes.Stat.STRENGTH) if combat != null else 1.0
	)

	return impact.energy * strength * (HEAVY_WEARS if impact.energy > HEAVY_FROM else 1.0)


func _is_rested() -> bool:
	return _creature._seconds - _hurt_at > REFILL_SECONDS


func _wear(weight: float, point: Vector3) -> void:
	_left = maxf((endures if _is_rested() else _left) - weight, 0.0)
	_hurt_at = _creature._seconds
	met.emit(Hold.SHIELD, point)

	if _left <= 0.0:
		_break()


func _break() -> void:
	_left = endures
	_knocks = 0
	_creature._artist.drop()
	_creature._is_closing = false
	_creature._stun = BROKEN_SECONDS
	_creature._stun_guard = BROKEN_SECONDS + Creature.STUN_GUARD_SECONDS
	_creature._body.stagger()
	_creature.global_position += _creature._body.slid(
		CreatureShape.slide_past_walls(_creature, -_creature.global_basis.z * THROWN)
	)
	broke.emit()


## Quem martela o escudo leva com ele.
func _reply() -> void:
	var now: float = _creature._seconds
	var artist: CreatureArtist = _creature._artist

	_knocks = _knocks + 1 if now - _knocked_at < KNOCK_CHAIN_SECONDS else 1
	_knocked_at = now

	if _knocks < KNOCKS or artist.is_busy() or not artist.knows(REPLY):
		return

	_knocks = 0

	if _creature._random.randf() < nerve:
		artist.answer(REPLY)
