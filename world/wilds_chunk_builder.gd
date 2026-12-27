class_name WildsChunkBuilder
extends RefCounted
## Calcula um pedaço do mundo gerado a partir do relevo: alturas, malha do chão (com normais e
## cores que casam com os vizinhos na emenda), fita de água dos rios e lagos, plantas e bichos.
## Puro: só lê o WildsTerrain e devolve um WildsChunk; pode rodar fora da thread principal.

const MEADOW_GRASS: Color = Color(0.37, 0.6, 0.25)
const FOREST_GRASS: Color = Color(0.17, 0.42, 0.17)
const HIGHLAND_GRASS: Color = Color(0.42, 0.58, 0.3)
## Cor média do gramado da vila (T_Lawn_BaseColor.png): emenda sem costura com fazenda e ruínas.
const TOWN_LAWN_GRASS: Color = Color(0.46, 0.63, 0.39)
## A relva fica mais amarelada no calor e mais azulada no frio.
const WARM_TINT: Color = Color(1.07, 1.03, 0.9)
const COLD_TINT: Color = Color(0.86, 1.0, 1.06)
## Tinta por vértice, só na margem. Não altera altura, água nem a máscara de relva.
const BANK_PAINT: RiverbankPaint = preload("res://art/materials/riverbank_paint.tres")
## Terra batida do miolo dos lugares do plano (cidades, postos, acampamentos): sem calçamento por
## enquanto (decisão do dono). O alfa fica acima do limite da relva e das miudezas (0,3) e abaixo
## do chão molhado (WildsChunk.WET_SHORE): nada nasce ali e o chão sai liso nesta cor.
const PACKED_EARTH: Color = Color(0.52, 0.42, 0.29)
const PACKED_EARTH_ALPHA: float = 0.9
## A margem vira areia até esta altura acima da água.
const SHORE_HEIGHT: float = 0.7
const LAKE_SIDES: int = 40
## Lados da meia-lua de água na nascente.
const SOURCE_CAP_STEPS: int = 8
const PADDED_SAMPLES: int = WildsChunk.SAMPLES_PER_SIDE + 2
## Quanto a colisão do pedaço afunda num recorte (abaixo de qualquer cratera do BlastGround).
const CUTOUT_COLLISION_DROP: float = 12.0
## Sombra de contato sob copas e moitas: escurece e puxa levemente para húmus sem virar estrada.
## Em chão manso a diagonal da célula é sempre a mesma: só muda com esta folga (m).
const SAME_HEIGHT: float = 0.3

const CANOPY_SHADE_COLOR: Color = Color(0.14, 0.23, 0.1)
const CANOPY_MAX_SHADE: float = 0.48
const CANOPY_SHORE_LIMIT: float = 0.3
## Raio base (m) e força máxima da sombra de contato por espécie.
const CANOPY_SHADE_BY_KIND: Dictionary[WildsFlora.Kind, Vector2] = {
	WildsFlora.Kind.OLD_TREE_WIDE: Vector2(6.5, 0.44),
	WildsFlora.Kind.OLD_TREE_TALL: Vector2(6.2, 0.42),
	WildsFlora.Kind.BROADLEAF_ROUND: Vector2(4.8, 0.36),
	WildsFlora.Kind.BROADLEAF_TALL: Vector2(4.8, 0.36),
	WildsFlora.Kind.BROADLEAF_SLIM: Vector2(4.4, 0.34),
	WildsFlora.Kind.BROADLEAF_FULL: Vector2(5.0, 0.38),
	WildsFlora.Kind.BROADLEAF_WIDE: Vector2(5.2, 0.38),
	WildsFlora.Kind.APPLE_TREE: Vector2(4.4, 0.34),
	WildsFlora.Kind.ORANGE_TREE: Vector2(4.4, 0.34),
	WildsFlora.Kind.BLOOM_TREE: Vector2(4.8, 0.36),
	WildsFlora.Kind.TIER_TREE_WIDE: Vector2(5.0, 0.38),
	WildsFlora.Kind.TIER_TREE_BENT: Vector2(4.4, 0.34),
	WildsFlora.Kind.PINE_FULL: Vector2(4.2, 0.34),
	WildsFlora.Kind.PINE_MEDIUM: Vector2(4.2, 0.34),
	WildsFlora.Kind.PINE_SLIM: Vector2(3.8, 0.32),
	WildsFlora.Kind.PALM: Vector2(4.0, 0.3),
	WildsFlora.Kind.BUSH: Vector2(2.4, 0.24),
	WildsFlora.Kind.FLOWER_BUSH: Vector2(2.4, 0.24),
	WildsFlora.Kind.BERRY_BUSH: Vector2(2.4, 0.24),
	WildsFlora.Kind.ROCK: Vector2(2.2, 0.2),
}


