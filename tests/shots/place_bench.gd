extends "res://tests/shots/action_bench.gd"
## fps nos lugares novos do andar 1, com as opções gráficas do dono: a masmorra das armaduras vivas
## (entrada, praça, viaduto, sala do trono parada e com o chefe lutando) e Glasshaven (rua, avenida,
## largo e canal). O herói é levado por uma linha fixa a RUN_SPEED, olhando à frente e de um lado
## para o outro, então toda rodada vê os mesmos quadros; no fim do trecho ele para e olha em volta.
## Vale em qualquer versão: sem a rua nova, o mesmo ponto do mundo na altura do terreno.
## [--costs] mede só o que pesa na sala do trono: parado lá, some com um grupo por vez (HIDDEN).
## [--routes=nome,...] só esses. "vila" e "mata" são os lugares da medição padrão, para comparar.

const RUN_SPEED: float = 6.0
const LOOK_SECONDS: float = 6.0
const FIGHT_SECONDS: float = 15.0
const SWEEP: float = deg_to_rad(30.0)
const AHEAD: float = 0.03
const EYES: float = 1.2
## Glasshaven: o portão sul no mundo (GlasshavenSite.GATE); os pontos são locais dela.
const GATE: Vector2 = Vector2(3650.0, -3304.0)
## A masmorra em metros da planta (armor_keep.json), com os pés na altura do piso.
const KEEP_ROUTES: Dictionary[String, Array] = {
	"entrada":
	[
		Vector3(30, 22.4, 28),
		Vector3(-2, 22.4, 30),
		Vector3(-2, 22.4, 36),
		Vector3(-2, 16, 56),
		Vector3(2, 16, 62),
		Vector3(2, 12.8, 72),
		Vector3(14, 12.8, 58),
		Vector3(14, 12.8, 37),
		Vector3(18, 12.8, 20),
	],
	"praca_das_armas":
	[
		Vector3(86, 25.6, 32),
		Vector3(92, 25.6, 52),
		Vector3(112, 25.6, 60),
		Vector3(126, 25.6, 40),
		Vector3(156, 25.6, 60),
	],
	"estrada": [Vector3(204, 3.2, 174), Vector3(204, 3.2, 264)],
	"viaduto": [Vector3(122, 12.8, 186), Vector3(162, 12.8, 186), Vector3(162, 12.8, 222)],
	"sala_do_trono": [Vector3(156, 0, 286), Vector3(156, 0, 308)],
}
const FIGHT_SPOT: Vector3 = Vector3(156, 0, 316)
const HAVEN_ROUTES: Dictionary[String, Array] = {
	"rua":
	[
		Vector3(0, 0, 8),
		Vector3(0.6, 0.4, -10),
		Vector3(8.3, 2.3, -21),
		Vector3(24.3, 5.1, -29.4),
		Vector3(34.3, 7.6, -38.8),
		Vector3(33.1, 9.8, -50),
		Vector3(20.8, 11.7, -56),
		Vector3(6.2, 13.6, -62.2),
	],
	"avenida": [Vector3(0, 0, -190), Vector3(0, 0, -290)],
	"largo": [Vector3(1.8, 14, -66.2), Vector3(-0.9, 14, -72)],
	"canal": [Vector3(27.1, 19.5, -34.2), Vector3(9.1, 19.5, -79.2)],
}
## Grupo -> como achar os nós dele: dentro da masmorra ou no mundo.
const HIDDEN: Dictionary[String, Array] = {
	"nada": [],
	"estatuas": ["keep", "LivingArmorModel"],
	"objetos_e_pecas": ["keep", "MultiMeshInstance3D"],
	"fogos": ["keep", "OmniLight3D"],
	"luz_do_trono": ["keep", "SpotLight3D"],
	"chefe": ["keep", "Boss"],
	"mundo_em_volta": ["hub", "WildsStreamer"],
	"nada_de_novo": [],
}
const COST_SECONDS: float = 6.0
## No acampamento e no forte dos bandidos o herói fica parado no meio do bando inteiro, que o ataca.
const STANDARD_SPOTS: Dictionary[String, Vector2] = {
	"vila": TOWN,
	"mata": FOREST,
	"acampamento": Vector2(1797.0, 487.0),
	"forte": Vector2(4258.0, 708.0),
}


