class_name WildsChunkBuilder
extends RefCounted
## Calcula um pedaço do mundo gerado a partir do relevo: alturas, malha do chão (com normais e
## cores que casam com os vizinhos na emenda), fita de água dos rios e lagos, plantas e bichos.
## Puro: só lê o WildsTerrain e devolve um WildsChunk; pode rodar fora da thread principal.

const MEADOW_GRASS: Color = Color(0.36, 0.66, 0.2)
const FOREST_GRASS: Color = Color(0.17, 0.42, 0.17)
const HIGHLAND_GRASS: Color = Color(0.5, 0.57, 0.34)
## Cor média do gramado da vila (T_Lawn_BaseColor.png): emenda sem costura com fazenda e ruínas.
const TOWN_LAWN_GRASS: Color = Color(0.46, 0.63, 0.39)
## A relva fica mais amarelada no calor e mais azulada no frio.
const WARM_TINT: Color = Color(1.1, 1.04, 0.78)
const COLD_TINT: Color = Color(0.86, 1.0, 1.06)
const SHORE_SAND: Color = Color(0.72, 0.64, 0.46)
## Cor de terra batida das estradas que saem da vila para o mundo gerado.
const ROAD_DIRT: Color = Color(0.66, 0.53, 0.37)
## A margem vira areia até esta altura acima da água.
const SHORE_HEIGHT: float = 0.7
const LAKE_SIDES: int = 20
const PADDED_SAMPLES: int = WildsChunk.SAMPLES_PER_SIDE + 2
## Quanto a colisão do pedaço afunda num recorte (abaixo de qualquer cratera do BlastGround).
const CUTOUT_COLLISION_DROP: float = 12.0


static func build(terrain: WildsTerrain, coords: Vector2i) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(coords)
	var padded: PackedFloat32Array = _padded_heights(terrain, coords)
	var chunk_area: Rect2 = chunk.area()
	var water_strips: PackedFloat32Array = terrain.rivers.water_strips_in(chunk_area)

	_fill_ground(chunk, terrain, padded)
	_fill_triangles(chunk, terrain)
	_fill_collision(chunk, terrain)
	_fill_water(chunk, water_strips)
	WildsFlora.scatter(chunk, terrain)
	WildsFauna.scatter(chunk, terrain)

	return chunk


## Alturas do pedaço com uma fileira a mais em volta, amostradas pelo índice global do vértice:
## o vizinho calcula exatamente os mesmos números na emenda, altura e normal.
static func _padded_heights(terrain: WildsTerrain, coords: Vector2i) -> PackedFloat32Array:
	var padded: PackedFloat32Array = PackedFloat32Array()
	var first: Vector2i = coords * WildsChunk.CELLS_PER_SIDE - Vector2i.ONE

	padded.resize(PADDED_SAMPLES * PADDED_SAMPLES)

	for sample in padded.size():
		@warning_ignore("integer_division")
		var vertex: Vector2i = first + Vector2i(sample % PADDED_SAMPLES, sample / PADDED_SAMPLES)

		padded[sample] = terrain.height_at(vertex.x * WildsChunk.CELL, vertex.y * WildsChunk.CELL)

	return padded


static func _fill_ground(
	chunk: WildsChunk, terrain: WildsTerrain, padded: PackedFloat32Array
) -> void:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE

	chunk.heights.resize(samples * samples)
	chunk.vertices.resize(samples * samples)
	chunk.normals.resize(samples * samples)
	chunk.colors.resize(samples * samples)
	chunk.roads.resize(samples * samples)

	for sample in samples * samples:
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(sample % samples, sample / samples)
		var center: int = (cell.y + 1) * PADDED_SAMPLES + cell.x + 1
		var local: Vector2 = Vector2(cell) * WildsChunk.CELL
		var world_x: float = corner.x + local.x
		var world_z: float = corner.y + local.y
		var height: float = padded[center]
		var rise_x: float = padded[center + 1] - padded[center - 1]
		var rise_z: float = padded[center + PADDED_SAMPLES] - padded[center - PADDED_SAMPLES]
		var road_share: float = terrain.road_share_at(world_x, world_z)

		chunk.heights[sample] = height
		chunk.vertices[sample] = Vector3(local.x, height, local.y)
		chunk.normals[sample] = Vector3(-rise_x, 2.0 * WildsChunk.CELL, -rise_z).normalized()
		chunk.colors[sample] = ground_color(terrain, world_x, world_z, height)
		chunk.roads[sample] = int(road_share >= WildsRoads.GRASS_THRESHOLD)


## Cor do chão no ponto: relva do bioma, estrada de terra e, perto da água, areia (alfa = margem).
static func ground_color(terrain: WildsTerrain, x: float, z: float, height: float) -> Color:
	var water: float = terrain.water_level_at(x, z)
	var shore: float = 1.0 - smoothstep(0.0, SHORE_HEIGHT, height - water)
	var road: float = terrain.road_share_at(x, z)
	var base_grass: Color = grass_color(terrain, x, z)
	var dry_ground: Color = base_grass.lerp(ROAD_DIRT, road)
	var color: Color = dry_ground.lerp(SHORE_SAND, shore)

	color.a = shore

	return color