static func build(terrain: WildsTerrain, coords: Vector2i) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(coords)
	var padded: PackedFloat32Array = _padded_heights(terrain, coords)
	var chunk_area: Rect2 = chunk.area()
	var water_strips: PackedFloat32Array = terrain.rivers.water_strips_in(chunk_area)

	_fill_ground(chunk, terrain, padded)
	_fill_triangles(chunk, terrain)
	_fill_collision(chunk, terrain)
	_fill_water(chunk, water_strips)
	_fill_great_lake(chunk, terrain.great_lake)
	WildsWaterProfile.sample_floor(chunk, terrain.height_at)
	WildsFlora.scatter(chunk, terrain)
	WildsPlacePlan.fill(chunk, terrain)
	apply_canopy_shade(chunk)

	return chunk


## Escurece suavemente os vértices internos sob árvores, arbustos e pedras (sombra de contato).
## Mantém intactos os vértices da borda (emenda exata entre pedaços), estradas e areia de margem.
static func apply_canopy_shade(chunk: WildsChunk) -> void:
	var shade: PackedFloat32Array = canopy_shade_of(chunk)
	var has_roads: bool = not chunk.roads.is_empty()

	for vertex in shade.size():
		var amount: float = shade[vertex]
		var base: Color
		var tinted: Color

		if amount <= 0.0:
			continue

		if has_roads and chunk.roads[vertex] > 0:
			continue

		base = chunk.colors[vertex]

		if base.a >= CANOPY_SHORE_LIMIT:
			continue

		tinted = base.lerp(CANOPY_SHADE_COLOR, amount)
		tinted.a = base.a
		chunk.colors[vertex] = tinted


## Peso de sombra de contato (0..CANOPY_MAX_SHADE) por vértice interno do pedaço.
static func canopy_shade_of(chunk: WildsChunk) -> PackedFloat32Array:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var shade: PackedFloat32Array = PackedFloat32Array()

	shade.resize(samples * samples)
	shade.fill(0.0)

	for key: int in chunk.flora:
		var kind: WildsFlora.Kind = WildsFlora.kind_of(key)
		var spec: Vector2

		if not CANOPY_SHADE_BY_KIND.has(kind):
			continue

		spec = CANOPY_SHADE_BY_KIND[kind]
		_accumulate_species_shade(shade, chunk.flora[key], spec)

	return shade


static func _accumulate_species_shade(
	shade: PackedFloat32Array, transforms: PackedFloat32Array, spec: Vector2
) -> void:
	@warning_ignore("integer_division")
	var plant_count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS

	for plant_index in plant_count:
		var start: int = plant_index * WildsChunk.TRANSFORM_FLOATS
		var origin_x: float = transforms[start + WildsFlora.ORIGIN_X]
		var origin_z: float = transforms[start + WildsFlora.ORIGIN_Z]
		var scale_x: float = Vector2(transforms[start], transforms[start + 8]).length()
		var radius: float = spec.x * maxf(scale_x, 0.5)

		_stamp_shade_ring(shade, Vector2(origin_x, origin_z), radius, spec.y)


static func _stamp_shade_ring(
	shade: PackedFloat32Array, center: Vector2, radius: float, strength: float
) -> void:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var max_inner: int = samples - 2
	var min_col: int = clampi(floori((center.x - radius) / WildsChunk.CELL), 1, max_inner)
	var max_col: int = clampi(ceili((center.x + radius) / WildsChunk.CELL), 1, max_inner)
	var min_row: int = clampi(floori((center.y - radius) / WildsChunk.CELL), 1, max_inner)
	var max_row: int = clampi(ceili((center.y + radius) / WildsChunk.CELL), 1, max_inner)
	var span_x: int = max_col - min_col + 1
	var span_z: int = max_row - min_row + 1

	for offset in span_x * span_z:
		@warning_ignore("integer_division")
		var col: int = min_col + offset % span_x
		@warning_ignore("integer_division")
		var row: int = min_row + offset / span_x
		var point: Vector2 = Vector2(col, row) * WildsChunk.CELL
		var distance: float = point.distance_to(center)
		var vertex: int
		var falloff: float

		if distance >= radius:
			continue

		vertex = row * samples + col
		falloff = 1.0 - smoothstep(0.0, radius, distance)
		shade[vertex] = minf(CANOPY_MAX_SHADE, shade[vertex] + strength * falloff)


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


