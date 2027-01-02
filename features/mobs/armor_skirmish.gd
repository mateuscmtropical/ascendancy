class_name ArmorSkirmish
extends RefCounted
## O passo de quem luta de longe (arqueira e maga, ArmorTactics) entre um tiro e outro: de lado em
## volta do herói, mirando nele, trocando de rumo e de distância; nunca plantada. Antes ficavam
## paradas 59% do tempo, até 4 s seguidos (o dono, 31/12: "a movimentação está bem travada"). De
## quem chega perto elas viram as costas e correm (a maga, ArmorTactics.MAGE_KEEP). Referências,
## para o ritmo: os hilichurls de besta e os magos de Genshin Impact. Números do Claude.

## A que distância do herói cada uma se mantém (m), a que velocidade anda de lado e quanto dura um
## rumo antes do próximo.
const KEEP: Dictionary[String, Vector2] = {
	ArmorTactics.ARCHER: Vector2(8.0, 14.0),
	ArmorTactics.MAGE: Vector2(10.0, 13.5),
}
const STRAFE_SPEED: Dictionary[String, float] = {ArmorTactics.ARCHER: 2.2, ArmorTactics.MAGE: 1.8}
const LEG_SECONDS: Vector2 = Vector2(0.7, 1.7)
## Mais longe que isto, ou sem o ver, ela corre até ele.
const REACH: Dictionary[String, float] = {ArmorTactics.ARCHER: 24.0, ArmorTactics.MAGE: 19.0}
const RUN_SPEED: float = 4.2
## Quem foge correndo de perto: de que distância, por quanto tempo e a que velocidade.
const FLEES_FROM: Dictionary[String, float] = {ArmorTactics.ARCHER: 5.5}
const FLEE_SECONDS: Vector2 = Vector2(0.7, 1.3)
const FLEE_SPEED: float = 5.0
## Os rumos que ela mede antes de fugir (rad, a partir do oposto ao herói), até onde olha e de
## quanto em quanto tempo escolhe de novo.
const WAYS_OUT: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]
const LOOKS_AHEAD: float = 8.0
const LOOKS_EVERY: float = 0.3
const LOOK_HEIGHT: float = 1.0
## Depois de fugir, não foge de novo antes disto: ali ela briga ou atira.
const FLEE_AGAIN: float = 1.6
## Atirando na fuga, ela corre ainda isto (s) depois de soltar; e a menos disto (rad) do rumo ela já
## está de costas para ele.
const STILL_FLEEING: float = 0.25
const TURNED_AWAY: float = 0.6
## Quantos segundos ela corre dele ao todo, e quanto disso volta por segundo andando de lado. Gasto,
## a maga para de fugir e o encara (faces_him): antes o herói, preso e atrasado pelos orbes dela,
## dava voltas no salão por mais de um minuto sem a alcançar.
const RUNS: float = 4.5
const RUNS_BACK: float = 0.6
## Por quanto tempo, e a que passo (m/s): anda de lado em volta dele, de cajado na mão e de olhos
## nele, sem conjurar nem correr. É a hora de ele a alcançar (item 44 do dono, 01/01: nada de
## cansaço, "o boss para e se movimenta").
const FACES_SECONDS: float = 2.8
const FACES_SPEED: float = 1.3

var _role: String
var _side: float = 1.0
var _range: float = 0.0
var _leg_left: float = 0.0
var _flee_left: float = 0.0
var _flee_wait: float = 0.0
var _run_left: float = RUNS
var _face_left: float = 0.0
var _look_left: float = 0.0
var _way_out: Vector3


static func of_role(role: String) -> ArmorSkirmish:
	var skirmish: ArmorSkirmish = ArmorSkirmish.new()

	skirmish._role = role

	return skirmish


## A caça da arqueira: atira assim que pode, e no resto do tempo não para.
func hunt(delta: float, creature: Creature) -> void:
	if _flee_left <= 0.0 and shoots(delta, creature):
		return

	move(delta, creature)


## Abre um tiro, se está pronta e é a vez dela no grupo (ArmorBand).
static func shoots(delta: float, creature: Creature) -> bool:
	return (
		creature._cooldown <= 0.0
		and ArmorBand.of(creature).lets_shoot(creature)
		and creature._artist.opens(delta)
	)


