class_name WildsPlacePlan
extends RefCounted
## Enche um pedaço com as peças dos lugares do plano do andar que o tocam (WildsPlace): cada tipo
## de lugar tem o gerador dele, que só põe o que cai no pedaço (WildsPlaceSink). Roda na thread que
## monta o pedaço; pedaço longe de todo miolo não custa mais que uma consulta à grade.

## Quanto uma peça pode passar do miolo (torre de canto, portão).
const REACH: float = 16.0

static var _models: Dictionary[String, Resource] = {}
static var _lock: Mutex = Mutex.new()


static func fill(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var area: Rect2 = chunk.area()
	var generators: Dictionary = _generators()

	if terrain.clearing == null:
		return

	for place: WildsPlace in terrain.clearing.pads.places_in(area):
		if place.core().grow(reach_of(place)).intersects(area):
			generators[place.kind].call(WildsPlaceSink.new(place, chunk, terrain))

	if terrain.clearing.outskirts != null:
		terrain.clearing.outskirts.fill(chunk, terrain)

	if terrain.has_arches:
		FarmBelts.fill(chunk, terrain)

	if chunk.places.is_empty():
		return

	load_parts(chunk.places.keys())

	for key: int in chunk.flora:
		_load_once(WildsChunkContent.MODEL_BY_KIND[WildsFlora.kind_of(key)])


## Só as peças do próprio lugar no pedaço, sem ler nada do disco (a silhueta de longe, TownSkyline).
static func fill_place(place: WildsPlace, chunk: WildsChunk, terrain: WildsTerrain) -> void:
	_generators()[place.kind].call(WildsPlaceSink.new(place, chunk, terrain))


## Lê do disco, na thread que chama, os modelos das peças.
static func load_parts(parts: Array) -> void:
	for part: int in parts:
		_load_part(WildsPlaceParts.spec_of(part))


## Até onde fora do miolo o gerador do lugar põe peças.
static func reach_of(place: WildsPlace) -> float:
	return REACH if place.layout == null else WildsVillagePlan.OUTSKIRTS


## O lado do miolo (direção de fora) virado para `target`: onde fica o portão principal.
static func side_toward(place: WildsPlace, target: Vector2) -> Vector2:
	var toward: Vector2 = target - place.center

	if absf(toward.x) > absf(toward.y):
		return Vector2(signf(toward.x), 0.0)

	return Vector2(0.0, signf(toward.y) if toward.y != 0.0 else 1.0)


## Lê do disco aqui, na thread, o que o pedaço vai mostrar (modelos, as texturas do muro, plantas):
## lido só na hora de desenhar, o primeiro de cada tipo travava o jogo.
static func _load_part(spec: Dictionary) -> void:
	var material: StringName = spec.get("material", &"")
	var textures: Array = WildsPlaceModels.TEXTURE_SOURCE_BY_MATERIAL.get(material, [])

	if spec.has("model"):
		_load_once(spec["model"])

	if spec.has("close"):
		_load_once(spec["close"])

	if spec.has("painted") and WildsPlaceShapes.is_sculpted(spec["painted"]):
		_load_once(WildsPlaceShapes.sculpted_path(spec["painted"]))

	if not textures.is_empty():
		_load_once(textures[0])

	for other: String in ["far", "distant"]:
		if spec.has(other):
			_load_part(WildsPlaceParts.spec_of(spec[other]))


static func _load_once(path: String) -> void:
	_lock.lock()

	if not _models.has(path):
		_models[path] = load(path)

	_lock.unlock()


static func _generators() -> Dictionary:
	return {
		WildsPlace.Kind.CITY_BIG: WildsPlaceTown.fill_city,
		WildsPlace.Kind.CITY_MEDIUM: WildsPlaceTown.fill_city,
		WildsPlace.Kind.VILLAGE: WildsPlaceVillage.fill,
		WildsPlace.Kind.POST: WildsPlacePost.fill,
		WildsPlace.Kind.POST_TAKEN: WildsPlacePost.fill_taken,
		WildsPlace.Kind.CAMP: WildsPlaceCamp.fill,
		WildsPlace.Kind.STRONGHOLD: WildsPlaceCamp.fill,
		# A masmorra é uma cena inteira (Dungeon), não peças por pedaço.
		WildsPlace.Kind.DUNGEON: func(_sink: WildsPlaceSink) -> void: pass,
	}
