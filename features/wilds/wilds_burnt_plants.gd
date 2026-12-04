class_name WildsBurntPlants
extends RefCounted
## As plantas que uma leva de células de fogo queimou em cima de um chão de cratera (WildsScar),
## achadas numa thread: cada célula alcança 25 caixas de plantas, e quase sempre não há nada a
## queimar nelas. Ela lê cópias do queimado e do sumiço tiradas na hora (a do Godot é de graça
## enquanto ninguém mexe); esconder as achadas é da thread principal.

## As plantas achadas em cada pedaço (entradas do WildsScarFlora dele).
var found: Dictionary[Vector2i, PackedInt32Array] = {}
## As caixas alcançadas em cada pedaço de fora de flora_by_chunk: esperam a próxima leva.
var left: Dictionary[Vector2i, Dictionary] = {}

## O queimado do chão na hora da leva, do canto dele (x, z do mundo).
var _mask: PackedByteArray
var _corner: Vector2
var _samples_per_meter: float
var _samples_per_side: int
var _fire_cell: float
var _points: PackedVector3Array
## Caixas a olhar: as que esperavam e as que os pontos alcançam. Cada uma é vista uma vez.
var _bins: Dictionary[Vector2i, bool]
var _flora_by_chunk: Dictionary[Vector2i, WildsScarFlora]
var _hidden_by_chunk: Dictionary[Vector2i, PackedByteArray] = {}


## points: as células que acenderam em ground (o chão, com o canto em corner), de fire_cell metros;
## waiting: as caixas que já esperavam, que passam a ser daqui. Só as plantas de flora_by_chunk são
## vistas.
func _init(
	ground: BlastGround,
	corner: Vector2,
	points: PackedVector3Array,
	fire_cell: float,
	waiting: Dictionary[Vector2i, bool],
	flora_by_chunk: Dictionary[Vector2i, WildsScarFlora]
) -> void:
	_mask = ground.mask().duplicate()
	_corner = corner
	_samples_per_meter = ground.vertices_per_meter
	_samples_per_side = roundi(sqrt(float(_mask.size()) / BlastGround.MASK_CHANNELS))
	_points = points
	_fire_cell = fire_cell
	_bins = waiting
	_flora_by_chunk = flora_by_chunk

	for coords in flora_by_chunk:
		_hidden_by_chunk[coords] = flora_by_chunk[coords].hidden_copy()


## Depois da procura: com as cópias na mão, a primeira planta que some copiaria as do pedaço todo.
func drop_copies() -> void:
	_hidden_by_chunk.clear()


## flora ainda é a do pedaço na hora da conta? As entradas de outra não são as mesmas plantas.
func is_about(coords: Vector2i, flora: WildsScarFlora) -> bool:
	return flora != null and _flora_by_chunk.get(coords) == flora


## Roda na thread.
func find() -> void:
	for point in _points:
		_reach(point)

	for bin in _bins:
		_look_at(bin)


func _reach(point: Vector3) -> void:
	for bin in WildsScarFlora.bins_near(point, _fire_cell):
		_bins[bin] = true


func _look_at(bin: Vector2i) -> void:
	var coords: Vector2i = WildsScarFlora.chunk_of_bin(bin)
	var flora: WildsScarFlora = _flora_by_chunk.get(coords)
	var burnt: PackedInt32Array

	if flora == null:
		left.get_or_add(coords, {})[bin] = true

		return

	burnt = flora.burnt_in(bin, _burn_at, _hidden_by_chunk[coords])

	if burnt.is_empty():
		return

	if not found.has(coords):
		found[coords] = PackedInt32Array()

	found[coords].append_array(burnt)


## BlastGround.burn_at, na cópia.
func _burn_at(world_point: Vector3) -> float:
	var from_corner: Vector2 = Vector2(world_point.x, world_point.z) - _corner
	var sample: Vector2i = Vector2i((from_corner * _samples_per_meter).round())
	var index: int = (sample.y * _samples_per_side + sample.x) * BlastGround.MASK_CHANNELS

	if not Rect2i(0, 0, _samples_per_side, _samples_per_side).has_point(sample):
		return 0.0

	return _mask[index + BlastGround.BURN_CHANNEL] / 255.0
