class_name WildsHorizon
extends MeshInstance3D
## Relevo distante do mundo gerado: uma malha só, grossa (CELL metros por célula), com quilômetros
## para cada lado do foco, para as serras aparecerem azuladas na névoa bem além dos pedaços
## carregados. Não tem rio, planta nem colisão. É refeita fora da thread principal quando o foco
## se afasta do centro dela, sempre nos mesmos vértices do mundo (a serra não muda de forma).
## Onde os pedaços de perto já estão na cena o shader abre um furo redondo, que acompanha o foco.
## Célula de 32 m: com 96 m as cristas viravam rampas lisas e as árvores distantes (que sentam na
## mesma superfície, WildsImpostors.HORIZON_CELL) flutuavam onde o relevo de verdade dobra.

signal recentered(center: Vector2i)

const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")
const CELL: float = 32.0
const CELLS_PER_SIDE: int = 288
const SAMPLES_PER_SIDE: int = CELLS_PER_SIDE + 1
const PADDED_SAMPLES: int = SAMPLES_PER_SIDE + 2
## Refaz a malha quando o foco passa disto (em células) do centro dela.
const RECENTER_CELLS: int = 18
## A malha fica um pouco abaixo do relevo de verdade para não furar os pedaços de perto na borda.
const SINK: float = 2.5
## Folga do furo para dentro dos anéis de pedaços já carregados.
const HOLE_MARGIN: float = 10.0

var streamer: WildsStreamer:
	set(value):
		if streamer == value:
			return
		if is_instance_valid(streamer):
			streamer.ground_cutouts.changed.disconnect(_follow_cutouts)
		streamer = value
		if streamer != null:
			streamer.ground_cutouts.changed.connect(_follow_cutouts)
			_follow_cutouts()

var _material: ShaderMaterial
var _center: Vector2i = Vector2i.MAX
var _building_center: Vector2i
var _task: int = -1
var _arrays: Array = []


func _ready() -> void:
	_material = GROUND_MATERIAL.duplicate()
	_material.set_shader_parameter(&"bare_patch_share", 0.0)
	_follow_cutouts()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = CELL * CELLS_PER_SIDE


func _follow_cutouts() -> void:
	if _material != null and is_instance_valid(streamer):
		streamer.ground_cutouts.apply_to(_material)


func _process(_delta: float) -> void:
	var focus: Vector3
	var cell: Vector2i
	var away: Vector2i

	if streamer == null or streamer.focus == null:
		return

	focus = streamer.focus.global_position
	cell = Vector2i((Vector2(focus.x, focus.z) / CELL).round())
	away = (cell - _center).abs()
	_open_hole_at(focus)
	_collect_built_mesh()

	if _task < 0 and maxi(away.x, away.y) > RECENTER_CELLS:
		_building_center = cell
		_task = OwnThreads.start(_build_in_background.bind(streamer.terrain, cell))


func _exit_tree() -> void:
	if _task >= 0:
		OwnThreads.wait_for(_task)


## Altura da superficie triangular do relevo distante em (x, z), ja com SINK descontado.
static func surface_height(terrain: WildsTerrain, x: float, z: float) -> float:
	return WildsImpostors.horizon_surface_height(terrain, x, z, CELL, SINK)


## A primeira malha já está na cena (prints e medidas esperam por isto).
func is_settled() -> bool:
	return mesh != null and _task < 0


## Raio do furo redondo aberto onde os pedacos de perto ja estao desenhados.
func hole_radius() -> float:
	if streamer == null:
		return 0.0

	return maxf(streamer.complete_rings() * WildsChunk.SIZE - HOLE_MARGIN, 0.0)


func _open_hole_at(focus: Vector3) -> void:
	var radius: float = hole_radius()

	_material.set_shader_parameter(&"hole_center", focus)
	_material.set_shader_parameter(&"hole_radius", radius)


func _collect_built_mesh() -> void:
	var built: ArrayMesh

	if _task < 0 or not OwnThreads.is_done(_task):
		return

	OwnThreads.wait_for(_task)
	_task = -1
	built = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	built.surface_set_material(0, _material)
	mesh = built
	_center = _building_center
	position = Vector3(_center.x * CELL, -SINK, _center.y * CELL)
	_arrays = []
	recentered.emit(_center)


## Roda fora da thread principal. Só lê os ruídos do relevo (raw_height não toca nos rios).
func _build_in_background(terrain: WildsTerrain, center: Vector2i) -> void:
	var heights: PackedFloat32Array = PackedFloat32Array()
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var first: Vector2i = center - Vector2i.ONE * (CELLS_PER_SIDE / 2 + 1)
	var arrays: Array = []

	heights.resize(PADDED_SAMPLES * PADDED_SAMPLES)
	vertices.resize(SAMPLES_PER_SIDE * SAMPLES_PER_SIDE)
	normals.resize(vertices.size())
	colors.resize(vertices.size())

	for sample in heights.size():
		@warning_ignore("integer_division")
		var vertex: Vector2i = first + Vector2i(sample % PADDED_SAMPLES, sample / PADDED_SAMPLES)

		heights[sample] = terrain.raw_height(vertex.x * CELL, vertex.y * CELL)

	for sample in vertices.size():
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(sample % SAMPLES_PER_SIDE, sample / SAMPLES_PER_SIDE)
		var middle: int = (cell.y + 1) * PADDED_SAMPLES + cell.x + 1
		var world: Vector2 = Vector2(first + cell + Vector2i.ONE) * CELL
		var local: Vector2 = Vector2(cell - Vector2i.ONE * (CELLS_PER_SIDE / 2)) * CELL
		var rise_x: float = heights[middle + 1] - heights[middle - 1]
		var rise_z: float = heights[middle + PADDED_SAMPLES] - heights[middle - PADDED_SAMPLES]

		vertices[sample] = Vector3(local.x, heights[middle], local.y)
		normals[sample] = Vector3(-rise_x, 2.0 * CELL, -rise_z).normalized()
		colors[sample] = WildsChunkBuilder.grass_color(terrain, world.x, world.y)

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = _grid_indices()
	_arrays = arrays


func _grid_indices() -> PackedInt32Array:
	var indices: PackedInt32Array = PackedInt32Array()

	indices.resize(CELLS_PER_SIDE * CELLS_PER_SIDE * 6)

	for cell in CELLS_PER_SIDE * CELLS_PER_SIDE:
		@warning_ignore("integer_division")
		var corner: int = (cell / CELLS_PER_SIDE) * SAMPLES_PER_SIDE + cell % CELLS_PER_SIDE

		indices[cell * 6] = corner
		indices[cell * 6 + 1] = corner + 1
		indices[cell * 6 + 2] = corner + SAMPLES_PER_SIDE
		indices[cell * 6 + 3] = corner + 1
		indices[cell * 6 + 4] = corner + SAMPLES_PER_SIDE + 1
		indices[cell * 6 + 5] = corner + SAMPLES_PER_SIDE

	return indices