## Cor do chão no ponto: relva do bioma e, perto da água, areia (alfa = margem). A estrada quem
## pinta é o shader do chão (WildsRoadMap).
static func ground_color(terrain: WildsTerrain, x: float, z: float, height: float) -> Color:
	var water: float = terrain.water_level_at(x, z)
	var shore: float = 1.0 - smoothstep(0.0, SHORE_HEIGHT, height - water)
	var color: Color = grass_color(terrain, x, z)

	if shore > 0.0:
		color = BANK_PAINT.blend_at(color, x, z, shore)

	var earth: float = 0.0 if terrain.clearing == null else terrain.clearing.pads.earth_share(x, z)

	if terrain.clearing != null and terrain.clearing.outskirts != null:
		earth = maxf(earth, terrain.clearing.outskirts.earth_share(x, z))

	if terrain.has_arches:
		earth = maxf(earth, AnchorGround.trodden_share(x, z))

	var bare: float = maxf(color.a, earth * PACKED_EARTH_ALPHA)

	color = color.lerp(PACKED_EARTH, earth)
	color.a = bare

	return color


## Cor da relva no ponto pelo bioma e pelo clima (não olha os rios: serve ao relevo distante).
static func grass_color(terrain: WildsTerrain, x: float, z: float) -> Color:
	var lowland: Color = MEADOW_GRASS.lerp(FOREST_GRASS, terrain.forest_share(x, z))
	var grass: Color = lowland.lerp(HIGHLAND_GRASS, terrain.highland_share(x, z))
	var temperature: float = terrain.temperature_at(x, z)
	var tint: Color = WARM_TINT if temperature > 0.0 else COLD_TINT
	var worn: float = WornGround.share(x, z) * (1.0 - terrain.forest_share(x, z))
	var natural: Color = (grass * Color.WHITE.lerp(tint, absf(temperature))).lerp(
		WornGround.EARTH, worn
	)
	var share: float = 1.0 if terrain.clearing == null else terrain.clearing.share_beyond_town(x, z)
	var color: Color = TOWN_LAWN_GRASS.lerp(natural, share)

	color.a = worn * share * PACKED_EARTH_ALPHA

	if terrain.clearing != null and terrain.clearing.outskirts != null:
		color = terrain.clearing.outskirts.painted(x, z, color)

	if WestfoldSite.is_near(x, z) and WestfoldSite.is_on(terrain.floor_index, terrain.clearing):
		return WestfoldSite.painted(x, z, color)

	return FarmBelts.painted(x, z, color) if terrain.has_arches else color


## Alturas da colisão, de metro em metro, tiradas da própria malha (o pé pisa no que se vê).
## No interior estrito de um recorte a colisão afunda para não disputar com o chão fixo.
static func _fill_collision(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var corner: Vector3 = chunk.origin()
	var clearing: WildsClearing = terrain.clearing
	var has_mouths: bool = terrain.has_arches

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
		elif has_mouths and BossGround.is_open(world_x, world_z):
			height = NAN

		chunk.collision_heights[sample] = height


static func _fill_triangles(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var cells: int = WildsChunk.CELLS_PER_SIDE
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var clearing: WildsClearing = terrain.clearing
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var has_mouths: bool = terrain.has_arches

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

		if has_mouths and BossGround.is_open(cell_center.x, cell_center.y):
			continue

		chunk.indices.append_array(_cell_corners(chunk.heights, vertex_corner))


static func _fill_full_triangles(chunk: WildsChunk, cells: int, samples: int) -> void:
	for cell in cells * cells:
		@warning_ignore("integer_division")
		var corner: int = (cell / cells) * samples + cell % cells

		chunk.indices.append_array(_cell_corners(chunk.heights, corner))


## Os dois triângulos de uma célula. A diagonal liga os cantos de altura mais parecida: numa beira
## de falésia que corta a grade de viés, a outra fazia uma fileira de dentes de serra.
static func _cell_corners(heights: PackedFloat32Array, corner: int) -> PackedInt32Array:
	var right: int = corner + 1
	var below: int = corner + WildsChunk.SAMPLES_PER_SIDE
	var far: int = below + 1
	var usual: float = absf(heights[right] - heights[below])

	if absf(heights[corner] - heights[far]) + SAME_HEIGHT < usual:
		return [corner, right, far, corner, far, below]

	return [corner, right, below, right, far, below]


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

	var length: float = ends[0].distance_to(ends[1])
	var half_width: float = (strip[4] + strip[5]) / 2.0
	var speed: float = WildsRiverFlow.speed_of(strip[6] - strip[7], length, half_width)
	var start_flow: Color = WildsRiverFlow.vertex_color(
		WildsRiverFlow.direction_of_side(Vector2(strip[8], strip[9])), speed
	)
	var finish_flow: Color = WildsRiverFlow.vertex_color(
		WildsRiverFlow.direction_of_side(Vector2(strip[10], strip[11])), speed
	)

	chunk.water_vertices.append(Vector3(corners[0].x, strip[6], corners[0].y))
	chunk.water_vertices.append(Vector3(corners[1].x, strip[6], corners[1].y))
	chunk.water_vertices.append(Vector3(corners[2].x, strip[7], corners[2].y))
	chunk.water_vertices.append(Vector3(corners[3].x, strip[7], corners[3].y))
	chunk.water_colors.append_array([start_flow, start_flow, finish_flow, finish_flow])
	var start_depth: float = WildsWaterProfile.river_depth_for_width(strip[4])
	var finish_depth: float = WildsWaterProfile.river_depth_for_width(strip[5])
	(
		chunk
		. water_profile
		. append_array(
			[
				Vector2(-1.0, start_depth),
				Vector2(1.0, start_depth),
				Vector2(-1.0, finish_depth),
				Vector2(1.0, finish_depth),
			]
		)
	)
	chunk.water_indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])

	if strip[12] > 0.5:
		_add_source_cap(chunk, ends, start_side, [strip[6], start_flow, start_depth])


