extends Node3D
## Palco leve para ver um lugar do plano do andar (cidade, vila, posto, acampamento, forte): monta
## só os pedaços em volta da câmera (chão, plantas e as peças do lugar), com sol e céu simples, sem
## relva, bichos nem o resto do mundo aberto, para o print sair também pelo Vulkan por software.
## Argumentos (depois de --): --place=<pedaço do nome ou índice>
## [--view=gate|inside|above|sentries|drill|street ou uma de VIEWS_IN_METERS; várias com vírgula]
## [--rings=<anéis de pedaços, padrão 3>] [--seed=<semente>] mais os do ShotCapture.
## Imprime `PLACE` com o nome, o centro e a altura do chão.

const PLACE_ARGUMENT: String = "--place="
const VIEW_ARGUMENT: String = "--view="
const RINGS_ARGUMENT: String = "--rings="
const SEED_ARGUMENT: String = "--seed="
const EYE_HEIGHT: float = 1.6
## Onde a câmera fica e para onde olha: (para fora do portão, de lado, altura) em partes da metade
## do miolo, a partir do centro; o alvo no mesmo formato.
const VIEWS: Dictionary[String, Array] = {
	"gate": [Vector3(1.55, 0.0, 0.25), Vector3(0.0, 0.08, 0.0)],
	"inside": [Vector3(0.55, 0.0, 0.12), Vector3(-0.4, 0.05, 0.0)],
	"above": [Vector3(1.5, 1.3, 0.9), Vector3(0.0, 0.0, 0.0)],
	"sentries": [Vector3(1.2, 0.03, 0.0), Vector3(1.03, 0.0, 0.0)],
	"drill": [Vector3(0.5, -0.36, 0.0), Vector3(0.4, -0.45, -0.01)],
	"street": [Vector3(0.5, 0.0, 0.0), Vector3(0.0, 0.0, 0.0)],
}
## As mesmas vistas em metros a partir do centro do lugar (para fora do portão, de lado, acima do
## chão), com a altura dos olhos já somada: comparam o lugar antes e depois de mudar de tamanho.
const VIEWS_IN_METERS: Dictionary[String, Array] = {
	"folk": [Vector3(13.0, -4.0, 0.2), Vector3(0.0, -8.0, 0.0)],
	"sitters": [Vector3(-1.0, -2.6, 0.0), Vector3(-6.5, -7.5, 0.0)],
	"chat": [Vector3(-5.0, 2.0, 0.0), Vector3(-10.0, 5.1, 0.0)],
	"arrive": [Vector3(100.0, 0.0, 0.0), Vector3(0.0, 0.0, 4.0)],
	"main": [Vector3(53.0, -4.6, 0.0), Vector3(0.0, 0.0, 2.0)],
	"square": [Vector3(16.0, -2.0, 0.0), Vector3(-20.0, -4.0, 3.0)],
	"lane": [Vector3(24.0, 38.4, 0.0), Vector3(-12.0, 41.0, 1.0)],
	"yard": [Vector3(25.0, -60.5, 0.9), Vector3(5.0, -48.0, 0.2)],
	"over": [Vector3(88.0, 62.0, 52.0), Vector3(0.0, 0.0, 0.0)],
	"far": [Vector3(250.0, 60.0, 12.0), Vector3(0.0, 0.0, 6.0)],
	"church": [Vector3(10.0, -6.5, 0.0), Vector3(-14.0, 17.0, 7.0)],
	"gate": [Vector3(81.0, -3.0, 0.0), Vector3(60.0, 0.0, 3.6)],
}

## Várias vistas numa rodada (--view=a,b,c com --shot-times=2,4,6): cada uma dura isto.
const VIEW_SECONDS: float = 2.0
## Instante da vista em que se lê o que a placa desenhou.
const MEASURE_AT: float = 1.0

## Os mesmos anéis de WildsStreamer.shadow_radius.
const SHADOW_RINGS: int = 2

