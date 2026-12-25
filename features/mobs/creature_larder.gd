class_name CreatureLarder
extends RefCounted
## O que cada bicho lê do disco (modelo, clipes de golpe e vozes), pedido numa thread enquanto o
## bando ainda está longe. Lido na hora de nascer, o primeiro lobo, goblin ou javali parava o jogo
## por 90 ms, e o primeiro rosnado de cada um parava de novo. Tudo fica guardado: load() devolve o
## que já está na mão.

const HEAVY: PackedStringArray = ["glb", "gltf", "res", "tres", "png"]

static var _kept: Dictionary[String, Resource] = {}
static var _on_the_way: Array[String] = []
static var _ordered: Dictionary[Creature.Species, bool] = {}


## Pede tudo da espécie, uma vez só.
static func order(species: Creature.Species) -> void:
	if _ordered.has(species):
		return

	_ordered[species] = true

	for path in paths_of(species):
		if not _kept.has(path) and not path in _on_the_way:
			ResourceLoader.load_threaded_request(path)
			_on_the_way.append(path)


## Guarda um dos que chegaram; chamado a cada quadro, para a sombra de um modelo (SingleShadow) não
## cair no mesmo quadro de outro.
static func collect() -> void:
	for path in _on_the_way:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue

		_on_the_way.erase(path)
		_kept[path] = ResourceLoader.load_threaded_get(path)

		if _kept[path] is PackedScene:
			SingleShadow.prepare(_kept[path])

		return


## Ainda falta chegar algo?
static func is_waiting() -> bool:
	return not _on_the_way.is_empty()


## Os arquivos pesados da espécie. A cena com script não vai para a thread (o GDScript às vezes não
## compila lá): vai o que ela usa, e ela abre em um instante na hora de nascer.
static func paths_of(species: Creature.Species) -> PackedStringArray:
	var model: String = CreatureBody.model_path_for(species)
	var paths: PackedStringArray = _parts_of(model) if model.ends_with(".tscn") else [model]
	var book: Dictionary = ArtBook.BOOK_BY_SPECIES.get(species, {})

	if book.has("baked"):
		paths.append(ArtBody.BAKED % book["baked"])

	paths.append_array(CreatureVoice.paths_of(species))

	return Array(paths).filter(ResourceLoader.exists)


static func _parts_of(scene: String) -> PackedStringArray:
	var parts: PackedStringArray = []

	for part in ResourceLoader.get_dependencies(scene):
		var path: String = part.get_slice("::", part.get_slice_count("::") - 1)

		if path.get_extension() in HEAVY:
			parts.append(path)

	return parts
