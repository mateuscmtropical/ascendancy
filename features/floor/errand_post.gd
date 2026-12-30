class_name ErrandPost
extends Node3D
## Um posto que tira um bicho do bando para um serviço enquanto os outros lutam: o tambor da
## cidadela (WarDrum), a rampa dos barris da torre (BarrelChute). Quem apanha larga o serviço, e por
## um tempo ninguém tenta de novo. Só o que se vê e se ouve avisa: não há texto.

signal silenced

## O herói longe assim, tudo volta ao começo (CreatureRings.SLEEP_DISTANCE).
const FORGET: float = 150.0
const LOOK_SECONDS: float = 0.25
## Quão perto de stand ele para.
const REACH: float = 0.3

var prey: Node3D
## O chão do lugar, como nos cercados: (x, z) -> altura no mundo.
var ground: Callable
## Onde o bicho trabalha, no mundo, e o chão de onde ele não sai.
var stand: Vector3
var area: Rect2
## Quem está no serviço; null, ninguém.
var worker: Creature
## Depois de largado, ninguém tenta de novo antes disto.
var hush_seconds: float = 9.0

var _row: Dictionary
var _hush: float = 0.0
var _look: float = 0.0
var _health: float = 0.0


## O lugar só tem posição no mundo depois de montado: as contas são feitas ao entrar nele.
func _ready() -> void:
	stand = _on_floor(_flat_corner() + _row["stand"])
	area = Rect2(_row["area"].position + _flat_corner(), _row["area"].size)
	add_to_group(Destruction.RESTORABLE_GROUP)


func _physics_process(delta: float) -> void:
	_hush = maxf(_hush - delta, 0.0)

	if worker != null:
		if _is_over():
			_hush = hush_seconds
			_let_go()
			silenced.emit()

		return

	_look -= delta

	if _look > 0.0 or not is_instance_valid(prey):
		return

	_look = LOOK_SECONDS

	if global_position.distance_to(prey.global_position) > FORGET:
		restore()
	elif _hush <= 0.0 and _is_wanted():
		_send_one()


## Tudo como antes de o herói chegar.
func restore() -> void:
	_let_go()
	_hush = 0.0


## O herói está onde o serviço vale a pena.
func _is_wanted() -> bool:
	return false


## creature pode largar o que faz e vir.
func _can_go(_creature: Creature) -> bool:
	return false


## O passo do bicho já no lugar.
func _work(_delta: float) -> void:
	pass


## Quem trabalha morreu ou apanhou, ou o herói caiu.
func _is_over() -> bool:
	return (
		not is_instance_valid(worker)
		or worker.vitals.is_dead()
		or worker.vitals.value(Vitals.Pool.HEALTH) < _health
		or PlayerCombat.is_fallen(prey)
	)


## O bicho livre mais perto do posto.
func _send_one() -> void:
	var nearest: Creature = null
	var least: float = INF

	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var creature: Creature = node as Creature

		if creature == null or creature.vitals.is_dead() or creature.is_winding_up():
			continue

		var spot: Vector3 = creature.global_position
		var distance: float = spot.distance_to(stand)

		if distance < least and area.has_point(Vector2(spot.x, spot.z)) and _can_go(creature):
			nearest = creature
			least = distance

	if nearest != null:
		_send(nearest)


func _send(creature: Creature) -> void:
	worker = creature
	_health = creature.vitals.value(Vitals.Pool.HEALTH)
	creature.go_on_errand(_go_and_work)


func _let_go() -> void:
	if is_instance_valid(worker):
		worker.end_errand()

	worker = null


## O passo de quem foi mandado (Creature.Mood.ERRAND).
func _go_and_work(delta: float) -> void:
	var way: Vector3 = worker._flat(stand - worker.global_position)

	PlayerCombat.feel_hunted(prey, worker)

	if way.length() > REACH:
		worker._move_along(way, CreatureStats.SPEED_BY_SPECIES[worker.species].y, delta)
	else:
		_work(delta)


func _flat_corner() -> Vector2:
	var corner: Vector3 = (get_parent() as Node3D).global_position

	return Vector2(corner.x, corner.z)


## No terreiro, fora da caverna, o chão é o do lugar (0).
func _on_floor(spot: Vector2) -> Vector3:
	var height: float = ground.call(spot.x, spot.y)

	return Vector3(
		spot.x, (get_parent() as Node3D).global_position.y if is_nan(height) else height, spot.y
	)
