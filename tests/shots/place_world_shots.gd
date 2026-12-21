extends Node3D
## Prints de um lugar do plano do andar dentro do mundo aberto de verdade (relva, céu, bichos e o
## relevo de longe), da altura do olho do jogador. Argumentos (depois de --): --shot-out=<png>
## --place=<índice de WildsPlace ou pedaço do nome> --views=<nomes de VIEWS, com vírgula>
## [--eye=<fora,lado,alto,alvo fora,alvo lado,alvo alto>] uma vista solta, em metros.
## Sai <png>_<vista>.png de cada uma e imprime malhas e triângulos da vista (SHOT MEASURE).

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const EYE_HEIGHT: float = 1.7
const SETTLE_SECONDS: float = 2.5
## Onde a câmera fica e para onde olha, em metros a partir do centro do lugar: para fora do portão
## principal, de lado, acima do chão (somado à altura do olho).
const VIEWS: Dictionary[String, Array] = {
	"camp_arrive": [Vector3(82.0, 9.0, 0.0), Vector3(0.0, 0.0, 4.0)],
	"camp_gate": [Vector3(50.0, -4.0, 0.0), Vector3(0.0, 1.0, 2.0)],
	"camp_inside": [Vector3(23.0, 5.0, 0.0), Vector3(-16.0, -5.0, 1.5)],
	"camp_fire": [Vector3(6.0, -15.0, 0.0), Vector3(-3.0, 12.0, 0.6)],
	"camp_back": [Vector3(-16.0, 8.0, 0.0), Vector3(30.0, -4.0, 1.0)],
	"camp_over": [Vector3(66.0, 44.0, 42.0), Vector3(-4.0, 0.0, 0.0)],
	"camp_road": [Vector3(47.0, 6.0, 0.0), Vector3(20.0, -1.0, 2.2)],
	"camp_hearth": [Vector3(11.0, 5.0, 0.0), Vector3(-14.0, -5.0, 1.2)],
	"camp_side": [Vector3(4.0, -12.0, 0.0), Vector3(-10.0, 14.0, 1.6)],
	"fort_arrive": [Vector3(165.0, 16.0, 4.0), Vector3(0.0, 0.0, 6.0)],
	"fort_gate": [Vector3(118.0, -9.0, 0.0), Vector3(0.0, 0.0, 5.0)],
	"fort_yard": [Vector3(66.0, 14.0, 0.0), Vector3(-40.0, -10.0, 3.0)],
	"fort_hall": [Vector3(16.0, 2.5, 1.0), Vector3(-40.0, 0.0, 6.0)],
	"fort_wall": [Vector3(58.0, 3.0, 2.5), Vector3(70.0, -45.0, 4.0)],
	"fort_bridge": [Vector3(104.0, 16.0, 3.5), Vector3(80.0, 0.0, -1.0)],
	"fort_over": [Vector3(175.0, 95.0, 120.0), Vector3(-12.0, 0.0, 0.0)],
	"post_arrive": [Vector3(122.0, -16.0, 0.0), Vector3(0.0, 0.0, 3.0)],
	"post_gate": [Vector3(84.0, 7.0, 0.0), Vector3(0.0, 0.0, 3.0)],
	"post_yard": [Vector3(38.0, -16.0, 0.0), Vector3(-40.0, 14.0, 2.0)],
	"post_side": [Vector3(0.0, 34.0, 0.0), Vector3(-34.0, -26.0, 2.0)],
	"post_corner": [Vector3(84.0, 78.0, 0.0), Vector3(40.0, 40.0, 4.0)],
	"post_over": [Vector3(104.0, 74.0, 58.0), Vector3(-4.0, 0.0, 0.0)],
}

@onready var _wilds: Wilds = $Wilds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_wilds.show_scenery()
	_camera.far = OpenWorld.CAMERA_FAR
	_camera.make_current()
	_wilds.streamer.focus = _camera
	_run.call_deferred()


func _run() -> void:
	var place: WildsPlace = _find_place(_argument("--place=", "0"))
	var output: String = _argument("--shot-out=", "user://place.png")
	var eye: PackedFloat64Array = _argument("--eye=", "").split_floats(",", false)
	var views: Dictionary[String, Array] = {}

	for view in _argument("--views=", "").split(",", false):
		views[view] = VIEWS[view]

	if eye.size() == 6:
		views["eye"] = [Vector3(eye[0], eye[1], eye[2]), Vector3(eye[3], eye[4], eye[5])]

	print("SHOT PLACE %s center=%s floor=%s" % [place.name, place.center, place.levels])

	for view in views:
		_camera.look_at_from_position(_spot(place, views[view][0]), _spot(place, views[view][1]))

		while not _wilds.is_settled():
			await get_tree().process_frame

		await get_tree().create_timer(SETTLE_SECONDS).timeout
		await _save(output.trim_suffix(".png") + "_%s.png" % view, view)

	get_tree().quit()


func _save(path: String, view: String) -> void:
	var draws: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	var triangles: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
	)

	print("SHOT MEASURE %s draws=%d triangles=%d" % [view, draws, triangles])

	if DisplayServer.get_name() == "headless":
		return

	await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_png(path)


func _spot(place: WildsPlace, offset: Vector3) -> Vector3:
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var flat: Vector2 = place.center + gate * offset.x + gate.orthogonal() * offset.y
	var ground: float = _wilds.streamer.terrain.height_at(flat.x, flat.y)

	return Vector3(flat.x, ground + EYE_HEIGHT + offset.z, flat.y)


func _find_place(wanted: String) -> WildsPlace:
	var places: Array[WildsPlace] = _wilds.streamer.terrain.clearing.pads.places
	var named: Array = places.filter(
		func(place: WildsPlace) -> bool: return place.name.to_lower().contains(wanted.to_lower())
	)

	if wanted.is_valid_int():
		return places[clampi(int(wanted), 0, places.size() - 1)]

	return named[0] if not named.is_empty() else places[0]


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback
