class_name WildsScarFlora
extends RefCounted
## As plantas de um pedaço do mundo gerado que ficam em cima de um chão de cratera (WildsScar):
## acompanham a altura do chão (afundam na cratera, sobem na borda), as que queimam (relva, flor,
## moita) somem onde o chão queimou, e restore() devolve todas como estão de verdade (a base do
## WildsChunkContent: planta quebrada continua quebrada). Cada planta é uma instância de um
## MultiMesh do WildsChunkContent; aqui só se guarda o grupo, o índice e a altura do chão embaixo.

## Queimado do chão (0..1) a partir do qual a planta que queima some.
const HIDDEN_BURN: float = 0.08
## O chão mexeu menos que isto (metros) desde o último acerto: a planta já está no lugar.
const SHIFT_STEP: float = 0.001
## Lado das caixas em que as plantas que queimam ficam separadas, para o fogo achar só as de perto.
const BIN_SIZE: float = 2.0
## Alcance da queima de uma célula de fogo (FireGrid: 0,9 dela) com a folga do ruído, em células.
const NEAR_REACH: float = 1.0
const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11
const HIDDEN_BASIS: Basis = Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _content: WildsChunkContent
var _chunk_origin: Vector3
var _area: Rect2
var _groups: Array[MultiMeshInstance3D] = []
var _keys: PackedInt32Array = PackedInt32Array()
var _instance_indices: PackedInt32Array = PackedInt32Array()
var _burns: Array[bool] = []
## Altura do chão do pedaço embaixo de cada planta, antes de qualquer cratera.
var _resting_heights: PackedFloat32Array = PackedFloat32Array()
var _spots: PackedVector3Array = PackedVector3Array()
## 1 = some, por cima do queimado: o fogo passa várias vezes pela mesma planta.
var _hidden: PackedByteArray = PackedByteArray()
## Quanto cada planta está desenhada acima (ou abaixo) de onde nasceu.
var _shifts: PackedFloat32Array = PackedFloat32Array()
var _bins: Dictionary[Vector2i, PackedInt32Array] = {}


## Guarda as plantas do conteúdo de um pedaço que caem em area (lê os dados do pedaço, não o
## MultiMesh: ler o buffer de volta da placa de vídeo engasga).
func _init(content: WildsChunkContent, area: Rect2) -> void:
	var groups: Dictionary[MultiMeshInstance3D, bool] = content.flora_groups()

	_content = content
	_chunk_origin = content.chunk().origin()
	_area = area

	for group in groups:
		_track_group(group, groups[group], area)


func plant_count() -> int:
	return _groups.size()


## Põe cada planta na altura do chão e esconde as que queimaram.
func conform(ground: BlastGround) -> void:
	conform_part(ground, Vector2i(0, 1))


## O mesmo para a parte part.x de part.y partes iguais das plantas (o acerto em vários quadros).
@warning_ignore("integer_division")
func conform_part(ground: BlastGround, part: Vector2i) -> void:
	var first: int = _groups.size() * part.x / part.y
	var last: int = _groups.size() * (part.x + 1) / part.y

	if part.x == 0:
		_content.remnants.settle(_area, _shift_at.bind(ground))

	for entry in range(first, last):
		_conform_entry(ground, entry)


## As caixas que uma célula de fogo em world_point alcança.
static func bins_near(world_point: Vector3, fire_cell: float) -> Array[Vector2i]:
	var reach: Vector3 = Vector3.ONE * NEAR_REACH * fire_cell
	var first: Vector2i = _bin_of(world_point - reach)
	var span: Vector2i = _bin_of(world_point + reach) - first + Vector2i.ONE
	var bins: Array[Vector2i] = []

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		bins.append(first + Vector2i(offset % span.x, offset / span.x))

	return bins


## O pedaço do mundo que tem a caixa.
static func chunk_of_bin(bin: Vector2i) -> Vector2i:
	return WildsChunk.coords_of(bin.x * BIN_SIZE, bin.y * BIN_SIZE)


## Esconde as plantas da caixa que queimam onde o chão queimou; o fogo não mexe na altura, então as
## outras ficam como estão.
func burn_bin(ground: BlastGround, bin: Vector2i) -> void:
	for entry: int in _bins.get(bin, PackedInt32Array()):
		if _hidden[entry] == 0 and ground.burn_at(_spots[entry]) > HIDDEN_BURN:
			_hide(entry)


