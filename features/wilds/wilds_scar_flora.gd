class_name WildsScarFlora
extends RefCounted
## As plantas de um pedaço do mundo gerado que ficam em cima de um chão de cratera (WildsScar):
## acompanham a altura do chão (afundam na cratera, sobem na borda), as que queimam (relva, flor,
## moita) somem onde o chão queimou, e restore() devolve todas como eram. Cada planta é uma
## instância de um MultiMesh do WildsChunkContent; aqui só se guarda o índice e a original.

## Queimado do chão (0..1) a partir do qual a planta que queima some.
const HIDDEN_BURN: float = 0.08
## Lado das caixas em que as plantas ficam separadas, para o fogo achar só as de perto.
const BIN_SIZE: float = 2.0
const NEAR_REACH: float = 1.5
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const HIDDEN_BASIS: Basis = Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _chunk_origin: Vector3
var _multimeshes: Array[MultiMesh] = []
var _instance_indices: PackedInt32Array = PackedInt32Array()
var _originals: Array[Transform3D] = []
## Como cada planta está agora (o MultiMesh não devolve o que recebeu em todo renderizador).
var _placed: Array[Transform3D] = []
var _burns: Array[bool] = []
## Altura do chão do pedaço embaixo de cada planta, antes de qualquer cratera.
var _resting_heights: PackedFloat32Array = PackedFloat32Array()
var _bins: Dictionary[Vector2i, Array] = {}


## Guarda as plantas dos grupos (MultiMeshInstance3D -> queima?) do pedaço que caem em area.
func _init(groups: Dictionary[MultiMeshInstance3D, bool], chunk: WildsChunk, area: Rect2) -> void:
	_chunk_origin = chunk.origin()

	for group in groups:
		_track_group(group.multimesh, groups[group], chunk, area)


func plant_count() -> int:
	return _originals.size()


## Põe cada planta na altura do chão e esconde as que queimaram.
func conform(ground: BlastGround) -> void:
	for entry in _originals.size():
		_conform_entry(ground, entry)


## O mesmo, só para as plantas perto do ponto (uma célula de fogo que pegou).
func conform_near(ground: BlastGround, world_point: Vector3) -> void:
	var first: Vector2i = _bin_of(world_point - Vector3.ONE * NEAR_REACH)
	var last: Vector2i = _bin_of(world_point + Vector3.ONE * NEAR_REACH)
	var span: Vector2i = last - first + Vector2i.ONE

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var bin: Vector2i = first + Vector2i(offset % span.x, offset / span.x)

		_conform_entries(ground, _bins.get(bin, []))


## Todas as plantas de volta como o pedaço as fez.
func restore() -> void:
	for entry in _originals.size():
		_place(entry, _originals[entry])


func is_hidden(entry: int) -> bool:
	return _placed[entry].basis == HIDDEN_BASIS


func height_of(entry: int) -> float:
	return _placed[entry].origin.y


func burns(entry: int) -> bool:
	return _burns[entry]


func spot_of(entry: int) -> Vector3:
	return _world_spot(entry)


func _track_group(multimesh: MultiMesh, burns: bool, chunk: WildsChunk, area: Rect2) -> void:
	var buffer: PackedFloat32Array = multimesh.buffer

	for instance_index in multimesh.instance_count:
		var local: Transform3D = _transform_in(buffer, instance_index * FLOATS)
		var world: Vector3 = _chunk_origin + local.origin

		if not area.has_point(Vector2(world.x, world.z)):
			continue

		_add_entry(multimesh, instance_index, local, burns, chunk)


func _add_entry(
	multimesh: MultiMesh, instance_index: int, local: Transform3D, burns: bool, chunk: WildsChunk
) -> void:
	var world: Vector3 = _chunk_origin + local.origin
	var bin: Vector2i = _bin_of(world)

	if not _bins.has(bin):
		_bins[bin] = []

	_bins[bin].append(_originals.size())
	_multimeshes.append(multimesh)
	_instance_indices.append(instance_index)
	_originals.append(local)
	_placed.append(local)
	_burns.append(burns)
	_resting_heights.append(chunk.height_at(world.x, world.z))


func _conform_entries(ground: BlastGround, entries: Array) -> void:
	for entry: int in entries:
		_conform_entry(ground, entry)


## A planta é guardada nas coordenadas do pedaço; a altura (y) já é a do mundo e o pedaço fica no
## y zero, então o ponto do mundo só soma o canto do pedaço em x e z.
func _conform_entry(ground: BlastGround, entry: int) -> void:
	var placed: Transform3D = _originals[entry]
	var world: Vector3 = _world_spot(entry)

	if _burns[entry] and ground.burn_at(world) > HIDDEN_BURN:
		placed.basis = HIDDEN_BASIS
	else:
		placed.origin.y += ground.height_at(world) - _resting_heights[entry]

	_place(entry, placed)


func _place(entry: int, placed: Transform3D) -> void:
	_placed[entry] = placed
	_multimeshes[entry].set_instance_transform(_instance_indices[entry], placed)


## Transformação no formato do buffer do MultiMesh (3 linhas de base + origem) a partir de offset.
func _transform_in(buffer: PackedFloat32Array, offset: int) -> Transform3D:
	var basis: Basis = Basis(
		Vector3(buffer[offset], buffer[offset + 4], buffer[offset + 8]),
		Vector3(buffer[offset + 1], buffer[offset + 5], buffer[offset + 9]),
		Vector3(buffer[offset + 2], buffer[offset + 6], buffer[offset + 10])
	)

	return Transform3D(basis, Vector3(buffer[offset + 3], buffer[offset + 7], buffer[offset + 11]))


func _world_spot(entry: int) -> Vector3:
	return _chunk_origin + _originals[entry].origin


func _bin_of(world_point: Vector3) -> Vector2i:
	return Vector2i(floori(world_point.x / BIN_SIZE), floori(world_point.z / BIN_SIZE))
