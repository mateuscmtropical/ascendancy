class_name WildsChunkView
extends Node3D
## Um pedaço do mundo gerado na cena: malha do chão, água de rio e lago, plantas e pedras
## (WildsChunkContent) e, só perto do jogador,
## a colisão (HeightMapShape3D de 1 m por célula, criada quando o pedaço fica sólido).
## Os dados vêm prontos de um WildsChunk; aqui só se sobe para a placa de vídeo.

const GROUND_OPAQUE_MATERIAL: ShaderMaterial = preload(
	"res://art/materials/wilds_ground_opaque.tres"
)
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")
const WATER_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water.tres")
const FAR_WATER_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water_far.tres")
## A água de perto (reflexo, refração, espuma da margem: lê a tela) até esta distância do centro da
## água do pedaço; dali em diante, a de longe, que não lê a tela. O reflexo marchado já some aos
## reflection_max_view (140 m) na de perto, então a troca cai onde as duas já se parecem. Sem
## margem de visibilidade: com o fade desligado a margem vira histerese guardada em cada instância,
## que nasce escondida, e o pedaço que carregava com a água a 140..160 m ficava sem água nenhuma
## até a câmera andar 10 m (no início do jogo e no renascer, quando o anel inteiro carrega junto).
const WATER_DETAIL_DISTANCE: float = 150.0
const WORLD_LAYER: int = 1

var chunk: WildsChunk

var _ground: MeshInstance3D
var _body: StaticBody3D
var _content: WildsChunkContent
## Peças dos lugares do plano neste pedaço; null fora deles.
var _places: WildsPlaceView
var _far_grass: WildsFarGrass
var _ground_plants: Array[MultiMeshInstance3D] = []
var _has_ground_plants: bool = true
## O que falta para o pedaço ficar inteiro, na ordem (raise_one); quem devolve falso ainda não
## acabou e é chamado outra vez.
var _unraised: Array[Callable] = []


static func build(
	chunk_data: WildsChunk, crown: WildsThinCrown.Use = WildsThinCrown.Use.WHOLE
) -> WildsChunkView:
	var view: WildsChunkView = begin(chunk_data, crown)

	while not view.raise_one():
		pass

	return view


## O pedaço ainda vazio, para montar fora da cena um pouco por quadro (raise_one): inteiro num
## quadro só, ele segurava a corrida.
static func begin(chunk_data: WildsChunk, crown: WildsThinCrown.Use) -> WildsChunkView:
	var view: WildsChunkView = WildsChunkView.new()

	view.chunk = chunk_data
	view.position = chunk_data.origin()
	view.name = "Chunk_%d_%d" % [chunk_data.coords.x, chunk_data.coords.y]

	if not chunk_data.indices.is_empty():
		view._unraised.append(view._raise_ground)
		view._unraised.append(view._raise_far_grass)

	if not chunk_data.water_indices.is_empty():
		view._unraised.append(view._add_water)

	view._content = WildsChunkContent.build(chunk_data, crown, false)
	view._unraised.append_array(view._content.unraised)
	view._places = WildsPlaceView.begin(chunk_data)

	if view._places != null:
		view._unraised.append(view._places.raise_one)

	view._unraised.append(view._gather)

	return view


## Monta mais uma parte; verdade quando o pedaço está inteiro.
func raise_one() -> bool:
	var answer: Variant = _unraised[0].call()

	if answer != false:
		_unraised.pop_front()

	return _unraised.is_empty()


func _raise_ground() -> void:
	_ground = _ground_mesh()
	add_child(_ground)


func _raise_far_grass() -> void:
	_far_grass = WildsFarGrass.build(chunk)
	add_child(_far_grass)


func _gather() -> void:
	add_child(_content)

	if _places != null:
		add_child(_places)

	for group in _content.flora_groups():
		var kind: WildsFlora.Kind = WildsFlora.kind_of(_content.key_of(group))

		if WildsChunkContent.reach_of(kind) == WildsChunkContent.Reach.GROUND:
			_ground_plants.append(group)


## Joga fora o pedaço montado pela metade: as plantas e os lugares ainda não são filhos dele.
## Estática porque um objeto não se solta de dentro de uma função dele.
static func discard(view: WildsChunkView) -> void:
	if not view._unraised.is_empty():
		view._content.free()

		if view._places != null:
			view._places.free()

	view.free()


## Liga ou desliga a sombra das árvores, arbustos e pedras deste pedaço.
func set_shadowed(is_shadowed: bool) -> void:
	_content.set_shadowed(is_shadowed)

	if _places != null:
		_places.set_shadowed(is_shadowed)


func set_crown(use: WildsThinCrown.Use) -> void:
	_content.set_crown(use)


## Põe ou tira da cena a relva, as flores e os seixos. São dezenas de grupos por pedaço, e o motor
## confere a distância de cada um a cada quadro.
func show_ground_plants(is_shown: bool) -> void:
	if is_shown == _has_ground_plants:
		return

	_has_ground_plants = is_shown

	for group in _ground_plants:
		group.visible = is_shown


