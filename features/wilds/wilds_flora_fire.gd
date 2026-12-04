class_name WildsFloraFire
extends RefCounted
## O fogo que corre no chão queimando as plantas do mundo gerado (WildsBreakables.burn_at): cada
## célula que acende queima o que está encostado nela. O golpe de fogo só é montado onde há planta
## em volta: na explosão cheia três de cada quatro células que acendem já não têm nenhuma.

var _streamer: WildsStreamer
var _index_of: Callable
var _hit_plant: Callable


## index_of(WildsChunk) -> WildsFloraIndex do pedaço; hit_plant(conteúdo, chave, índice, golpe).
func _init(streamer: WildsStreamer, index_of: Callable, hit_plant: Callable) -> void:
	_streamer = streamer
	_index_of = index_of
	_hit_plant = hit_plant


## As células que o fogo do chão acendeu neste passo queimam as plantas de breakables.
static func burn_cells(
	world_points: PackedVector3Array, breakables: WildsBreakables, fire_cell: float
) -> void:
	for world_point in world_points:
		breakables.burn_at(world_point, fire_cell)


## As plantas a até reach metros de world_point queimam (as vizinhas da célula alcançam as mesmas:
## a que sumiu não é olhada de novo).
func burn_around(world_point: Vector3, reach: float) -> void:
	var center: Vector2 = Vector2(world_point.x, world_point.z)
	var hit: WildsFloraHit = null

	for view in _streamer.views_in(Rect2(center, Vector2.ZERO).grow(reach)):
		var content: WildsChunkContent = view.content()
		var index: WildsFloraIndex
		var plants: Array[Vector2i]

		if content == null or content.chunk() == null:
			continue

		index = _index_of.call(content.chunk())
		plants = index.plants_within(center, reach)

		if plants.is_empty():
			continue

		if hit == null:
			hit = WildsFloraHit.new(Impact.new(world_point, Vector3.DOWN, reach, 0.0), reach)

		_burn_plants(content, plants, hit)
		index.forget_gone(content, plants, center, reach)


func _burn_plants(content: WildsChunkContent, plants: Array[Vector2i], hit: WildsFloraHit) -> void:
	for plant in plants:
		_hit_plant.call(content, plant.x, plant.y, hit)
