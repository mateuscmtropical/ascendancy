extends Node3D
## Palco leve para ver um lugar do plano do andar (cidade, vila, posto, acampamento, forte): monta
## só os pedaços em volta da câmera (chão, plantas e as peças do lugar), com sol e céu simples, sem
## relva, bichos nem o resto do mundo aberto, para o print sair também pelo Vulkan por software.
## Argumentos (depois de --): --place=<pedaço do nome ou índice> [--view=gate|inside|above|street]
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
	"gate": [Vector3(1.55, 0.25, 0.0), Vector3(0.0, 0.0, 0.08)],
	"inside": [Vector3(0.55, 0.12, 0.0), Vector3(-0.4, 0.0, 0.05)],
	"above": [Vector3(1.5, 0.9, 1.3), Vector3(0.0, 0.0, 0.0)],
	"sentries": [Vector3(1.2, 0.0, 0.03), Vector3(1.03, 0.0, 0.0)],
	"drill": [Vector3(0.5, 0.0, -0.36), Vector3(0.4, -0.01, -0.45)],
	"street": [Vector3(0.5, 0.0, 0.0), Vector3(0.0, 0.0, 0.0)],
}

## Guardado: os soldados perguntam a altura do chão a ele.
var _terrain: WildsTerrain

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	var world_seed: int = int(_argument(SEED_ARGUMENT, str(Wilds.DEFAULT_SEED)))
	var terrain: WildsTerrain = WildsTerrain.new(world_seed, 0, null)
	var place: WildsPlace = _find_place(terrain, _argument(PLACE_ARGUMENT, "0"))
	var view: Array = VIEWS[_argument(VIEW_ARGUMENT, "gate")]
	var rings: int = int(_argument(RINGS_ARGUMENT, "3"))
	var eye: Vector3 = _spot(terrain, place, view[0], EYE_HEIGHT)
	var target: Vector3 = _spot(terrain, place, view[1], EYE_HEIGHT)
	var side: int = rings * 2 + 1
	var middle: Vector2i = Vector2i((Vector2(eye.x, eye.z) / WildsChunk.SIZE).floor())

	WildsFarGrass.open_world(world_seed, terrain.clearing)
	_camera.look_at_from_position(eye, target)
	print("PLACE %s center=%s floor=%s eye=%s" % [place.name, place.center, place.levels, eye])

	for index in side * side:
		@warning_ignore("integer_division")
		var coords: Vector2i = middle + Vector2i(index % side - rings, index / side - rings)
		var chunk_view: WildsChunkView = WildsChunkView.build(
			WildsChunkBuilder.build(terrain, coords)
		)

		add_child(chunk_view)
		chunk_view.set_shadowed(true)

	_garrison(terrain)


## Os soldados do posto, se o lugar é um que os bandidos não tomaram.
func _garrison(terrain: WildsTerrain) -> void:
	var garrison: PostGarrison = PostGarrison.new()

	garrison.posts = PostGarrison.held_posts(terrain.clearing.pads.places)
	garrison.listener = _camera
	_terrain = terrain
	garrison.ground = terrain.height_at
	add_child(garrison)
	garrison.look_around()


## Ponto do mundo a partir do centro do lugar: `share` em partes da metade do miolo, medido para
## fora do portão principal (x), de lado (z) e para cima (y, somado à altura do olho).
func _spot(terrain: WildsTerrain, place: WildsPlace, share: Vector3, lift: float) -> Vector3:
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var flat: Vector2 = (
		place.center + (gate * share.x + gate.orthogonal() * share.z) * place.core_half
	)
	var ground: float = terrain.height_at(flat.x, flat.y)

	return Vector3(flat.x, ground + lift + share.y * place.core_half, flat.y)


func _find_place(terrain: WildsTerrain, wanted: String) -> WildsPlace:
	var places: Array[WildsPlace] = terrain.clearing.pads.places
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
