class_name WildsScar
extends Node3D
## Um chão de cratera no mundo gerado, no lugar do chão dos pedaços dentro de rect: o BlastGround
## (com o relevo e a cor dos pedaços por baixo, para a emenda não aparecer), o fogo dele
## (FireGrid; a magia acende pelo WildsScars, que espera a cratera ficar pronta) e as plantas dos
## pedaços em cima, que afundam e queimam com ele (WildsScarFlora, uma por pedaço); a grama alta
## (WildsGrass) lê o estrago dele direto das texturas. Quem cria, junta e solta é o WildsScars.

signal healed(scar: WildsScar)

const SURFACE_SHADER: Shader = preload("res://art/shaders/wilds_scar.gdshader")
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")
## Uma grade só para todo chão de cratera do mundo gerado: dois chões vizinhos juntam o estrago
## sem reamostrar (BlastGround.adopt_damage).
const VERTICES_PER_METER: int = 2
const CELL: float = WildsChunk.CELL

var rect: Rect2
var ground: BlastGround = BlastGround.new()
var fire: FireGrid = FireGrid.new()
## Último estrago (Time.get_ticks_msec): quando faltar lugar, sai o chão quieto há mais tempo.
var last_damage_msec: int = 0
## Clareira das cenas fixas (null sem ela): dentro da pegada o chão não aparece nem pega fogo.
var town: WildsClearing

var _flora_by_chunk: Dictionary[Vector2i, WildsScarFlora] = {}
var _views: Dictionary[Vector2i, WildsChunkView]
var _is_flora_dirty: bool = false


## Chão de cratera em area (cantos na grade de 2 m dos pedaços, quadrado) com o relevo e a cor
## dos pedaços carregados; null se falta algum pedaço embaixo.
static func create(area: Rect2, views: Dictionary[Vector2i, WildsChunkView]) -> WildsScar:
	var per_side: int = roundi(area.size.x / CELL) + 1
	var heights: PackedFloat32Array = PackedFloat32Array()
	var colors: Image = Image.create(per_side, per_side, false, Image.FORMAT_RGBA8)
	var scar: WildsScar

	heights.resize(per_side * per_side)

	for sample in per_side * per_side:
		@warning_ignore("integer_division")
		var grid: Vector2i = Vector2i(sample % per_side, sample / per_side)
		var world: Vector2 = area.position + Vector2(grid) * CELL
		var view: WildsChunkView = views.get(WildsChunk.coords_of(world.x, world.y))
		var vertex: int

		if view == null:
			return null

		vertex = _vertex_index(view.chunk, world)
		heights[sample] = view.chunk.heights[vertex]
		colors.set_pixelv(grid, view.chunk.colors[vertex])

	scar = WildsScar.new()
	scar._views = views
	scar._lay_out(area, heights, colors)

	return scar


## Chão de cratera de uma célula só, para aquecer shaders e partículas na carga da fase.
static func for_prewarm() -> WildsScar:
	var scar: WildsScar = WildsScar.new()
	var colors: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)

	scar._lay_out(Rect2(0.0, 0.0, CELL, CELL), PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), colors)

	return scar


func _ready() -> void:
	add_child(ground)
	fire.ground = ground
	fire.has_fuel_at = _is_dry_at
	add_child(fire)
	fire.cell_ignited.connect(_burn_flora_near)
	ground.healed.connect(_on_ground_healed)


## Não aparece nem pega fogo na pegada das cenas fixas da clareira (WildsTownEdge).
func stay_out_of(clearing: WildsClearing) -> void:
	town = clearing
	ground.surface_material.set_shader_parameter(
		&"town_rects", WildsTownEdge.shader_rects(clearing)
	)
	ground.surface_material.set_shader_parameter(
		&"town_rect_count", WildsTownEdge.shader_rect_count(clearing)
	)


