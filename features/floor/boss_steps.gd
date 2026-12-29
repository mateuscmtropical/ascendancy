class_name BossSteps
extends RefCounted
## Os avanços de um golpe de chefe (Boss): cada um leva o chefe até perto do herói, sem passar da
## distância dele, e o salto (hop) sobe e desce no meio. A velocidade sai de onde o herói está
## quando o avanço começa.

## O avanço do golpe para a isto do herói, para a lâmina e não o corpo chegar nele (stop no
## BossCatalog troca).
const STOP_SHORT: float = 1.9

var _speeds: Array[float] = []


func restart() -> void:
	_speeds.clear()


## Anda o que o golpe move pede em delta segundos, com clock segundos dele; distance é a do herói.
## Sem body, o salto fica com quem chamou (ArtBody).
func advance(
	boss: Node3D, body: BossBody, move: Dictionary, clock: float, delta: float, distance: float
) -> void:
	var steps: Array = move.get("steps", [])

	for index in steps.size():
		var step: Vector3 = steps[index]

		if clock < step.x or clock - delta >= step.y:
			continue

		if index >= _speeds.size():
			_speeds.append(_gap_to(step.z, move, distance) / (step.y - step.x))

		boss.global_position += CreatureShape.slide_past_walls(
			boss, boss.global_basis.z * _speeds[index] * delta
		)

		if body != null and (move.has("hop") or move.has("hops")):
			var share: float = clampf(inverse_lerp(step.x, step.y, clock), 0.0, 1.0)

			body.hop(sin(share * PI) * hop_of(move, index))


## Quanto o avanço index do golpe sobe: hops, um por avanço, ou o mesmo hop em todos.
static func hop_of(move: Dictionary, index: int) -> float:
	return move["hops"][index] if move.has("hops") else move.get("hop", 0.0)


## Ele não sai da arena (radius 0, sem limite).
static func hold_in(boss: Creature, center: Vector3, radius: float) -> void:
	var offset: Vector3 = (boss.global_position - center) * Vector3(1.0, 0.0, 1.0)
	var edge: float = radius - boss.body_size().x

	if radius > 0.0 and offset.length() > edge:
		boss.global_position -= offset.normalized() * (offset.length() - edge)


## Quanto o avanço anda; negativo, ele recua isso inteiro.
func _gap_to(furthest: float, move: Dictionary, distance: float) -> float:
	var stop: float = move.get("stop", STOP_SHORT)

	return clampf(distance - stop, 0.0, furthest) if furthest > 0.0 else furthest
