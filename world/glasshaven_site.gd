class_name GlasshavenSite
extends RefCounted
## Onde fica a rua de Glasshaven (a cidade grande do plano do andar 1) e o que o gerador dela gravou
## (tools_src/build_glasshaven.py -> art/glasshaven/plan.json): a grade do chão do mundo por baixo,
## lanternas, chaminés e o meio da rua. Os pontos são locais: zero no meio do portão sul, na altura
## do chão dele. Só lê; pode ser chamado de qualquer thread.

const PLAN_PATH: String = "res://art/glasshaven/plan.json"
const TOWN: String = "Big city"
## O portão sul no mundo (x, z), na linha do muro da cidade.
const GATE: Vector2 = Vector2(3650.0, -3304.0)
## O trecho feito à mão, com o morro em volta (local: x e z). Aqui o gerador de quarteirão não põe
## nada e o chão é relva, não terra batida.
const REGION: Rect2 = Rect2(-52.0, -132.0, 124.0, 130.0)
const PAVED: Rect2 = Rect2(-54.0, -100.0, 106.0, 106.0)
## Metade do muro novo; o antigo continua daí para fora.
const WALL_HALF: float = 50.0
## A borda do morro volta à terra batida da cidade em tantos metros.
const GRASS_FADE: float = 6.0

static var _document: Dictionary = {}
static var _lock: Mutex = Mutex.new()


static func document() -> Dictionary:
	_lock.lock()

	if _document.is_empty():
		_document = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))

	_lock.unlock()

	return _document


## Os pontos de um tipo (lamps, smoke, fires, water) de todas as peças, na ordem do gerador.
static func spots_of(kind: String) -> Array[Vector3]:
	var found: Array[Vector3] = []

	for piece: Dictionary in document()["pieces"].values():
		found.append_array(piece.get(kind, []).map(_to_point))

	return found


## O meio da rua, do portão ao largo.
static func street() -> Array[Vector3]:
	var found: Array[Vector3] = []

	found.assign(document()["street"].map(_to_point))

	return found


## A cidade dela entre os lugares do andar, já com o chão montado (null noutro andar).
static func place_among(places: Array[WildsPlace]) -> WildsPlace:
	for place in places:
		if place.layout is WildsHavenLayout:
			return place

	return null


static func region() -> Rect2:
	return Rect2(REGION.position + GATE, REGION.size)


## A rua, os muros e o pé deles por fora: aqui a cratera não abre.
static func paved() -> Rect2:
	return Rect2(GATE + PAVED.position, PAVED.size)


static func to_local(spot: Vector2) -> Vector2:
	return spot - GATE


static func _to_point(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])