## Toma conta das plantas do pedaço que caem dentro do chão (pedaço que acabou de entrar); quem
## chama acerta a altura delas depois (conform_chunk_flora).
func track_flora(view: WildsChunkView) -> void:
	_flora_by_chunk[view.chunk.coords] = WildsScarFlora.new(view.content(), rect)


## O pedaço saiu da cena: as plantas dele vão junto.
func forget_flora(coords: Vector2i) -> void:
	_flora_by_chunk.erase(coords)


func flora_of(coords: Vector2i) -> WildsScarFlora:
	return _flora_by_chunk.get(coords)


## Marca as plantas para acertar com o chão; devolve se não estavam marcadas (quem chama põe o
## acerto na fila uma vez só).
func mark_flora_dirty() -> bool:
	var was_dirty: bool = _is_flora_dirty

	last_damage_msec = Time.get_ticks_msec()
	_is_flora_dirty = true

	return not was_dirty


## Pedaços com plantas em cima deste chão; tira a marca de acerto (cada um vai ser acertado).
func take_dirty_flora() -> Array[Vector2i]:
	var chunks: Array[Vector2i] = []

	_is_flora_dirty = false
	chunks.assign(_flora_by_chunk.keys())

	return chunks


## Quantas plantas do pedaço este chão leva (0 se nenhuma).
func plant_count_of(coords: Vector2i) -> int:
	return _flora_by_chunk[coords].plant_count() if _flora_by_chunk.has(coords) else 0


## Põe as plantas de um pedaço (a parte part.x de part.y) na altura do chão e esconde as
## queimadas.
func conform_chunk_flora(coords: Vector2i, part: Vector2i = Vector2i(0, 1)) -> void:
	if is_inside_tree() and _flora_by_chunk.has(coords):
		_flora_by_chunk[coords].conform_part(ground, part)


## Devolve as plantas como eram (o chão vai sair).
func restore_flora() -> void:
	for coords in _flora_by_chunk:
		_flora_by_chunk[coords].restore()


func _lay_out(area: Rect2, heights: PackedFloat32Array, colors: Image) -> void:
	var lowest: float = Array(heights).min()
	var per_side: int = colors.get_width()
	var center: Vector2 = area.get_center()
	var material: ShaderMaterial = ground.surface_material

	for sample in heights.size():
		heights[sample] -= lowest

	rect = area
	name = "Scar_%d_%d" % [roundi(center.x), roundi(center.y)]
	position = Vector3(center.x, lowest, center.y)
	ground.size = area.size.x
	ground.vertices_per_meter = VERTICES_PER_METER
	ground.has_grass = false
	ground.relief = GroundRelief.new(heights, CELL, per_side)
	material.shader = SURFACE_SHADER
	material.set_shader_parameter(&"base_color_texture", ImageTexture.create_from_image(colors))
	material.set_shader_parameter(
		&"detail_noise", GROUND_MATERIAL.get_shader_parameter(&"detail_noise")
	)


func _burn_flora_near(world_point: Vector3) -> void:
	for coords in _flora_by_chunk:
		_flora_by_chunk[coords].burn_near(ground, world_point)


## Água e areia molhada da margem não pegam fogo, nem a pegada das cenas fixas.
func _is_dry_at(world_point: Vector3) -> bool:
	var view: WildsChunkView = _views.get(WildsChunk.coords_of(world_point.x, world_point.z))
	var is_in_town: bool = WildsTownEdge.contains(town, Vector2(world_point.x, world_point.z))

	return (
		view != null and not is_in_town and not view.chunk.is_wet_at(world_point.x, world_point.z)
	)


func _on_ground_healed() -> void:
	healed.emit(self)


## Vértice do pedaço no ponto (x, z do mundo) da grade de 2 m.
static func _vertex_index(chunk: WildsChunk, world: Vector2) -> int:
	var local: Vector2i = Vector2i(
		((world - Vector2(chunk.coords) * WildsChunk.SIZE) / CELL).round()
	)

	return local.y * WildsChunk.SAMPLES_PER_SIDE + local.x
