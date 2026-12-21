class_name WildsRoadMap
extends RefCounted
## As estradas (WildsRoads) medidas numa grade de 1 m, uma vez só: em cada ponto, quantos metros
## faltam para a borda da pista (negativo dentro dela), quantos metros para o lado do meio ela está
## e quantos metros já correram desde a boca da vila. O shader do chão lê a imagem (art/shaders/
## wilds_ground_color.gdshaderinc, pelos globais road_map e road_rect) e pinta a pista, os sulcos e
## a beira; o WildsGrass lê daqui onde a relva para e onde ela fica baixa.

const CELL: float = 1.0
## Mais longe que isso da borda já não há estrada: é o valor do resto da grade.
const REACH: float = 4.0
const MAP_GLOBAL: StringName = &"road_map"
const RECT_GLOBAL: StringName = &"road_rect"
## As ruas do lugar do plano (cidade, vila) mais perto do jogador: uma segunda grade, porque os
## lugares ficam a quilômetros uns dos outros e das estradas da vila inicial.
const PLACE_MAP_GLOBAL: StringName = &"place_map"
const PLACE_RECT_GLOBAL: StringName = &"place_rect"

## Canto e tamanho da grade no mundo (x, z).
var area: Rect2
var image: Image

var _texture: ImageTexture


## roads com pelo menos uma estrada.
static func measure(roads: WildsRoads) -> WildsRoadMap:
	var map: WildsRoadMap = WildsRoadMap.new()
	var bounds: Rect2 = roads.bounds().grow(REACH)
	var corner: Vector2 = bounds.position.floor()
	var size: Vector2i = Vector2i((bounds.end - corner).ceil()) + Vector2i.ONE

	map.area = Rect2(corner, Vector2(size))
	map.image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBAH)
	map.image.fill(Color(REACH, 0.0, 0.0, 0.0))

	for segment in roads.segment_count():
		map._measure_segment(roads, segment)

	return map


## Entrega as estradas do mundo aberto ao shader do chão; sem estradas (null), nenhuma é pintada.
## Mundo novo: some a rua do lugar que estava na cena.
static func show_on_ground(map: WildsRoadMap) -> void:
	_show(map, MAP_GLOBAL, RECT_GLOBAL)
	show_place(null)


## Entrega ao shader do chão as ruas do lugar que está entrando na cena.
static func show_place(map: WildsRoadMap) -> void:
	_show(map, PLACE_MAP_GLOBAL, PLACE_RECT_GLOBAL)


static func _show(map: WildsRoadMap, map_global: StringName, rect_global: StringName) -> void:
	var rect: Vector4 = Vector4.ZERO
	var texture: ImageTexture = null

	if map != null:
		rect = Vector4(map.area.position.x, map.area.position.y, map.area.size.x, map.area.size.y)
		texture = map.ground_texture()

	RenderingServer.global_shader_parameter_set(map_global, texture)
	RenderingServer.global_shader_parameter_set(rect_global, rect)


## A textura da grade (a mesma sempre: o global do shader não segura a referência dela).
func ground_texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(image)

	return _texture


## x = metros até a borda da pista (negativo dentro), y = metros do meio para o lado, z = metros
## desde a boca da estrada. Fora da grade, longe de qualquer pista.
func spot_at(x: float, z: float) -> Vector3:
	var grid: Vector2 = (Vector2(x, z) - area.position) / CELL
	var cell: Vector2i = Vector2i(grid.floor())
	var share: Vector2 = grid - Vector2(cell)
	var near_row: Color
	var far_row: Color
	var found: Color

	if not Rect2i(Vector2i.ZERO, image.get_size() - Vector2i.ONE).has_point(cell):
		return Vector3(REACH, 0.0, 0.0)

	near_row = image.get_pixelv(cell).lerp(image.get_pixelv(cell + Vector2i.RIGHT), share.x)
	far_row = image.get_pixelv(cell + Vector2i.DOWN).lerp(
		image.get_pixelv(cell + Vector2i.ONE), share.x
	)
	found = near_row.lerp(far_row, share.y)

	return Vector3(found.r, found.g, found.b)


func _measure_segment(roads: WildsRoads, segment: int) -> void:
	var box: Rect2 = roads.segment_bounds(segment).grow(REACH)
	var limit: Vector2i = image.get_size() - Vector2i.ONE
	var first: Vector2i = Vector2i(((box.position - area.position) / CELL).floor())
	var last: Vector2i = Vector2i(((box.end - area.position) / CELL).ceil())
	var span: Vector2i

	first = first.clamp(Vector2i.ZERO, limit)
	last = last.clamp(Vector2i.ZERO, limit)
	span = last - first + Vector2i.ONE

	for index in span.x * span.y:
		@warning_ignore("integer_division")
		var cell: Vector2i = first + Vector2i(index % span.x, index / span.x)
		var spot: Vector3 = roads.measure(area.position + Vector2(cell) * CELL, segment)

		if spot.x < image.get_pixelv(cell).r:
			image.set_pixelv(cell, Color(spot.x, spot.y, spot.z, 0.0))
