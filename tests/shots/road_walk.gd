extends "res://tests/shots/haven_walk.gd"
## O herói de verdade a pé por todas as estradas e trilhas do andar 1, sem tela: onde ele prende e
## onde não há o que ver. Argumentos (depois de --): [--roads=<nome,nome>] (sem ele, todas)
## [--from=<metros>] [--until=<metros>] [--back] (de trás para a frente) [--rain=<0 a 1>]
## [--time=<0 a 1>] (a hora fica parada). Rodar com --headless --fixed-fps 60. Imprime uma linha por
## acontecimento:
##   ROAD <nome> <metros> <segundos do jogo>: a estrada acabou;
##   STUCK <nome> <metros> <lugar> <em quê> <como saiu>;
##   HUNTED <nome> <metros> <lugar> <bicho>: um bicho saiu atrás dele;
##   LIFE <nome> <metros> <lugar> <gente> <bichos> <metros até o lugar mais perto> <metros até a luz
##   acesa mais perto>: cada SAMPLE m.

const AHEAD: float = 7.0
const SAMPLE: float = 40.0
const LIFE_REACH: float = 95.0
const NO_WAY_SECONDS: float = 4.0
const LEAST_WAY: float = 1.2
const SKIP: float = 14.0

var _hunters: Dictionary[int, bool] = {}
var _trails: WildsTrails
var _name: String


func _run_route() -> void:
	var names: PackedStringArray = _arguments.get("--roads", "").split(",", false)

	_trails = _hub._streamer.terrain.clearing.trails
	(_player.get_node(^"PlayerCombat") as PlayerCombat).vitals.god_mode = true
	_hub.set_time_of_day(float(_arguments.get("--time", "0.3")))
	_hub._world.storm.gather(float(_arguments.get("--rain", "0")))

	for line in RoadLine.all_of(_trails):
		if line.kind != "barrow" and (names.is_empty() or line.name in names):
			await _follow(line)


func _follow(line: RoadLine) -> void:
	var from: float = float(_arguments.get("--from", "0"))
	var until: float = minf(float(_arguments.get("--until", "1e9")), line.length)
	var is_back: bool = _arguments.has("--back")
	var way: float = -1.0 if is_back else 1.0
	var here: float = until if is_back else from
	var best: float = here
	var since: float
	var started: float
	var sampled: float = -INF

	_name = line.name
	await _land(line.point_at(here))
	Input.action_press(&"sprint")
	since = _seconds()
	started = since

	while (here < until - 3.0) if not is_back else (here > from + 3.0):
		var vitals: Vitals = (_player.get_node(^"PlayerCombat") as PlayerCombat).vitals
		var goal: Vector2 = line.point_at(here + way * AHEAD)

		vitals.restore(Vitals.Pool.STAMINA, 100.0)
		_camera().look_toward(Vector3(goal.x, _player.global_position.y + 1.4, goal.y))
		await get_tree().physics_frame
		here = _travelled(line, here)

		if (here - best) * way > LEAST_WAY:
			best = here
			since = _seconds()
		elif _seconds() - since > NO_WAY_SECONDS:
			here = await _get_loose(line, best, way)
			best = here
			since = _seconds()

		if absf(here - sampled) > SAMPLE:
			sampled = here
			_look_for_life(here)

		_note_hunters(here)

	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	print("ROAD %s %.0f %.0f" % [line.name, absf(until - from), _seconds() - started])


## Metros dele pela linha: o ponto mais perto, sem saltar para outra volta da mesma estrada.
func _travelled(line: RoadLine, last: float) -> float:
	var spot: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
	var best: float = last
	var least: float = INF

	for step in range(-8, 13):
		var there: float = last + step
		var away: float = line.point_at(there).distance_to(spot)

		if away < least:
			least = away
			best = there

	return clampf(best, 0.0, line.length)


