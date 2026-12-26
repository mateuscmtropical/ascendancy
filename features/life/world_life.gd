class_name WorldLife
extends Node3D
## Bichos e folhas que dão vida ao mundo em volta do foco do WildsStreamer: borboletas de dia
## (ButterflySwarm), revoadas cruzando o céu (BirdFlock) e folhas e pétalas caindo das copas mais
## perto (LeafFall, copas em TreeCrowns). Tudo cosmético, só no cliente.
## Quem cria passa `streamer` e `day_night` antes de pôr na cena e repassa os pedaços que entram e
## saem (add_chunk, remove_chunk; pode ser antes de pôr na cena); árvores da vila entram por
## add_town_trees.

const FLOCK_COUNT: int = 2

var streamer: WildsStreamer
var day_night: DayNightCycle
var crowns: TreeCrowns = TreeCrowns.new()

var _butterflies: ButterflySwarm = ButterflySwarm.new()
var _leaves: LeafFall = LeafFall.new()
var _flocks: Array[BirdFlock] = []
var _last_focus: Node3D
var _has_focus: bool = false


func _ready() -> void:
	_butterflies.name = "Butterflies"
	_butterflies.day_night = day_night
	add_child(_butterflies)
	_leaves.name = "FallingLeaves"
	_leaves.crowns = crowns
	add_child(_leaves)

	for index in FLOCK_COUNT:
		_add_flock(index)


func _process(_delta: float) -> void:
	var focus: Node3D = streamer.focus if streamer else null

	if _has_focus and focus == _last_focus:
		return

	_has_focus = true
	_last_focus = focus
	_butterflies.focus = focus
	_leaves.focus = focus

	for flock in _flocks:
		flock.focus = focus


func add_chunk(chunk: WildsChunk) -> void:
	crowns.add_chunk(chunk)


func remove_chunk(coords: Vector2i) -> void:
	crowns.remove_chunk(coords)


func add_town_trees(trees: Node3D) -> void:
	crowns.add_town_trees(trees)


func _add_flock(index: int) -> void:
	var flock: BirdFlock = BirdFlock.new()

	flock.name = "BirdFlock%d" % index
	flock.day_night = day_night
	_flocks.append(flock)
	add_child(flock)
