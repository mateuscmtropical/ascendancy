class_name BarrowRaid
extends Node3D
## O ataque na estrada: de noite, com ela andando e o jogador a bordo, goblins maltrapilhos pulam na
## cauda e sobem a escada um atrás do outro. A guardiã toca o sino depressa quando vê. Um ataque
## por trecho entre paradas; quem sobrou some se o jogador desce e vai embora. São os bichos de
## sempre (Creature), com o convés no lugar do chão. Números do Claude, dono não escolheu.

## O grupo de quem subiu nela: só estes contam para a missão (QuestCatalog).
const BAND: StringName = &"stowaway"
const RAIDERS: int = 3
## Um de cada vez: é herói de primeiro andar.
const GAP_SECONDS: float = 6.0
## O jogador precisa estar a bordo, com ela no passo cheio, há este tempo.
const CALM_SECONDS: float = 14.0
const BELL_STROKES: int = 4
const LEAVE_DISTANCE: float = 45.0
## Onde pulam, no tronco dela: na cauda, atrás do pé da escada.
const CLIMB_AT: Vector3 = Vector3(0.0, 0.0, -25.0)
## Até onde andam em cima dela (x, z do tronco).
const WALK_AREA: Rect2 = Rect2(-4.6, -26.0, 9.2, 32.0)
const DECK_HOME: Vector3 = Vector3(0.0, 17.0, -2.0)

var hull: Node3D
var fair: BarrowFair
var prey: Node3D

var _raiders: Array[Creature] = []
var _to_come: int = 0
var _wait: float = 0.0
var _calm: float = 0.0
## O trecho (próxima parada) do último ataque.
var _raided_leg: int = -1


func follow(
	delta: float, moment: BarrowTimetable.Moment, pace: float, is_night: bool, is_aboard: bool
) -> void:
	var is_ready: bool = is_aboard and is_night and pace > 0.95

	if moment.halt >= 0:
		_raided_leg = -1

	_calm = _calm + delta if is_ready else 0.0

	if _calm > CALM_SECONDS and _raided_leg != moment.next_halt:
		_raided_leg = moment.next_halt
		_to_come = RAIDERS
		_wait = GAP_SECONDS
		fair.ring(BELL_STROKES)

	_send_next(delta)
	_keep_aboard(is_aboard)


func raiders() -> Array[Creature]:
	return _raiders


## O piso dela debaixo de (x, z) do mundo.
func floor_at(x: float, z: float) -> float:
	var local: Vector3 = (
		hull.global_transform.affine_inverse() * Vector3(x, hull.global_position.y + 14.0, z)
	)

	return (hull.global_transform * Vector3(local.x, BarrowHull.walk_height(local.z), local.z)).y


func _send_next(delta: float) -> void:
	var raider: Creature

	_wait -= delta

	if _to_come == 0 or _wait > 0.0:
		return

	_to_come -= 1
	_wait = GAP_SECONDS
	raider = Creature.new()
	raider.species = Creature.Species.GOBLIN_RAGGED
	raider.ground = floor_at
	raider.is_water = func(_x: float, _z: float) -> bool: return false
	raider.prey = prey
	raider.group = _raiders
	raider.position = CLIMB_AT + Vector3.UP * BarrowHull.walk_height(CLIMB_AT.z)
	raider.add_to_group(BAND)
	raider.died.connect(_raiders.erase)
	_raiders.append(raider)
	hull.add_child(raider)
	raider.alert()


## O chão deles anda: a casa e o cercado vão junto a cada passo.
func _keep_aboard(is_aboard: bool) -> void:
	var at: Transform3D = hull.global_transform
	var corner: Vector3 = at * Vector3(WALK_AREA.position.x, 0.0, WALK_AREA.position.y)
	var pen: Rect2 = Rect2(Vector2(corner.x, corner.z), Vector2.ZERO)

	if _raiders.is_empty():
		return

	for turn: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var spot: Vector2 = WALK_AREA.position + WALK_AREA.size * turn
		var world: Vector3 = at * Vector3(spot.x, 0.0, spot.y)

		pen = pen.expand(Vector2(world.x, world.z))

	for raider in _raiders.duplicate():
		raider.home = at * DECK_HOME
		raider.pen = pen

		if (
			not is_aboard
			and raider.global_position.distance_to(prey.global_position) > LEAVE_DISTANCE
		):
			_raiders.erase(raider)
			raider.queue_free()