## Liga ou desliga a colisão do chão e dos troncos e pedras deste pedaço.
func set_solid(is_solid: bool) -> void:
	if is_solid == (_body != null):
		return

	_content.set_solid(is_solid)

	if _places != null:
		_places.set_solid(is_solid)

	if is_solid:
		_body = _ground_body()
		add_child(_body)

		return

	_body.queue_free()
	_body = null


func is_solid() -> bool:
	return _body != null


## Plantas, pedras e pináculos em cima deste pedaço.
func content() -> WildsChunkContent:
	return _content


## Stands every part of the places up again, as the chunk was born (restored world).
func rebuild_places() -> void:
	var is_shadowed: bool = _places.is_shadowed()

	remove_child(_places)
	_places.queue_free()
	_places = WildsPlaceView.build(chunk)
	add_child(_places)
	_places.set_solid(is_solid())
	_places.set_shadowed(is_shadowed)


## As peças dos lugares do plano neste pedaço (null fora deles).
func places() -> WildsPlaceView:
	return _places


## Liga ou desliga o shader com furos (discard): só pedaços sob um chão de cratera precisam dele;
## os demais ficam no shader opaco puro, preservando o Early-Z de hardware.
func set_cutout_enabled(is_enabled: bool) -> void:
	if _ground == null:
		return

	_ground.material_override = GROUND_MATERIAL if is_enabled else null


## O chão de cratera que toma o lugar deste (null = nenhum): o chão fura e o capim de longe afunda e
## queima com ele.
func show_scar(scar: WildsScar) -> void:
	set_cutout_enabled(scar != null)

	if _far_grass == null:
		return

	if scar == null:
		_far_grass.lay_on_ground(Rect2(), null)
	else:
		_far_grass.lay_on_ground(scar.rect, scar.ground)


func is_cutout_enabled() -> bool:
	return _ground != null and _ground.material_override == GROUND_MATERIAL


## Sobe para a colisão as alturas de chunk.collision_heights (mudadas por quem afunda o chão
## debaixo de um chão de cratera).
func refresh_collision() -> void:
	var shape_node: CollisionShape3D

	if _body == null:
		return

	shape_node = _body.get_child(0)
	(shape_node.shape as HeightMapShape3D).map_data = chunk.collision_heights


func _ground_mesh() -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = chunk.vertices
	arrays[Mesh.ARRAY_NORMAL] = chunk.normals
	arrays[Mesh.ARRAY_COLOR] = chunk.colors
	arrays[Mesh.ARRAY_INDEX] = chunk.indices

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, GROUND_OPAQUE_MATERIAL)
	instance.mesh = mesh
	instance.name = "Ground"

	return instance


## A água do pedaço duas vezes, na mesma malha: de perto (WATER_MATERIAL) e de longe
## (FAR_WATER_MATERIAL), cada uma na sua faixa de distância.
func _add_water() -> void:
	var near: MeshInstance3D = _water_mesh()
	var far: MeshInstance3D = MeshInstance3D.new()

	near.visibility_range_end = WATER_DETAIL_DISTANCE
	far.mesh = near.mesh
	far.material_override = FAR_WATER_MATERIAL
	far.name = "WaterFar"
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = WATER_DETAIL_DISTANCE
	add_child(near)
	add_child(far)


func _water_mesh() -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	var normals: PackedVector3Array = PackedVector3Array()
	var tangents: PackedFloat32Array = PackedFloat32Array()

	normals.resize(chunk.water_vertices.size())
	normals.fill(Vector3.UP)
	tangents.resize(chunk.water_vertices.size() * 4)
	tangents.fill(0.0)

	for vertex in chunk.water_vertices.size():
		tangents[vertex * 4] = 1.0
		tangents[vertex * 4 + 3] = 1.0

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = chunk.water_vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = chunk.water_colors
	if chunk.water_profile.size() == chunk.water_vertices.size():
		arrays[Mesh.ARRAY_TEX_UV2] = chunk.water_profile
	if chunk.water_floor_profile.size() == chunk.water_vertices.size():
		arrays[Mesh.ARRAY_TEX_UV] = chunk.water_floor_profile
	arrays[Mesh.ARRAY_INDEX] = chunk.water_indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, WATER_MATERIAL)
	instance.mesh = mesh
	instance.name = "Water"
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return instance


func _ground_body() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var shape: HeightMapShape3D = HeightMapShape3D.new()

	shape.map_width = WildsChunk.COLLISION_SAMPLES
	shape.map_depth = WildsChunk.COLLISION_SAMPLES
	shape.map_data = chunk.collision_heights
	shape_node.shape = shape
	shape_node.position = Vector3(WildsChunk.SIZE / 2.0, 0.0, WildsChunk.SIZE / 2.0)
	body.name = "Body"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.set_meta(GroundSurface.META_NAME, GroundSurface.Kind.GRASS)
	body.add_child(shape_node)

	return body
