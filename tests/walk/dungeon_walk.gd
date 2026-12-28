extends "res://tests/walk/dungeon_visitor.gd"
## O robô que percorre cada masmorra de chefe no jogo de verdade, com o corpo e as teclas do herói:
## do lado de fora da porta à sala do chefe e depois a cada baú, dizendo onde prende, onde cai e a
## que não chega. Sem bichos por padrão (o caminho é que está em prova); com --foes eles ficam, e o
## herói não morre. Rodar com --headless --fixed-fps 60. Argumentos além dos de dungeon_visitor.gd:
## [--foes] [--no-chests]. Imprime uma linha por acontecimento e, no fim de cada lugar,
## MASMORRA_DATA com o resumo em JSON:
##   PRESO <chefe> <lugar na planta> <em quê> <como saiu>;
##   CAIU <chefe> <lugar na planta> <metros abaixo do caminho>;
##   BAU <chefe> <lugar na planta> <chegou ou não>.

const DATA_PREFIX: String = "MASMORRA_DATA "
const NEAR: float = 1.1
const STUCK_SECONDS: float = 3.0
const TRY_SECONDS: float = 1.4
const FELL_BELOW: float = 4.5
const INSIDE_ROOM: float = 4.0
const CHEST_REACH: float = 2.4
const BESIDE: Array[Vector3] = [
	Vector3.ZERO, Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)
]
const LEG_SECONDS: float = 60.0
## Jeitos de sair de onde prendeu: o nome, quanto vira (rad) e se pula.
const TRICKS: Array = [
	["pulou", 0.0, true],
	["esquerda", 0.9, false],
	["direita", -0.9, false],
	["esquerda pulando", 1.4, true],
	["direita pulando", -1.4, true],
]

## O caminho até o baú que os testes de cada caverna já andam.
const CHEST_WAYS: Dictionary[StringName, Array] = {
	&"mini_island": ["test_temple", "TO_THE_CHEST"],
	&"mini_southwest": ["test_ravine", "TO_THE_CHEST"],
	&"mini_east": ["test_tower", "TO_THE_CHEST"],
	&"mini_north": ["test_burrow", "BEHIND_THE_FALL"],
	&"boss_3": ["test_mire", "TO_THE_FERRYMAN"],
	&"floor_boss": ["test_citadel", "TO_THE_LARDER"],
}

var _report: Dictionary = {}
var _place: Dungeon


func _visit(dungeon: Dungeon) -> void:
	var way: Array[Vector3] = await _way_into(dungeon)
	var spots: Array[Vector3] = []
	var started: float

	_place = dungeon
	_report = {
		"boss": dungeon.boss_id, "stuck": [], "fell": [], "skipped": 0, "chests": {}, "meters": 0
	}
	_combat.vitals.god_mode = true

	if not _arguments.has("--foes"):
		_clear_foes()

	await _stand_at(_yard_of(dungeon, way))
	way = await _way_into(dungeon)
	started = _seconds()

	for spot in way:
		if spot.distance_to(dungeon.arena_center()) > dungeon.arena_radius - INSIDE_ROOM:
			spots.append(spot)

	_report["reached"] = await _follow(spots)
	_report["seconds"] = roundi(_seconds() - started)
	_report["at_door"] = snappedf(
		_player.global_position.distance_to(dungeon.arena_center()) - dungeon.arena_radius, 0.1
	)

	if not _arguments.has("--no-chests"):
		await _try_chests(way)

	print(DATA_PREFIX, JSON.stringify(_report))


func _clear_foes() -> void:
	var rings: Node = _wilds.open_world().creatures

	rings.process_mode = Node.PROCESS_MODE_DISABLED

	for beast in rings.find_children("*", "Creature", true, false):
		beast.queue_free()


## Anda de ponto em ponto; o que não passa nem dando a volta é pulado (e contado).
func _follow(way: Array[Vector3]) -> bool:
	var is_whole: bool = true

	Input.action_press(&"move_forward")

	for index in way.size():
		if await _reach(way[index]):
			continue

		if await _go_round(way[index]):
			continue

		is_whole = false
		_report["skipped"] += 1
		await _stand_at(way[index])
		Input.action_press(&"move_forward")

	Input.action_release(&"move_forward")

	return is_whole


## A volta que o CaveTrail acha dali até o ponto.
func _go_round(target: Vector3) -> bool:
	var around: Array[Vector3] = _trail.between(_player.global_position, target)

	for spot in around:
		if not await _reach(spot, false):
			_trail.shut(spot)

			return false

	return not around.is_empty()


