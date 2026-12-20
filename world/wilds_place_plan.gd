class_name WildsPlacePlan
extends RefCounted
## Enche um pedaço com as peças dos lugares do plano do andar que o tocam (WildsPlace): cada tipo
## de lugar tem o gerador dele, que só põe o que cai no pedaço (WildsPlaceSink). Roda na thread que
## monta o pedaço; pedaço longe de todo miolo não custa mais que uma consulta à grade.

## Quanto uma peça pode passar do miolo (torre de canto, portão).
const REACH: float = 16.0

static var _models: Dictionary[int, Resource] = {}
static var _lock: Mutex = Mutex.new()


static func fill(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var area: Rect2 = chunk.area()
	var generators: Dictionary = _generators()

	if terrain.clearing == null:
		return

	for place: WildsPlace in terrain.clearing.pads.places_in(area):
		if place.core().grow(reach_of(place)).intersects(area):
			generators[place.kind].call(WildsPlaceSink.new(place, chunk, terrain))

	for part: int in chunk.places:
		_load_model(part)


## Até onde fora do miolo o gerador do lugar põe peças.
static func reach_of(place: WildsPlace) -> float:
	return REACH if place.layout == null else WildsVillagePlan.OUTSKIRTS


## O lado do miolo (direção de fora) virado para `target`: onde fica o portão principal.
static func side_toward(place: WildsPlace, target: Vector2) -> Vector2:
	var toward: Vector2 = target - place.center

	if absf(toward.x) > absf(toward.y):
		return Vector2(signf(toward.x), 0.0)

	return Vector2(0.0, signf(toward.y) if toward.y != 0.0 else 1.0)


## Lê do disco aqui, na thread, o modelo que o pedaço vai mostrar: lido só na hora de desenhar, a
## primeira casa de cada tipo travava o jogo.
static func _load_model(part: int) -> void:
	_lock.lock()

	if WildsPlaceParts.SPECS[part].has("model") and not _models.has(part):
		_models[part] = load(WildsPlaceParts.SPECS[part]["model"])

	_lock.unlock()


static func _generators() -> Dictionary:
	return {
		WildsPlace.Kind.CITY_BIG: WildsPlaceTown.fill_city,
		WildsPlace.Kind.CITY_MEDIUM: WildsPlaceTown.fill_city,
		WildsPlace.Kind.VILLAGE: WildsPlaceVillage.fill,
		WildsPlace.Kind.POST: WildsPlacePost.fill,
		WildsPlace.Kind.POST_TAKEN: WildsPlacePost.fill_taken,
		WildsPlace.Kind.CAMP: WildsPlaceCamp.fill,
		WildsPlace.Kind.STRONGHOLD: WildsPlaceCamp.fill_stronghold,
		# A masmorra é uma cena inteira (Dungeon), não peças por pedaço.
		WildsPlace.Kind.DUNGEON: func(_sink: WildsPlaceSink) -> void: pass,
	}
