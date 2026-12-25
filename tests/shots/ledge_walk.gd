extends "res://tests/shots/haven_walk.gd"
## O herói de verdade e bichos de caça a atravessar as pedras caídas ao pé dos degraus
## (WildsLedgeRocks), sem tela. Em cada pedra o herói vem de quatro lados e tenta passar em linha
## reta: conta quando passa andando, quando passa pulando, quando para mas volta por onde veio, e
## quando fica PRESO. Depois um lobo e um bandido caçam o herói do outro lado da pedra. Argumentos
## (depois de --): --bare tira a colisão das pedras (a base de comparação).

const CENTERS: Array[Vector2] = [
	Vector2(1075.0, 520.0), Vector2(1150.0, 560.0), Vector2(1330.0, 700.0), Vector2(-1500.0, 1750.0)
]
const AROUND: float = 60.0
const STONES_PER_CENTER: int = 8
const RUN_UP: float = 5.0
const SIDES: int = 4
const HALT_SECONDS: float = 1.5
const GIVE_UP_SECONDS: float = 6.0
const HUNT_SECONDS: float = 9.0
const HUNTER_AWAY: float = 7.0
## O lobo rodeia a uns três metros e meio antes de morder: já chegou.
const CAUGHT: float = 4.2

var _tally: Dictionary[String, int] = {}


func _run_route() -> void:
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true

	for center in CENTERS:
		await _arrive(center, 0.0)
		await _wait_until_settled()

		var stones: Array[Vector2] = _stones_near(center)

		print("LEDGE %s pedras %d" % [center, stones.size()])

		for stone in stones:
			for side in SIDES:
				_count(await _cross(stone, TAU * side / SIDES))

			for species: Creature.Species in [Creature.Species.WOLF, Creature.Species.BANDIT]:
				_count(await _hunt(stone, species))

	print("LEDGE total %s" % _tally)


func _count(what: String) -> void:
	_tally[what] = _tally.get(what, 0) + 1


## As maiores pedras de degrau em volta, espalhadas; com --bare, já sem a colisão de nenhuma.
func _stones_near(center: Vector2) -> Array[Vector2]:
	var streamer: WildsStreamer = _hub.get_node("WildsStreamer")
	var area: Rect2 = Rect2(center - Vector2.ONE * AROUND, Vector2.ONE * AROUND * 2.0)
	var heights: Dictionary[Vector2, float] = {}
	var picked: Array[Vector2] = []

	for view in streamer.views_in(area):
		for foot: Vector2 in view.chunk.low_obstacles:
			var world: Vector2 = foot + view.chunk.area().position

			heights[world] = view.chunk.low_obstacles[foot]

			if _arguments.has("--bare"):
				view._content.remove_obstacle_at(foot)

	var spots: Array = heights.keys().filter(
		func(spot: Vector2) -> bool: return area.has_point(spot)
	)

	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return heights[a] > heights[b])

	for spot: Vector2 in spots:
		if picked.all(func(other: Vector2) -> bool: return other.distance_to(spot) > RUN_UP):
			picked.append(spot)

	return picked.slice(0, STONES_PER_CENTER)


func _cross(stone: Vector2, angle: float) -> String:
	var away: Vector2 = Vector2.from_angle(angle) * RUN_UP
	var start: Vector3 = _on_ground(stone + away)
	var goal: Vector3 = _on_ground(stone - away)

	await _stand_at(start)
	start = _player.global_position

	if await _head_for(goal, false):
		return "passou"

	if await _head_for(goal, true):
		return "passou pulando"

	if await _head_for(start, false) or await _head_for(start, true):
		return "parou e voltou"

	print("LEDGE PRESO em %s, pedra %s" % [_player.global_position, stone])

	return "PRESO"


## Anda em linha reta até target; falso se para de chegar perto por HALT_SECONDS.
func _head_for(target: Vector3, is_jumping: bool) -> bool:
	var best: float = INF
	var since: float = _seconds()
	var began: float = since
	var arrived: bool = false

	Input.action_press(&"move_forward")

	while _seconds() - began < GIVE_UP_SECONDS and _seconds() - since < HALT_SECONDS:
		var gap: Vector3 = target - _player.global_position
		var away: float = Vector2(gap.x, gap.z).length()

		if away < 1.0:
			arrived = true

			break

		if away < best - 0.2:
			best = away
			since = _seconds()

		if is_jumping and _player.is_on_floor():
			_tap(&"jump")

		_camera().look_toward(target + Vector3.UP * 1.2)
		await get_tree().physics_frame

	Input.action_release(&"move_forward")

	return arrived


## O bicho começa de um lado da pedra e o herói está parado do outro: chega nele a tempo?
func _hunt(stone: Vector2, species: Creature.Species) -> String:
	var rings: CreatureRings = _hub.get_node("OpenWorld/Creatures")
	var creature: Creature = Creature.new()
	var pack: Array[Creature] = [creature]
	var began: float
	var nearest: float = INF

	await _stand_at(_on_ground(stone + Vector2.RIGHT * RUN_UP))
	creature.species = species
	creature.ground = rings.ground
	creature.is_water = rings.is_water
	creature.prey = _player
	creature.group = pack
	creature.position = _on_ground(stone + Vector2.LEFT * HUNTER_AWAY)
	_hub.add_child(creature)
	began = _seconds()

	while _seconds() - began < HUNT_SECONDS and nearest > CAUGHT:
		await get_tree().physics_frame
		nearest = minf(nearest, creature.global_position.distance_to(_player.global_position))

	if nearest > CAUGHT:
		print("LEDGE %s ficou a %.1f m, pedra %s" % [species, nearest, stone])

	creature.queue_free()

	return "%s %s" % [Creature.Species.find_key(species), "chegou" if nearest <= CAUGHT else "NAO"]


func _on_ground(spot: Vector2) -> Vector3:
	var streamer: WildsStreamer = _hub.get_node("WildsStreamer")

	return Vector3(spot.x, streamer.height_at(spot.x, spot.y), spot.y)
