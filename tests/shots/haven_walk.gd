extends "res://tests/shots/action_bench.gd"
## O herói de verdade, no jogo de verdade, a pé por Glasshaven e pelos arcos, sem tela. Argumentos
## (depois de --): --walk=<street,steps,high,arches>: a rua do portão ao largo; a escada da
## padaria; a escada da casa-torre, a ponte, o canal, o quarto e o pulo na carroça de feno; a boca
## da nascente e o canal dos arcos até a quebra. Imprime WALK com o tempo de cada caminho, onde
## parou e em quê.

const NEAR: float = 0.7
const LEVEL: float = 1.5
const STUCK_SECONDS: float = 12.0
const GROUND_FRAMES: int = 180
const GROUND_SLACK: float = 1.5
const TOWER: Vector3 = Vector3(16.6, 35.4, 5.0)
const STAIR_CORNER: float = 3.92
const STAIR_RISE: float = 14.5
const STAIR_TURNS: Array[Vector2] = [
	Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)
]

var _town: Node3D
var _arches: ArchesView
var _walks: Dictionary[String, Callable] = {
	"street": _street, "steps": _bakers_steps, "high": _high_road, "arches": _long_arches
}


func _run_route() -> void:
	_town = (_hub.get_node("OpenWorld") as OpenWorld).glasshaven
	_arches = (_hub.get_node("OpenWorld") as OpenWorld).arches

	for walk in _arguments.get("--walk", "street,steps,high").split(",", false):
		await _go(walk, _walks[walk].call())


func _street() -> Array[Vector3]:
	return _in_world(GlasshavenSite.street())


func _bakers_steps() -> Array[Vector3]:
	return _in_world(
		[
			Glasshaven.spot(4.5, 20.0, 1.7),
			Glasshaven.spot(3.6, 24.0, 1.7),
			Glasshaven.spot(-9.0, 23.6, 1.7),
			Glasshaven.spot(-11.6, 28.5, 1.7),
			Glasshaven.spot(-11.6, 63.5, 14.0),
			Glasshaven.spot(-10.5, 70.0, 14.0),
		]
	)


func _high_road() -> Array[Vector3]:
	var way: Array[Vector3] = [Glasshaven.spot(23.9, 29.2, 5.0), Glasshaven.spot(22.3, 32.3, 5.0)]

	for index in STAIR_TURNS.size():
		way.append(
			Glasshaven.spot(
				TOWER.x + STAIR_TURNS[index].x * STAIR_CORNER,
				TOWER.y + STAIR_TURNS[index].y * STAIR_CORNER,
				TOWER.z + STAIR_RISE * index / 4.0
			)
		)

	(
		way
		. append_array(
			[
				Glasshaven.spot(27.1, 34.2, 19.5),
				Glasshaven.spot(9.1, 79.2, 19.5),
				Glasshaven.spot(7.6, 81.4, 19.5),
				Glasshaven.spot(5.6, 79.0, 19.5),
				Glasshaven.spot(4.6, 77.8, 15.8),
				Glasshaven.spot(1.0, 74.0, 14.0),
			]
		)
	)

	return _in_world(way)


func _long_arches() -> Array[Vector3]:
	var last: int = _arches.piers.size() - 1
	var mouth: Transform3D = _arches._stand(last)
	var way: Array[Vector3] = [mouth * Vector3(1.0, -1.0, 5.0), mouth * Vector3(1.0, 0.0, 0.0)]

	for index in range(last, -1, -1):
		way.append(_arches.deck_of(index))

	return way


func _in_world(way: Array[Vector3]) -> Array[Vector3]:
	return _changed(way, _town.to_global)


func _changed(way: Array[Vector3], change: Callable) -> Array[Vector3]:
	var found: Array[Vector3] = []

	found.assign(way.map(change))

	return found


func _go(walk: String, way: Array[Vector3]) -> void:
	_player.set_physics_process(false)
	_player.global_position = way[0] + Vector3.UP * 2.0
	await _wait_until_settled()
	await _stand_at(way[0])
	_player.set_physics_process(true)
	await _walk_on(walk, way.slice(1))


## Anda dali, de ponto em ponto; diz se chegou.
func _walk_on(walk: String, way: Array[Vector3]) -> bool:
	var started: float = _seconds()

	Input.action_press(&"move_forward")

	for index in way.size():
		if not await _reach(way[index]):
			_report("%s PAROU no ponto %d %s" % [walk, index, way[index]])
			Input.action_release(&"move_forward")

			return false

	Input.action_release(&"move_forward")
	_report("%s chegou em %.0f s" % [walk, _seconds() - started])

	return true


## Espera o chão do lugar novo ter colisão e põe o herói nele.
func _stand_at(spot: Vector3) -> void:
	for _frame in GROUND_FRAMES:
		await get_tree().physics_frame

		if _player.test_move(Transform3D(Basis.IDENTITY, spot + Vector3.UP), Vector3.DOWN * 3.0):
			break

	_player.global_position = spot + Vector3.UP * GROUND_SLACK
	_player.velocity = Vector3.ZERO


func _reach(target: Vector3) -> bool:
	var best: float = INF
	var since: float = _seconds()

	while true:
		var gap: Vector3 = target - _player.global_position
		var away: float = Vector2(gap.x, gap.z).length()

		if away < NEAR and absf(gap.y) < LEVEL:
			return true

		if away < best - 0.2:
			best = away
			since = _seconds()
		elif _seconds() - since > STUCK_SECONDS:
			return false

		_camera().look_toward(target + Vector3.UP * 1.2)
		await get_tree().physics_frame

	return false


func _report(what: String) -> void:
	print("WALK %s: herói em %s" % [what, _town.to_local(_player.global_position).snappedf(0.1)])

	for index in _player.get_slide_collision_count():
		print("WALK toca %s" % _player.get_slide_collision(index).get_collider())


func _seconds() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