## Diz em que prendeu, tenta pular, tenta de lado, e só então segue de mais adiante.
func _get_loose(line: RoadLine, here: float, way: float) -> float:
	var held: String = ""
	var how: String = "skipped"
	var stood: Vector3 = _player.global_position
	var state: String = (
		"velocity %s, on floor %s, floor %s"
		% [_player.velocity.snappedf(0.1), _player.is_on_floor(), _player.get_floor_normal()]
	)

	for index in _player.get_slide_collision_count():
		var body: Node = _player.get_slide_collision(index).get_collider() as Node

		if body != null and absf(_player.get_slide_collision(index).get_normal().y) < 0.7:
			held += "%s < %s; " % [_label(body), _label(body.get_parent())]

	for tactic: Array in [
		["jump", 0.0], ["left", 0.9], ["right", -0.9], ["far left", 1.5], ["far right", -1.5]
	]:
		var goal: Vector2 = line.point_at(here + way * AHEAD)
		var ahead: Vector3 = Vector3(goal.x, 0.0, goal.y) - _player.global_position
		var until: float = _seconds() + 1.6

		ahead.y = 0.0
		_camera().look_toward(_camera().global_position + ahead.rotated(Vector3.UP, tactic[1]))

		if tactic[0] == "jump":
			Input.action_press(&"jump")

		while _seconds() < until:
			await get_tree().physics_frame

		Input.action_release(&"jump")

		if (_travelled(line, here) - here) * way > 2.0:
			how = tactic[0]
			break

	print("STUCK %s %.0f %s [%s] %s" % [_name, here, stood.snappedf(0.1), held.left(260), how])
	print("  ", state)

	if how != "skipped":
		return _travelled(line, here)

	await _land(line.point_at(here + way * SKIP))

	return clampf(here + way * SKIP, 0.0, line.length)


func _land(spot: Vector2) -> void:
	var terrain: WildsTerrain = _hub._streamer.terrain
	var ground: Vector3 = Vector3(spot.x, terrain.height_at(spot.x, spot.y), spot.y)

	Input.action_release(&"move_forward")
	_player.set_physics_process(false)
	_player.global_position = ground + Vector3.UP * 2.0
	await _wait_until_settled()
	await _stand_at(ground)
	_player.set_physics_process(true)
	Input.action_press(&"move_forward")


func _label(node: Node) -> String:
	if node == null:
		return "-"

	var script: Script = node.get_script()

	return "%s(%s)" % [node.name, node.get_class() if script == null else script.get_global_name()]


func _look_for_life(here: float) -> void:
	var stood: Vector3 = _player.global_position
	var flat: Vector2 = Vector2(stood.x, stood.z)
	var folk: int = 0
	var beasts: int = 0
	var nearest: float = INF
	var kind: String = ""
	var lamp: float = INF

	if _arguments.has("--time"):
		_hub.set_time_of_day(float(_arguments["--time"]))

	for light: OmniLight3D in _hub.find_children("*", "OmniLight3D", true, false):
		if light.is_visible_in_tree() and light.light_energy > 0.05:
			lamp = minf(lamp, light.global_position.distance_to(stood))

	for node in _hub.find_children("*", "Node3D", true, false):
		if node is WalkingNpc and node.is_visible_in_tree():
			folk += int((node as Node3D).global_position.distance_to(stood) < LIFE_REACH)
		elif node is Creature or node is RoadBeast:
			beasts += int((node as Node3D).global_position.distance_to(stood) < LIFE_REACH)

	for spot in WaysidePlan.spots():
		var away: float = spot.at.distance_to(flat) - WaysidePlan.ROOM[spot.kind]

		if away < nearest:
			nearest = away
			kind = spot.kind

	for place in _trails_places():
		var away: float = place.distance_to_core(flat.x, flat.y)

		if away < nearest:
			nearest = away
			kind = "place"

	print(
		(
			"LIFE %s %.0f %.0f,%.0f folk=%d beasts=%d near=%.0f %s lamp=%.0f"
			% [_name, here, flat.x, flat.y, folk, beasts, nearest, kind, lamp]
		)
	)


func _trails_places() -> Array[WildsPlace]:
	return _hub._streamer.terrain.clearing.pads.places


func _note_hunters(here: float) -> void:
	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var beast: Creature = node as Creature

		if beast == null or beast.mood() != Creature.Mood.HUNT:
			continue

		if not _hunters.has(beast.get_instance_id()):
			_hunters[beast.get_instance_id()] = true
			print(
				(
					"HUNTED %s %.0f %s %s"
					% [
						_name,
						here,
						_player.global_position.snappedf(1.0),
						Creature.Species.keys()[beast.species]
					]
				)
			)