## O passo deste instante, sem atirar.
func move(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var distance: float = to_prey.length()
	var is_out_of_reach: bool = (
		distance > ArmorPost.reach_of(creature, REACH[_role]) or not ArmorTactics.sees(creature)
	)

	_flee_wait -= delta

	if creature.tactics.post != null:
		creature.tactics.post.wait(delta, creature, is_out_of_reach)

	# Com uma estátua entre os dois, recuar aqui a fazia ir e voltar sem nunca a contornar.
	if (
		not is_out_of_reach
		and _flee_left <= 0.0
		and _flee_wait <= 0.0
		and distance < FLEES_FROM.get(_role, 0.0)
	):
		flee(creature, creature._random.randf_range(FLEE_SECONDS.x, FLEE_SECONDS.y))

	if _flee_left > 0.0:
		_run_off(delta, creature, -to_prey)
	elif is_out_of_reach:
		creature._move_along(
			ArmorPost.way_to(creature, creature.prey.global_position), RUN_SPEED, delta
		)
	else:
		_strafe(delta, creature, to_prey)


func is_fleeing() -> bool:
	return _flee_left > 0.0


## Correu dele tudo o que corria: agora o encara. Falso, ainda foge ou já acabou. O golpe que a
## atordoa no meio não a livra do resto.
func faces_him(delta: float, creature: Creature) -> bool:
	if _run_left <= 0.0 and _face_left <= 0.0:
		_face_left = FACES_SECONDS
		_flee_left = 0.0

	if _face_left <= 0.0:
		return false

	_face_left -= delta
	ArmorBand.go_round(creature, INF, FACES_SPEED, delta)

	if _face_left <= 0.0:
		_run_left = RUNS

	return true


func is_facing_him() -> bool:
	return _face_left > 0.0


## No meio de um golpe que sai correndo ela não para nem se vira antes do fim dele.
func keep_fleeing() -> void:
	if is_fleeing():
		_flee_left = maxf(_flee_left, STILL_FLEEING)


## Por que ombro ela verá o herói ao lhe dar as costas: o esquerdo (1) ou o direito (-1).
func shoulder(creature: Creature) -> float:
	var front: Vector3 = creature.global_basis.z
	var turn: float = StrideTurn.angle_from(front, _way_out)
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)

	# Já de costas, é o lado em que ele está; virando-se, o contrário do lado para que ela vira.
	if absf(turn) < TURNED_AWAY:
		return 1.0 if StrideTurn.angle_from(front, to_prey) >= 0.0 else -1.0

	return 1.0 if turn < 0.0 else -1.0


## Vira as costas e corre para onde há mais chão, por seconds.
func flee(creature: Creature, seconds: float) -> void:
	var away: Vector3 = creature._flat(creature.global_position - creature.prey.global_position)

	_flee_left = seconds
	_flee_wait = seconds + FLEE_AGAIN
	_look_left = LOOKS_EVERY
	_way_out = _widest(creature, away.normalized())


func _run_off(delta: float, creature: Creature, away: Vector3) -> void:
	_run_left -= delta
	_flee_left -= delta
	_look_left -= delta

	if _look_left <= 0.0:
		_look_left = LOOKS_EVERY
		_way_out = _widest(creature, away.normalized())

	creature._move_along(_way_out, FLEE_SPEED, delta)


## Entre os rumos de fuga, o de mais chão livre; entre iguais, o que mais se afasta dele.
static func _widest(creature: Creature, away: Vector3) -> Vector3:
	var best: Vector3 = away
	var most: float = -1.0

	for angle in WAYS_OUT:
		var way: Vector3 = away.rotated(Vector3.UP, angle)
		var free: float = _free_along(creature, way) * (1.6 + cos(angle))

		if free > most:
			most = free
			best = way

	return best


## Quanto (m) ela anda para lá antes de parede ou beira do posto dela.
static func _free_along(creature: Creature, way: Vector3) -> float:
	var from: Vector3 = creature.global_position + Vector3.UP * LOOK_HEIGHT
	var there: Vector3 = CreatureHerd.keep_in_pen(from + way * LOOKS_AHEAD, creature.pen)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, there, CreatureShape.WALL_MASK
	)
	var wall: Dictionary = creature.get_world_3d().direct_space_state.intersect_ray(ray)

	if not wall.is_empty():
		there = wall.position

	return from.distance_to(there)


## De lado em volta dele, para dentro ou para fora da distância que ela quer agora.
func _strafe(delta: float, creature: Creature, to_prey: Vector3) -> void:
	var out: Vector3 = -to_prey.normalized()
	var way: Vector3

	_run_left = minf(_run_left + delta * RUNS_BACK, RUNS)
	_leg_left -= delta

	if _leg_left <= 0.0:
		_turn_over(creature)

	way = (
		Vector3.UP.cross(out) * _side + out * clampf((_range - to_prey.length()) * 0.5, -1.0, 1.0)
	)
	creature._is_wary = true
	creature._move_along(way, STRAFE_SPEED[_role], delta, false)
	creature._face(to_prey, delta)

	if creature.drive != null and creature.drive.is_blocked:
		_side = -_side


## Outro rumo e outra distância.
func _turn_over(creature: Creature) -> void:
	var keep: Vector2 = KEEP[_role]

	_leg_left = creature._random.randf_range(LEG_SECONDS.x, LEG_SECONDS.y)
	_range = creature._random.randf_range(keep.x, keep.y)
	_side = -_side if creature._random.randf() < 0.6 else _side