## Todas as plantas de volta como estão de verdade.
func restore() -> void:
	_content.remnants.settle(_area, func(_point: Vector3) -> float: return 0.0)

	_hidden.fill(0)
	_shifts.fill(0.0)

	for entry in _groups.size():
		_content.place(_groups[entry], _instance_indices[entry], _base_of(entry))


func is_hidden(entry: int) -> bool:
	return _placed_of(entry).basis == HIDDEN_BASIS


func height_of(entry: int) -> float:
	return _placed_of(entry).origin.y


func burns(entry: int) -> bool:
	return _burns[entry]


func spot_of(entry: int) -> Vector3:
	return _chunk_origin + _base_of(entry).origin


@warning_ignore("integer_division")
func _track_group(group: MultiMeshInstance3D, burns: bool, area: Rect2) -> void:
	var key: int = _content.key_of(group)
	var buffer: PackedFloat32Array = _content.chunk().flora[key]
	var corner: Vector2 = Vector2(_chunk_origin.x, _chunk_origin.z)

	for instance_index in buffer.size() / FLOATS:
		var offset: int = instance_index * FLOATS
		var spot: Vector2 = corner + Vector2(buffer[offset + ORIGIN_X], buffer[offset + ORIGIN_Z])

		if area.has_point(spot):
			_add_entry(group, key, instance_index, burns, spot)


func _add_entry(
	group: MultiMeshInstance3D, key: int, instance_index: int, burns: bool, spot: Vector2
) -> void:
	var bin: Vector2i = _bin_of(Vector3(spot.x, 0.0, spot.y))

	if burns and not _bins.has(bin):
		_bins[bin] = PackedInt32Array()

	if burns:
		_bins[bin].append(_groups.size())

	_spots.append(Vector3(spot.x, 0.0, spot.y))
	_hidden.append(0)
	_shifts.append(0.0)
	_groups.append(group)
	_keys.append(key)
	_instance_indices.append(instance_index)
	_burns.append(burns)
	_resting_heights.append(_content.chunk().height_at(spot.x, spot.y))


func _hide(entry: int) -> void:
	var placed: Transform3D = _placed_of(entry)

	placed.basis = HIDDEN_BASIS
	_hidden[entry] = 1
	_content.place(_groups[entry], _instance_indices[entry], placed)


## A planta é guardada nas coordenadas do pedaço; a altura (y) já é a do mundo e o pedaço fica no
## y zero, então o ponto do mundo só soma o canto do pedaço em x e z.
func _conform_entry(ground: BlastGround, entry: int) -> void:
	var placed: Transform3D = _base_of(entry)
	var world: Vector3 = _chunk_origin + placed.origin
	var is_burnt: bool = _burns[entry] and ground.burn_at(world) > HIDDEN_BURN
	var shift: float = 0.0 if is_burnt else ground.height_at(world) - _resting_heights[entry]
	var is_in_place: bool = is_burnt or absf(shift - _shifts[entry]) < SHIFT_STEP

	# A que o golpe tirou já está escondida; a que o chão não mudou fica como está.
	if placed.basis == HIDDEN_BASIS or (int(is_burnt) == _hidden[entry] and is_in_place):
		return

	_hidden[entry] = int(is_burnt)
	_shifts[entry] = shift

	if is_burnt:
		placed.basis = HIDDEN_BASIS
	else:
		placed.origin.y += shift

	_content.place(_groups[entry], _instance_indices[entry], placed)


## Quanto o chão em world está acima de onde o pedaço nasceu.
func _shift_at(world: Vector3, ground: BlastGround) -> float:
	return ground.height_at(world) - _content.chunk().height_at(world.x, world.z)


func _base_of(entry: int) -> Transform3D:
	return _content.base_transform(_keys[entry], _instance_indices[entry])


func _placed_of(entry: int) -> Transform3D:
	return _content.placed_transform(_groups[entry], _instance_indices[entry])


static func _bin_of(world_point: Vector3) -> Vector2i:
	return Vector2i(floori(world_point.x / BIN_SIZE), floori(world_point.z / BIN_SIZE))
