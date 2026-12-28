extends Node3D
## O passeio fotográfico das masmorras de chefe no mundo de verdade, para julgar cada uma: de longe,
## a entrada, o caminho até o chefe (KeepTrail, CaveTrail), a sala dele e uma vista de cima, sem o
## teto. Argumentos (depois de --): --out=<pasta>, [--bosses=boss_2,mire...: ids do catálogo],
## [--steps=6: fotos no caminho], [--time-of-day=0.4], [--only=entrada,cima...: só estas vistas].
## Grava <chefe>_<ordem>_<vista>.jpg e imprime desenhos e triângulos de cada uma.

const EYE_HEIGHT: float = 1.9
const LOOKS_AHEAD: float = 7.0
const SETTLE_SECONDS: float = 1.2
const MOST_WAIT_SECONDS: float = 120.0
## De perto bastam estes anéis de pedaços prontos; só a foto de longe espera o mundo inteiro.
const NEAR_RINGS: int = 2
const FAR_AWAY: float = 48.0
const NEAR_BY: float = 11.0
## A foto de fora olha para onde se está depois de andar isto (m): a porta do castelo dá numa curva.
const WAY_IN: float = 30.0
const TOP_MARGIN: float = 26.0
const TOP_ROOM: float = 3.0
const KEEP_TOP: float = 120.0

var _arguments: Dictionary[String, String] = {}
var _done: int = 0

@onready var _wilds: Wilds = $Wilds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_wilds.show_scenery()
	_wilds.open_world().player.visible = false
	(_wilds.open_world().player.get_node(^"PlayerCombat") as PlayerCombat).vitals.god_mode = true

	for layer: CanvasLayer in _wilds.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	_camera.far = OpenWorld.CAMERA_FAR
	_camera.make_current()
	_wilds.streamer.focus = _camera
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())
	_run.call_deferred()


func _run() -> void:
	var wanted: PackedStringArray = _arguments.get("--bosses", "").split(",", false)

	for dungeon: Dungeon in _wilds.open_world().dungeons:
		if wanted.is_empty() or String(dungeon.boss_id) in wanted:
			await _visit(dungeon)

	get_tree().quit()


func _visit(dungeon: Dungeon) -> void:
	var way: Array[Vector3] = await _way_of(dungeon)
	var steps: int = _arguments.get("--steps", "6").to_int()
	var out: Vector3 = (way[0] - _along(way, WAY_IN)).slide(Vector3.UP).normalized()
	var middle: Vector3 = dungeon.arena_center()
	var door: Vector3 = (dungeon.get_node(^"ArenaFogDoor") as Node3D).global_position

	_done = 0
	# O relógio andou durante a visita anterior.
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())
	await _shoot(
		dungeon, "longe", _on_land(way[0] + out * FAR_AWAY, 6.0), way[0] + Vector3.UP * 4.0
	)
	await _shoot(dungeon, "entrada", _on_land(way[0] + out * NEAR_BY), way[0] + Vector3.UP * 2.4)

	for step in steps:
		var share: float = (step + 0.6) / steps
		var spot: Vector3 = _along(way, share * _length_of(way))
		var ahead: Vector3 = _along(way, share * _length_of(way) + LOOKS_AHEAD)

		await _shoot(
			dungeon, "caminho%d" % (step + 1), spot + Vector3.UP * EYE_HEIGHT, ahead + Vector3.UP
		)

	var inward: Vector3 = (middle - door).slide(Vector3.UP).normalized()

	await _shoot(
		dungeon, "chefe", door + inward * 2.0 + Vector3.UP * EYE_HEIGHT, middle + Vector3.UP * 1.6
	)
	await _shoot(
		dungeon,
		"chefe_volta",
		middle + inward * dungeon.arena_radius * 0.75 + Vector3.UP * 3.2,
		middle + Vector3.UP * 1.2
	)
	await _shoot_top(dungeon, way)