func _run_route() -> void:
	var chosen: PackedStringArray = _arguments.get("--routes", "").split(",", false)
	var routes: Dictionary[String, Callable] = {}

	for place in STANDARD_SPOTS:
		routes[place] = _look_from.bind(place)

	for place in HAVEN_ROUTES:
		routes[place] = _travel_haven.bind(place)

	for place in KEEP_ROUTES:
		routes[place] = _travel_keep.bind(place)

	routes["luta_do_trono"] = _fight_the_knight
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true

	if _arguments.has("--costs"):
		await _weigh_the_throne()

		return

	for place in routes:
		if chosen.is_empty() or place in chosen:
			await routes[place].call()


func _look_from(place: String) -> void:
	await _arrive(STANDARD_SPOTS[place], 0.0)
	await _record(place, LOOK_SECONDS, _look_around)


func _travel_haven(place: String) -> void:
	var town: Node3D = _hub.get_node("OpenWorld").get("glasshaven")
	var way: Array = HAVEN_ROUTES[place]

	# Na versão sem a rua, cada ponto fica à mesma altura acima do terreno de lá: o canal, no ar.
	await _travel(place, way.map(town.to_global if town != null else _over_old_town.bind(place)))


func _over_old_town(point: Vector3, place: String) -> Vector3:
	var spot: Vector2 = GATE + Vector2(point.x, point.z)
	var lift: float = point.y - 14.0 if place == "canal" else 0.0

	return Vector3(spot.x, _hub._streamer.terrain.height_at(spot.x, spot.y) + lift, spot.y)


func _travel_keep(place: String) -> void:
	var keep: Node3D = _keep()

	if keep != null:
		await _travel(place, KEEP_ROUTES[place].map(keep.to_global))


## O herói parado dentro do círculo: a névoa fecha, o chefe levanta do trono e bate.
func _fight_the_knight() -> void:
	var keep: Node3D = _keep()

	if keep == null:
		return

	await _stand(keep.to_global(FIGHT_SPOT))
	_camera().look_toward(keep.to_global(FIGHT_SPOT + Vector3(0, 2, 16)))
	await _record("luta_do_trono", FIGHT_SECONDS)


func _weigh_the_throne() -> void:
	var keep: Node3D = _keep()

	await _stand(keep.to_global(KEEP_ROUTES["sala_do_trono"][1]))
	_camera().look_toward(keep.to_global(FIGHT_SPOT + Vector3(0, 2, 16)))

	for group in HIDDEN:
		var hidden: Array = _nodes_of(HIDDEN[group])

		hidden.map(func(node: Node3D) -> void: node.visible = false)
		await get_tree().create_timer(1.0).timeout
		await _record("sem_" + group, COST_SECONDS)
		hidden.map(func(node: Node3D) -> void: node.visible = true)


func _nodes_of(listed: Array) -> Array:
	if listed.is_empty():
		return []

	var root: Node3D = _keep() if listed[0] == "keep" else _hub

	return root.find_children("*", listed[1], true, false).filter(
		func(node: Node3D) -> bool: return node.visible
	)


func _keep() -> Node3D:
	for dungeon: Node3D in _hub.get_node("OpenWorld").get("dungeons"):
		if dungeon.get_script().get_global_name() == &"KeepDungeon":
			return dungeon

	return null


func _travel(place: String, way: Array) -> void:
	var curve: Curve3D = Curve3D.new()

	way.map(func(point: Vector3) -> void: curve.add_point(point))
	await _stand(way[0])
	await _record(place + "_andando", curve.get_baked_length() / RUN_SPEED, _follow.bind(curve))
	await _record(place + "_parado", LOOK_SECONDS, _look_around)


func _stand(spot: Vector3) -> void:
	_player.set_physics_process(false)
	_player.global_position = spot
	await _wait_until_settled()
	_player.global_position = spot
	_hub.set_time_of_day(TIME_OF_DAY)
	await get_tree().create_timer(WARMUP_SECONDS).timeout


func _follow(share: float, curve: Curve3D) -> void:
	var length: float = curve.get_baked_length()
	var ahead: Vector3 = curve.sample_baked(minf(share + AHEAD, 1.0) * length)

	_player.global_position = curve.sample_baked(share * length)

	if ahead.distance_to(_player.global_position) > 0.1:
		_camera().look_toward(ahead + Vector3.UP * EYES)
		_camera().global_rotation.y += sin(share * TAU * 2.0) * SWEEP


func _print_step(
	step: String, frames: PackedFloat64Array, medians: Array[float], whole_seconds: int
) -> void:
	super._print_step(step, frames, medians, whole_seconds)
	print(
		(
			"BENCH peso %s desenhos=%d tris_m=%.2f"
			% [
				step,
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
				),
				(
					RenderingServer.get_rendering_info(
						RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
					)
					/ 1000000.0
				),
			]
		)
	)