## Cor da relva no ponto pelo bioma e pelo clima (não olha os rios: serve ao relevo distante).
static func grass_color(terrain: WildsTerrain, x: float, z: float) -> Color:
	var lowland: Color = MEADOW_GRASS.lerp(FOREST_GRASS, terrain.forest_share(x, z))
	var grass: Color = lowland.lerp(HIGHLAND_GRASS, terrain.highland_share(x, z))
	var temperature: float = terrain.temperature_at(x, z)
	var tint: Color = WARM_TINT if temperature > 0.0 else COLD_TINT
	var natural: Color = grass * Color.WHITE.lerp(tint, absf(temperature))
	var share: float = 1.0 if terrain.clearing == null else terrain.clearing.wilds_share(x, z)
	var color: Color = TOWN_LAWN_GRASS.lerp(natural, share)

	color.a = 0.0

	return color


## Alturas da colisão, de metro em metro, tiradas da própria malha (o pé pisa no que se vê).
## No interior estrito de um recorte a colisão afunda para não disputar com o chão fixo.
static func _fill_collision(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var corner: Vector3 = chunk.origin()
	var clearing: WildsClearing = terrain.clearing

	chunk.collision_heights.resize(WildsChunk.COLLISION_SAMPLES * WildsChunk.COLLISION_SAMPLES)

	for sample in chunk.collision_heights.size():
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(
			sample % WildsChunk.COLLISION_SAMPLES, sample / WildsChunk.COLLISION_SAMPLES
		)
		var world_x: float = corner.x + cell.x
		var world_z: float = corner.z + cell.y
		var height: float = chunk.height_at(world_x, world_z)

		if clearing != null and clearing.is_strictly_in_cutout(world_x, world_z):
			height -= CUTOUT_COLLISION_DROP

		chunk.collision_heights[sample] = height


static func _fill_triangles(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var cells: int = WildsChunk.CELLS_PER_SIDE
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var clearing: WildsClearing = terrain.clearing
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE

	if clearing == null:
		_fill_full_triangles(chunk, cells, samples)

		return

	for cell in cells * cells:
		@warning_ignore("integer_division")
		var column: int = cell % cells
		@warning_ignore("integer_division")
		var row: int = cell / cells
		var cell_offset: Vector2 = (Vector2(column, row) + Vector2(0.5, 0.5)) * WildsChunk.CELL
		var cell_center: Vector2 = corner + cell_offset
		var vertex_corner: int = row * samples + column

		if clearing.is_in_cutout(cell_center.x, cell_center.y):
			continue

		(
			chunk
			. indices
			. append_array(
				[
					vertex_corner,
					vertex_corner + 1,
					vertex_corner + samples,
					vertex_corner + 1,
					vertex_corner + samples + 1,
					vertex_corner + samples,
				]
			)
		)


static func _fill_full_triangles(chunk: WildsChunk, cells: int, samples: int) -> void:
	chunk.indices.resize(cells * cells * 6)

	for cell in cells * cells:
		@warning_ignore("integer_division")
		var corner: int = (cell / cells) * samples + cell % cells

		chunk.indices[cell * 6] = corner
		chunk.indices[cell * 6 + 1] = corner + 1
		chunk.indices[cell * 6 + 2] = corner + samples
		chunk.indices[cell * 6 + 3] = corner + 1
		chunk.indices[cell * 6 + 4] = corner + samples + 1
		chunk.indices[cell * 6 + 5] = corner + samples


## Fita de água de cada trecho de rio e disco de cada lago, mais largos que o espelho d'água: o
## que sobra fica debaixo da margem.
static func _fill_water(chunk: WildsChunk, strips: PackedFloat32Array) -> void:
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	@warning_ignore("integer_division")
	var strip_count: int = strips.size() / WildsRivers.STRIP_FLOATS

	for strip_index in strip_count:
		var strip: PackedFloat32Array = strips.slice(
			strip_index * WildsRivers.STRIP_FLOATS, (strip_index + 1) * WildsRivers.STRIP_FLOATS
		)
		var start: Vector2 = Vector2(strip[0], strip[1]) - corner
		var finish: Vector2 = Vector2(strip[2], strip[3]) - corner

		if start.is_equal_approx(finish):
			_add_lake(chunk, start, strip[4] * WildsRivers.BANK_REACH, strip[6])
		else:
			_add_river_strip(chunk, [start, finish], strip)


static func _add_river_strip(
	chunk: WildsChunk, ends: Array[Vector2], strip: PackedFloat32Array
) -> void:
	var first: int = chunk.water_vertices.size()
	var start_side: Vector2 = Vector2(strip[8], strip[9]) * strip[4] * WildsRivers.BANK_REACH
	var finish_side: Vector2 = Vector2(strip[10], strip[11]) * strip[5] * WildsRivers.BANK_REACH
	var corners: Array[Vector2] = [
		ends[0] - start_side, ends[0] + start_side, ends[1] - finish_side, ends[1] + finish_side
	]

	chunk.water_vertices.append(Vector3(corners[0].x, strip[6], corners[0].y))
	chunk.water_vertices.append(Vector3(corners[1].x, strip[6], corners[1].y))
	chunk.water_vertices.append(Vector3(corners[2].x, strip[7], corners[2].y))
	chunk.water_vertices.append(Vector3(corners[3].x, strip[7], corners[3].y))
	chunk.water_indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])


static func _add_lake(chunk: WildsChunk, center: Vector2, radius: float, water: float) -> void:
	var first: int = chunk.water_vertices.size()

	chunk.water_vertices.append(Vector3(center.x, water, center.y))

	for side in LAKE_SIDES:
		var rim: Vector2 = center + Vector2.from_angle(TAU * side / LAKE_SIDES) * radius

		chunk.water_vertices.append(Vector3(rim.x, water, rim.y))
		chunk.water_indices.append_array(
			[first, first + 1 + side, first + 1 + (side + 1) % LAKE_SIDES]
		)