## O caminho da porta ao chefe, em metros do mundo.
func _way_of(dungeon: Dungeon) -> Array[Vector3]:
	var way: Array[Vector3] = []

	if dungeon is KeepDungeon:
		await get_tree().physics_frame

		return KeepTrail.new(dungeon).route(dungeon, null)

	var names: Array = CaveTrail.ROUTES[dungeon.boss_id]
	var tested: Dictionary = (
		(load("res://tests/unit/%s.gd" % names[0]) as GDScript).get_script_constant_map()
	)
	var chest_floor: CaveFloor = (dungeon as CaveDungeon).cave_floor

	way.append(dungeon.global_position)

	for name: String in names.slice(1):
		for spot: Vector2 in tested[name]:
			var height: float = chest_floor.height_at(spot.x, spot.y)

			if not is_nan(height):
				way.append(dungeon.to_global(Vector3(spot.x, height, spot.y)))

	return way


static func _length_of(way: Array[Vector3]) -> float:
	var total: float = 0.0

	for index in way.size() - 1:
		total += way[index].distance_to(way[index + 1])

	return total


static func _along(way: Array[Vector3], meters: float) -> Vector3:
	var left: float = meters

	for index in way.size() - 1:
		var leg: float = way[index].distance_to(way[index + 1])

		if left < leg:
			return way[index].lerp(way[index + 1], left / leg)

		left -= leg

	return way.back()


func _on_land(spot: Vector3, lift: float = 0.0) -> Vector3:
	var ground: float = _wilds.streamer.terrain.height_at(spot.x, spot.z)

	return Vector3(spot.x, maxf(spot.y, ground) + EYE_HEIGHT + lift, spot.z)


func _shoot(dungeon: Dungeon, view: String, eye: Vector3, target: Vector3) -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.near = 0.05
	_camera.look_at_from_position(eye, target)
	await _keep_shot(dungeon, view)


## De cima, sem perspectiva. Na caverna a câmera fica logo acima do ponto mais alto do caminho: o
## que está por cima dela (o morro e o teto) não é desenhado.
func _shoot_top(dungeon: Dungeon, way: Array[Vector3]) -> void:
	var box: AABB = AABB(way[0], Vector3.ZERO)
	var top: float

	# Entrada no alto e masmorra no fundo (o templo): o corte é pela altura do que fica lá dentro.
	if not dungeon is KeepDungeon:
		box = AABB(_along(way, _length_of(way) * 0.35), Vector3.ZERO)

	for spot in way:
		box = box.expand(Vector3(spot.x, clampf(spot.y, box.position.y - 40.0, box.end.y), spot.z))

	box = box.expand(dungeon.arena_center())
	top = box.end.y + (KEEP_TOP if dungeon is KeepDungeon else TOP_ROOM)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = maxf(box.size.z, box.size.x * 9.0 / 16.0) + TOP_MARGIN
	_camera.look_at_from_position(
		Vector3(box.get_center().x, top, box.get_center().z),
		Vector3(box.get_center().x, top - 10.0, box.get_center().z),
		Vector3.FORWARD
	)
	await _keep_shot(dungeon, "cima")


func _keep_shot(dungeon: Dungeon, view: String) -> void:
	var name_of: String = "%s_%02d_%s" % [dungeon.boss_id, _done, view]
	var only: PackedStringArray = _arguments.get("--only", "").split(",", false)
	var started: int = Time.get_ticks_msec()

	_done += 1

	if not only.is_empty() and view not in only:
		return

	# Os bichos acordam em volta do herói: ele, invisível e parado, vai com a câmera.
	_wilds.open_world().player.global_position = _camera.global_position
	await get_tree().process_frame

	while not _is_ready_for(view):
		await get_tree().process_frame

		if Time.get_ticks_msec() - started > MOST_WAIT_SECONDS * 1000.0:
			print("SHOT %s unsettled" % name_of)

			break

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(
		_arguments["--out"].path_join(name_of + ".jpg"), 0.92
	)
	print(
		(
			"SHOT %s calls=%d tris_m=%.2f"
			% [
				name_of,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
			]
		)
	)


func _is_ready_for(view: String) -> bool:
	return (
		_wilds.is_settled() or (view != "longe" and _wilds.streamer.complete_rings() >= NEAR_RINGS)
	)