func _reach(target: Vector3, tells: bool = true) -> bool:
	var best: float = INF
	var since: float = _seconds()
	var started: float = since
	var last: Vector3 = _player.global_position

	while _seconds() - started < LEG_SECONDS:
		var gap: Vector3 = target - _player.global_position
		var away: float = Vector2(gap.x, gap.z).length()

		_combat.vitals.restore(Vitals.Pool.STAMINA, 100.0)
		_report["meters"] = snappedf(
			_report["meters"] + last.distance_to(_player.global_position), 0.1
		)
		last = _player.global_position

		if away < NEAR and absf(gap.y) < 2.0:
			return true

		if gap.y > FELL_BELOW and _player.is_on_floor():
			_note("CAIU", "fell", "%.1f m abaixo do caminho" % gap.y)

			return false

		if away < best - 0.25:
			best = away
			since = _seconds()
		elif _seconds() - since > STUCK_SECONDS:
			var held: String = _held_by(target)
			var how: String = await _get_loose(target) if tells else ""

			if tells:
				_note("PRESO", "stuck", "%s; %s" % [held, how])

			if how.is_empty():
				return false

			best = INF
			since = _seconds()

		_camera().look_toward(target + Vector3.UP * 1.2)
		await get_tree().physics_frame

	return false


## Os jeitos que alguém tentaria; vazio se nenhum serviu.
func _get_loose(target: Vector3) -> String:
	for trick: Array in TRICKS:
		var before: float = _flat_gap(target)
		var until: float = _seconds() + TRY_SECONDS
		var ahead: Vector3 = (target - _player.global_position).slide(Vector3.UP)

		_camera().look_toward(_camera().global_position + ahead.rotated(Vector3.UP, trick[1]))

		if trick[2]:
			_player._last_jump_press_seconds = -1.0
			Input.action_press(&"jump")

		while _seconds() < until:
			await get_tree().physics_frame

		Input.action_release(&"jump")

		# Dali de lado, anda para o ponto e vê se passou.
		until = _seconds() + TRY_SECONDS

		while _seconds() < until:
			_camera().look_toward(target + Vector3.UP * 1.2)
			await get_tree().physics_frame

		if _flat_gap(target) < before - 0.6:
			return trick[0]

	return ""


func _try_chests(way: Array[Vector3]) -> void:
	for chest: DungeonChest in _place.find_children("*", "DungeonChest", true, false):
		var spot: Vector3 = chest.global_position
		var from: Vector3 = way[0]
		var around: Array[Vector3] = []

		if CHEST_WAYS.has(_place.boss_id):
			around = _on_floor(_place, _chest_way()) + ([spot] as Array[Vector3])
			from = around[0]
		else:
			around = _way_to(way, spot)
			from = way[0] if around.is_empty() else around[0]

		var arrived: bool = not around.is_empty()

		if arrived:
			await _stand_at(from)
			Input.action_press(&"move_forward")

			for one in around:
				if spot.distance_to(_player.global_position) < CHEST_REACH:
					break

				if not await _reach(one):
					break

			Input.action_release(&"move_forward")
			arrived = spot.distance_to(_player.global_position) < CHEST_REACH + 0.8

		_report["chests"][str(_on_plan(spot))] = arrived
		print("BAU %s %s %s" % [_place.boss_id, _on_plan(spot), "ok" if arrived else "NÃO CHEGA"])


func _chest_way() -> Array[Vector2]:
	var listed: Array = CHEST_WAYS[_place.boss_id]

	return (
		(load("res://tests/unit/%s.gd" % listed[0]) as GDScript)
		. get_script_constant_map()[listed[1]]
	)


## Do ponto do caminho mais perto do baú de que haja como ir a pé, até ele ou até o lado dele (há
## baú no meio do quadrado, que fecha a passagem).
func _way_to(way: Array[Vector3], spot: Vector3) -> Array[Vector3]:
	for beside: Vector3 in BESIDE:
		for start: Vector3 in _nearest_first(way, spot):
			var around: Array[Vector3] = _trail.between(start, spot + beside)

			if not around.is_empty():
				return around + ([spot] as Array[Vector3])

	return []


static func _nearest_first(way: Array[Vector3], spot: Vector3) -> Array:
	var sorted: Array = way.duplicate()

	sorted.sort_custom(
		func(one: Vector3, other: Vector3) -> bool:
			return one.distance_squared_to(spot) < other.distance_squared_to(spot)
	)

	return sorted.slice(0, 8)


func _flat_gap(target: Vector3) -> float:
	return (target - _player.global_position).slide(Vector3.UP).length()


func _note(word: String, table: String, what: String) -> void:
	var line: String = "%s %s" % [_on_plan(_player.global_position), what]

	_report[table].append(line)
	print("%s %s %s" % [word, _place.boss_id, line])


func _on_plan(spot: Vector3) -> Vector3:
	return _place.to_local(spot).snappedf(0.1)


## O que está na frente dele, a meio metro na direção do ponto.
func _held_by(target: Vector3) -> String:
	var ahead: Vector3 = (target - _player.global_position).slide(Vector3.UP).limit_length(0.5)
	var touch: KinematicCollision3D = KinematicCollision3D.new()
	var lifted: Transform3D = _player.global_transform.translated(Vector3.UP * 0.05)

	if not _player.test_move(lifted, ahead, touch):
		return "nada à frente"

	var body: Node = touch.get_collider() as Node

	return (
		"%s em %s normal %s"
		% [
			_place.get_path_to(body) if _place.is_ancestor_of(body) else body.name,
			_on_plan(touch.get_position()),
			touch.get_normal().snappedf(0.1),
		]
	)