var _terrain: WildsTerrain
var _place: WildsPlace
var _views: PackedStringArray
var _clock: float = 0.0
var _shown: int = -1
var _measured: int = -1
var _chunk_views: Array[WildsChunkView] = []

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	var world_seed: int = int(_argument(SEED_ARGUMENT, str(Wilds.DEFAULT_SEED)))
	var rings: int = int(_argument(RINGS_ARGUMENT, "3"))
	var side: int = rings * 2 + 1
	var middle: Vector2i

	_terrain = WildsTerrain.new(world_seed, 0, null)
	_place = _find_place(_argument(PLACE_ARGUMENT, "0"))
	_views = _argument(VIEW_ARGUMENT, "gate").split(",")
	_show_view(0)
	middle = Vector2i((Vector2(_camera.position.x, _camera.position.z) / WildsChunk.SIZE).floor())

	if _views.size() > 1:
		middle = Vector2i((_place.center / WildsChunk.SIZE).floor())

	WildsFarGrass.open_world(world_seed, _terrain.clearing)
	print("PLACE %s center=%s floor=%s" % [_place.name, _place.center, _place.levels])

	for index in side * side:
		@warning_ignore("integer_division")
		var coords: Vector2i = middle + Vector2i(index % side - rings, index / side - rings)
		var chunk_view: WildsChunkView = WildsChunkView.build(
			WildsChunkBuilder.build(_terrain, coords)
		)

		add_child(chunk_view)
		_chunk_views.append(chunk_view)

	_dress_rings()
	_people(PostGarrison.new(), WildsPlace.Kind.POST)
	_people(VillageFolk.new(), WildsPlace.Kind.VILLAGE)


## A gente do lugar: os soldados do posto, o povo da vila.
func _people(crew: PlaceCrew, kind: WildsPlace.Kind) -> void:
	crew.places = PlaceCrew.places_of(kind, _terrain.clearing.pads.places)
	crew.listener = _camera
	crew.ground = _terrain.height_at
	add_child(crew)
	crew.look_around()


func _process(delta: float) -> void:
	_clock += delta
	_show_view(mini(int(_clock / VIEW_SECONDS), _views.size() - 1))

	if _measured < _shown and _clock - _shown * VIEW_SECONDS > MEASURE_AT:
		_measured = _shown
		_measure()


func _show_view(index: int) -> void:
	var in_meters: bool
	var view: Array
	var unit: float

	if index == _shown:
		return

	in_meters = VIEWS_IN_METERS.has(_views[index])
	view = VIEWS_IN_METERS[_views[index]] if in_meters else VIEWS[_views[index]]
	unit = 1.0 if in_meters else _place.core_half
	_shown = index
	_camera.look_at_from_position(_spot(view[0] * unit), _spot(view[1] * unit))
	_dress_rings()


## Sombra, copa e chão miúdo de cada pedaço pela distância até a câmera, como o WildsStreamer faz no
## jogo: sem isto a conta da placa sai muito maior que a do jogo.
func _dress_rings() -> void:
	var eye: Vector2i = WildsChunk.coords_of(_camera.position.x, _camera.position.z)

	for chunk_view in _chunk_views:
		var away: Vector2i = (chunk_view.chunk.coords - eye).abs()
		var rings: int = maxi(away.x, away.y)

		chunk_view.set_shadowed(rings <= SHADOW_RINGS)
		chunk_view.set_crown(WildsThinCrown.use_at(rings))
		chunk_view.show_ground_plants(rings <= WildsStreamer.GROUND_RINGS)


## O que a placa desenha nesta vista, com sombra e pré-passe.
func _measure() -> void:
	var draws: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	var triangles: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
	)

	print("SHOT MEASURE %s draws=%d triangles=%d" % [_views[_shown], draws, triangles])


## Ponto do mundo a partir do centro do lugar, em metros: para fora do portão principal (x), de
## lado (y) e para cima (z, somado à altura do olho).
func _spot(offset: Vector3) -> Vector3:
	var gate: Vector2 = WildsPlacePlan.side_toward(_place, Vector2.ZERO)
	var flat: Vector2 = _place.center + gate * offset.x + gate.orthogonal() * offset.y
	var ground: float = _terrain.height_at(flat.x, flat.y)

	return Vector3(flat.x, ground + EYE_HEIGHT + offset.z, flat.y)


func _find_place(wanted: String) -> WildsPlace:
	var places: Array[WildsPlace] = _terrain.clearing.pads.places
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
