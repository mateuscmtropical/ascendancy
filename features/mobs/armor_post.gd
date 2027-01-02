class_name ArmorPost
extends RefCounted
## O posto da armadura viva num salão de dois pisos (a galeria da masmorra fechada). Dali a arqueira
## do patamar acerta quase o salão inteiro; quem sai do alcance dela, ou se esconde, por
## WAITS_SECONDS a faz largar o posto e descer pela escada, e ela só volta a ele quando a caça
## acaba. Antes ela corria até a beira e ficava parada ali (item 40 do dono, 01/01: "não atacam se
## ficar aqui, e não conseguem descer"). Todas as classes vão pela escada até quem está no outro
## piso, em vez de andar contra a parede dele.

## Quanto espera no posto por quem ela não alcança (s).
const WAITS_SECONDS: float = 1.8

## De até onde ela atira reto, se de mais longe que o livro (ArmorShotArts); 0, o de lá.
var reach: float = 0.0

## (de onde, até onde) -> o próximo ponto do caminho, no mundo (KeepHalls.way_at).
var _path: Callable
## O chão do posto e o que ela ganha ao largá-lo.
var _ground: Rect2
var _beyond: Rect2
var _waited: float = 0.0
var _hidden_at: Vector3
var _nearest: float = INF


static func of(path: Callable, ground: Rect2, beyond: Rect2) -> ArmorPost:
	var post: ArmorPost = ArmorPost.new()

	post._path = path
	post._ground = ground
	post._beyond = beyond

	return post


static func held_by(creature: Creature) -> ArmorPost:
	return creature.tactics.post if creature.tactics != null else null


## De onde ela está a goal, no plano: direto ou, se o piso de lá é outro, pela escada.
static func way_to(creature: Creature, goal: Vector3) -> Vector3:
	var post: ArmorPost = held_by(creature)

	if post != null and post._path.is_valid():
		goal = post._path.call(creature.global_position, goal)

	return creature._flat(goal - creature.global_position)


## O herói está no outro piso do salão dela.
static func is_on_other_floor(creature: Creature) -> bool:
	var rise: float = creature.prey.global_position.y - creature.global_position.y

	return held_by(creature) != null and absf(rise) > ArmorTactics.STOREY


static func reach_of(creature: Creature, usual: float) -> float:
	var post: ArmorPost = held_by(creature)

	return usual if post == null else maxf(usual, post.reach)


## Conta o tempo em que ela não o alcança; esgotado, o salão inteiro é dela.
func wait(delta: float, creature: Creature, is_out_of_reach: bool) -> void:
	_waited = _waited + delta if is_out_of_reach else 0.0

	if _waited > WAITS_SECONDS:
		creature.pen = _beyond


## A descida até a cobertura pode demorar mais que a memória da arqueira. Ela ganha tempo
## só a cada metro novo vencido até onde o perdeu, nunca indo e voltando no mesmo lugar.
func advances(creature: Creature) -> bool:
	var spot := creature.prey.global_position

	if not _beyond.has_point(Vector2(spot.x, spot.z)):
		return false

	if _nearest == INF:
		_hidden_at = spot
		_nearest = creature._flat(_hidden_at - creature.global_position).length()
		return false

	var distance := creature._flat(_hidden_at - creature.global_position).length()

	if distance > _nearest - 1.0:
		return false

	_nearest = distance

	return true


func end_search() -> void:
	_nearest = INF


func take_up(creature: Creature) -> void:
	end_search()
	_waited = 0.0
	creature.pen = _ground
