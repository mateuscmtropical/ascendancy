class_name BossSteps
extends RefCounted
## Os avanços de um golpe de chefe (Boss): cada um leva o chefe até perto do herói, sem passar da
## distância dele, e o salto (hop) sobe e desce no meio. A velocidade sai de onde o herói está
## quando o avanço começa. O golpe que fica no ar (flight, pontos de segundo e metros) diz a altura
## dele a cada instante, ande ele ou não.

## O avanço do golpe para a isto do herói, para a lâmina e não o corpo chegar nele (stop no
## BossCatalog troca; stops, um por avanço).
const STOP_SHORT: float = 1.9
## Metres a second he gives up to who walks into his blow.
const GIVES_GROUND: float = 6.0

var _speeds: Array[float] = []
var _stance: float = 0.0


## stance: how far ahead of where he stands his blows throw his own body (m, BossCatalog).
func restart(stance: float = 0.0) -> void:
	_speeds.clear()
	_stance = stance


## Anda o que o golpe move pede em delta segundos, com clock segundos dele; distance é a do herói.
## Sem body, o salto fica com quem chamou (ArtBody).
func advance(
	boss: Node3D, body: BossBody, move: Dictionary, clock: float, delta: float, distance: float
) -> void:
	var steps: Array = move.get("steps", [])
	var room: float = _room_ahead(boss as Creature, distance)

	if room < 0.0:
		boss.global_position += CreatureShape.slide_past_walls(
			boss, -boss.global_basis.z * minf(-room, GIVES_GROUND * delta)
		)

	for index in steps.size():
		var step: Vector3 = steps[index]

		if clock < step.x or clock - delta >= step.y:
			continue

		if index >= _speeds.size():
			_speeds.append(_gap_to(step.z, stop_of(move, index), distance) / (step.y - step.x))

		boss.global_position += CreatureShape.slide_past_walls(
			boss, boss.global_basis.z * minf(_speeds[index] * delta, maxf(room, 0.0))
		)

		if body != null and (move.has("hop") or move.has("hops")):
			var share: float = clampf(inverse_lerp(step.x, step.y, clock), 0.0, 1.0)

			body.hop(sin(share * PI) * hop_of(move, index))

	if body != null and move.has("flight"):
		body.fly(height_at(move["flight"], clock))


## Quanto o avanço index do golpe sobe: hops, um por avanço, ou o mesmo hop em todos.
static func hop_of(move: Dictionary, index: int) -> float:
	return move["hops"][index] if move.has("hops") else move.get("hop", 0.0)


## A quanto do herói o avanço index para: stops, um por avanço, ou o mesmo stop em todos.
static func stop_of(move: Dictionary, index: int) -> float:
	return move["stops"][index] if move.has("stops") else move.get("stop", STOP_SHORT)


## A que altura (m) ele está nesse segundo do voo: no chão antes do primeiro ponto e depois do
## último, e entre eles por uma curva que passa por todos.
static func height_at(flight: Array, second: float) -> float:
	var next: int = flight.find_custom(func(point: Vector2) -> bool: return point.x > second)

	if next <= 0:
		return 0.0

	var from: Vector2 = flight[next - 1]
	var to: Vector2 = flight[next]
	var before: Vector2 = flight[maxi(next - 2, 0)]
	var after: Vector2 = flight[mini(next + 1, flight.size() - 1)]
	var height: float = cubic_interpolate_in_time(
		from.y,
		to.y,
		before.y,
		after.y,
		inverse_lerp(from.x, to.x, second),
		to.x - from.x,
		before.x - from.x,
		after.x - from.x
	)

	return maxf(height, 0.0)


## Ele não sai da sala dele (sem sala, sem limite).
static func hold_in(boss: Creature, room: BossRoom) -> void:
	if room != null:
		boss.global_position = room.held(boss.global_position, boss.body_size().x)


## Metres he may still go before the body of his blow is inside the hero's; below zero, how much he
## is in it already. Whoever has no stance goes as far as the blow says.
func _room_ahead(boss: Creature, distance: float) -> float:
	if _stance <= 0.0 or boss == null or boss.prey == null:
		return INF

	return distance - CreatureShape.prey_gap(boss) - _stance


## Quanto o avanço anda; negativo, ele recua isso inteiro.
func _gap_to(furthest: float, stop: float, distance: float) -> float:
	return clampf(distance - stop, 0.0, furthest) if furthest > 0.0 else furthest