## Meia-lua de água atrás da nascente: o leito escavado termina redondo (distância ao trecho) e a
## fita reta deixava a água cortada num degrau. water_and_flow: nível, cor e profundidade nominal.
static func _add_source_cap(
	chunk: WildsChunk, ends: Array[Vector2], side: Vector2, water_and_flow: Array
) -> void:
	var first: int = chunk.water_vertices.size()
	var back: Vector2 = (ends[0] - ends[1]).normalized() * side.length()
	var water: float = water_and_flow[0]

	chunk.water_vertices.append(Vector3(ends[0].x, water, ends[0].y))
	chunk.water_colors.append(water_and_flow[1])
	chunk.water_profile.append(Vector2(0.0, water_and_flow[2]))

	for step in SOURCE_CAP_STEPS + 1:
		var angle: float = PI * step / SOURCE_CAP_STEPS
		var rim: Vector2 = ends[0] + side * cos(angle) + back * sin(angle)

		chunk.water_vertices.append(Vector3(rim.x, water, rim.y))
		chunk.water_colors.append(water_and_flow[1])
		chunk.water_profile.append(Vector2(1.0, water_and_flow[2]))

	for step in SOURCE_CAP_STEPS:
		chunk.water_indices.append_array([first, first + 2 + step, first + 1 + step])


## A parte da superfície do lago grande (WildsGreatLake) que cai neste pedaço.
static func _fill_great_lake(chunk: WildsChunk, lake: WildsGreatLake) -> void:
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var triangles: PackedVector2Array = (
		lake.surface_in(chunk.area()) if lake != null else PackedVector2Array()
	)

	for point in triangles:
		chunk.water_indices.append(chunk.water_vertices.size())
		chunk.water_vertices.append(Vector3(point.x - corner.x, lake.water, point.y - corner.y))
		chunk.water_colors.append(
			WildsRiverFlow.vertex_color(Vector2.ZERO, 0.0, WildsRiverFlow.OPEN_WATER)
		)
		# O lago grande usa o seu perfil analítico, não o canal/lagoa.
		chunk.water_profile.append(Vector2.ZERO)


static func _add_lake(chunk: WildsChunk, center: Vector2, radius: float, water: float) -> void:
	var first: int = chunk.water_vertices.size()
	var in_world: Vector2 = center + Vector2(chunk.coords) * WildsChunk.SIZE

	chunk.water_vertices.append(Vector3(center.x, water, center.y))
	chunk.water_colors.append(WildsRiverFlow.vertex_color(Vector2.ZERO, 0.0))
	chunk.water_profile.append(Vector2(0.0, WildsRivers.LAKE_DEPTH))

	for side in LAKE_SIDES:
		var toward: Vector2 = Vector2.from_angle(TAU * side / LAKE_SIDES)
		var rim: Vector2 = center + toward * radius * WildsRiverFlow.pond_reach(toward, in_world)

		chunk.water_vertices.append(Vector3(rim.x, water, rim.y))
		chunk.water_colors.append(WildsRiverFlow.vertex_color(Vector2.ZERO, 0.0))
		chunk.water_profile.append(Vector2(1.0, WildsRivers.LAKE_DEPTH))
		chunk.water_indices.append_array(
			[first, first + 1 + side, first + 1 + (side + 1) % LAKE_SIDES]
		)
