class_name WildsScarFlora
extends RefCounted
## As plantas de um pedaço do mundo gerado que ficam em cima de um chão de cratera (WildsScar):
## acompanham a altura do chão (afundam na cratera, sobem na borda), as que queimam (relva, flor,
## moita) somem onde o chão queimou, e restore() devolve todas como estão de verdade (a base do
## WildsChunkContent: planta quebrada continua quebrada). Cada planta é uma instância de um
## MultiMesh do WildsChunkContent; aqui só se guarda o grupo, o índice e a altura do chão embaixo.
## Achar as plantas (milhares por pedaço) e contar onde a explosão prevista deixa cada uma é
## trabalho de uma thread (track_on_thread), em cima de cópias: o estouro só troca os grupos prontos
## (settle_as_foreseen). Quem precisa das plantas antes de a conta acabar espera por ela.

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
## O grupo de cada planta, pela posição em _sources: a thread não encosta nos nós, que podem sair da
## cena (o mundo fechando) antes de a conta acabar.
var _source_indices: PackedInt32Array = PackedInt32Array()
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
var _chunk: WildsChunk
## Cada grupo com a chave dele e se queima, e uma cópia das plantas de cada chave ao guardar.
var _sources: Array[Array] = []
## As plantas de cada grupo de _sources: da entrada x até antes da y (contadas pela thread).
var _spans: Array[Vector2i] = []
var _before_by_key: Dictionary[int, PackedFloat32Array] = {}
## A conta numa thread (-1 sem nenhuma, ou já esperada).
var _task: int = -1
## O que a explosão prevista faz: o chão que valeu para a conta (null sem nenhuma), as plantas de
## cada chave que muda já no lugar, e o sumiço e a subida de cada planta.
var _seen: WildsForeseenGround
var _seen_after_by_key: Dictionary[int, PackedFloat32Array] = {}
var _seen_hidden: PackedByteArray = PackedByteArray()
var _seen_shifts: PackedFloat32Array = PackedFloat32Array()
## Grupos em que alguém mexeu desde a conta: o previsto deles entra planta por planta (settle_part),
## e as plantas só deles.
var _by_plant: Dictionary[MultiMeshInstance3D, bool] = {}
var _by_plant_entries: PackedInt32Array = PackedInt32Array()


## Guarda as plantas do conteúdo de um pedaço que caem em area (lê os dados do pedaço, não o
## MultiMesh: ler o buffer de volta da placa de vídeo engasga). Sem is_tracked, quem chama faz a
## conta depois (track_on_thread).
func _init(content: WildsChunkContent, area: Rect2, is_tracked: bool = true) -> void:
	var groups: Dictionary[MultiMeshInstance3D, bool] = content.flora_groups()

	_content = content
	_chunk = content.chunk()
	_chunk_origin = _chunk.origin()
	_area = area

	for group in groups:
		_copy_source(group, groups[group])

	if is_tracked:
		_track(null)


## O mesmo, com a conta numa thread; com seen (o chão que a explosão prevista deixa), ela também
## conta onde cada planta fica nele.
static func track_on_thread(
	content: WildsChunkContent, area: Rect2, seen: WildsForeseenGround
) -> WildsScarFlora:
	var flora: WildsScarFlora = WildsScarFlora.new(content, area, false)

	flora._task = OwnThreads.start(flora._track.bind(seen))

	return flora


## A conta da thread já acabou (ou não há nenhuma)?
func is_ready() -> bool:
	return _task == -1 or OwnThreads.is_done(_task)


## As plantas já foram contadas e nenhuma explosão prevista está por entrar nelas? Antes disso o
## fogo não mexe nelas: trocar o grupo inteiro só dá certo se ninguém mexeu nele.
func is_settled() -> bool:
	if not is_ready():
		return false

	finish()

	return _seen == null


func plant_count() -> int:
	finish()

	return _source_indices.size()


## As plantas vieram contadas para o chão seen, e nenhum acerto passou por elas desde então?
func foresaw(seen: WildsForeseenGround) -> bool:
	finish()

	return seen != null and seen.is_like(_seen) and _by_plant.is_empty()


## Põe cada planta na altura do chão e esconde as que queimaram.
func conform(ground: BlastGround) -> void:
	conform_part(ground, Vector2i(0, 1))


## O mesmo para a parte part.x de part.y partes iguais das plantas (o acerto em vários quadros),
## só as que ficam em area (x e z do mundo): fora dela o chão não mexeu desde o último acerto.
@warning_ignore("integer_division")
func conform_part(ground: BlastGround, part: Vector2i, area: Rect2 = WildsScar.EVERYWHERE) -> void:
	var first: int = plant_count() * part.x / part.y
	var last: int = _source_indices.size() * (part.x + 1) / part.y

	# Acerto do previsto pela metade (settle_part) ainda na fila: este faz tudo, como antes.
	if _seen != null:
		area = WildsScar.EVERYWHERE

	_forget_seen()

	if part.x == 0:
		_content.remnants.settle(_area, _shift_at.bind(ground))

	for entry in range(first, last):
		if area.has_point(Vector2(_spots[entry].x, _spots[entry].z)):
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


## Cópia de quais plantas o chão já escondeu, para uma thread (burnt_in).
func hidden_copy() -> PackedByteArray:
	return _hidden.duplicate()


## As plantas da caixa que queimam, ainda à vista em hidden (hidden_copy), onde o chão queimou
## (burn_at: ponto do mundo -> 0 a 1). Roda numa thread: do que é daqui só lê o que já não muda
## depois de contadas as plantas.
func burnt_in(bin: Vector2i, burn_at: Callable, hidden: PackedByteArray) -> PackedInt32Array:
	var burnt: PackedInt32Array = PackedInt32Array()

	for entry: int in _bins.get(bin, PackedInt32Array()):
		if hidden[entry] == 0 and burn_at.call(_spots[entry]) > HIDDEN_BURN:
			burnt.append(entry)

	return burnt


## As plantas entries somem onde estão: o fogo não mexe na altura. Na que o golpe já tirou não há o
## que mudar no desenho, e o grupo dela não sobe de novo para a placa por isso.
func hide(entries: PackedInt32Array) -> void:
	for entry in entries:
		var placed: Transform3D = _placed_of(entry)

		_hidden[entry] = 1

		if placed.basis != HIDDEN_BASIS:
			placed.basis = HIDDEN_BASIS
			_content.place(_group_of(entry), _instance_indices[entry], placed)


## Todas as plantas de volta como estão de verdade.
func restore() -> void:
	finish()
	_forget_seen()
	_content.remnants.settle(_area, func(_point: Vector3) -> float: return 0.0)
	_hidden.fill(0)
	_shifts.fill(0.0)

	for source_index in _sources.size():
		_restore_group(source_index)


func is_hidden(entry: int) -> bool:
	return _placed_of(entry).basis == HIDDEN_BASIS


func height_of(entry: int) -> float:
	return _placed_of(entry).origin.y


func burns(entry: int) -> bool:
	return _burns[entry]


func spot_of(entry: int) -> Vector3:
	return _chunk_origin + _base_of(entry).origin


## Põe as plantas onde a explosão prevista as deixa (o chão já é o de foresaw): cada grupo troca
## de uma vez, e as anotações das plantas dele também. Devolve quantas plantas ficam para pôr uma a
## uma (settle_part), as dos grupos em que alguém mexeu desde a conta; 0 = já está tudo no lugar.
func settle_as_foreseen(ground: BlastGround) -> int:
	finish()
	_content.remnants.settle(_area, _shift_at.bind(ground))

	# Cópias: o grupo que não troca devolve a anotação das plantas dele a zero, e o previsto delas
	# ainda vale para pô-las uma a uma.
	_hidden = _seen_hidden.duplicate()
	_shifts = _seen_shifts.duplicate()

	for source_index in _sources.size():
		_swap_group(source_index)

	if not _by_plant_entries.is_empty():
		return _by_plant_entries.size()

	_forget_seen()

	return 0


## A parte part.x de part.y das plantas que settle_as_foreseen deixou para pôr uma a uma; a última
## fecha o acerto. Se um acerto comum passou na frente (conform_part), ele já fez tudo.
@warning_ignore("integer_division")
func settle_part(part: Vector2i) -> void:
	var first: int = _by_plant_entries.size() * part.x / part.y
	var last: int = _by_plant_entries.size() * (part.x + 1) / part.y

	if _seen == null:
		return

	for position in range(first, last):
		_settle_entry(_by_plant_entries[position])

	if part.x == part.y - 1:
		_forget_seen()


## Espera a conta da thread, se ainda houver uma (quem solta as plantas antes de usá-las chama: a
## thread guarda os grupos do pedaço, que vai sair da cena).
func finish() -> void:
	if _task == -1:
		return

	OwnThreads.wait_for(_task)
	_task = -1


func _forget_seen() -> void:
	_seen = null
	_by_plant = {}
	_by_plant_entries = PackedInt32Array()
	_seen_after_by_key = {}
	_seen_hidden = PackedByteArray()
	_seen_shifts = PackedFloat32Array()


## Na thread principal: a thread não lê o conteúdo do pedaço, que muda enquanto ela conta.
func _copy_source(group: MultiMeshInstance3D, burns: bool) -> void:
	var key: int = _content.key_of(group)

	_sources.append([group, key, burns])

	if not _before_by_key.has(key):
		_before_by_key[key] = _chunk.flora[key].duplicate()


## Acha as plantas e, com seen, conta onde a explosão prevista deixa cada uma. Só lê as cópias:
## roda numa thread.
func _track(seen: WildsForeseenGround) -> void:
	for source_index in _sources.size():
		_track_group(source_index, seen)

	_seen = seen


@warning_ignore("integer_division")
func _track_group(source_index: int, seen: WildsForeseenGround) -> void:
	var key: int = _sources[source_index][1]
	var before: PackedFloat32Array = _before_by_key[key]
	var after: PackedFloat32Array = _seen_after_by_key.get(key, PackedFloat32Array())
	var corner: Vector2 = Vector2(_chunk_origin.x, _chunk_origin.z)
	var first_entry: int = _source_indices.size()

	for instance_index in before.size() / FLOATS:
		var offset: int = instance_index * FLOATS
		var spot: Vector2 = corner + Vector2(before[offset + ORIGIN_X], before[offset + ORIGIN_Z])

		if _area.has_point(spot):
			_add_entry(source_index, instance_index, spot)

	_spans.append(Vector2i(first_entry, _source_indices.size()))

	if seen == null:
		return

	for entry in range(first_entry, _source_indices.size()):
		after = _foresee_entry(seen, entry, before, after)

	if not after.is_empty():
		_seen_after_by_key[key] = after


## Onde a planta fica no chão seen: o sumiço e a subida dela e, se ela muda, a transformação nova
## em after (as plantas da chave dela, copiadas de before na primeira que muda); devolve after. As
## peças de uma planta (casca, copa) escrevem a mesma coisa.
func _foresee_entry(
	seen: WildsForeseenGround, entry: int, before: PackedFloat32Array, after: PackedFloat32Array
) -> PackedFloat32Array:
	var offset: int = _instance_indices[entry] * FLOATS
	var placed: Transform3D = WildsChunk.read_transform(before, offset)
	var is_burnt: bool = _burns[entry] and seen.burn_at(_spots[entry]) > HIDDEN_BURN
	var shift: float = 0.0 if is_burnt else seen.height_at(_spots[entry]) - _resting_heights[entry]
	var changes: bool = placed.basis != HIDDEN_BASIS and (is_burnt or absf(shift) >= SHIFT_STEP)
	var written: PackedFloat32Array = after

	_seen_hidden.append(int(changes and is_burnt))
	_seen_shifts.append(shift if changes else 0.0)

	if not changes:
		return after

	if written.is_empty():
		written = before.duplicate()

	if is_burnt:
		placed.basis = HIDDEN_BASIS
	else:
		placed.origin.y += shift

	WildsChunk.write_transform(written, offset, placed)

	return written


## Troca o grupo de _sources pelo previsto. Aquele em que alguém mexeu desde a conta entra em
## _by_plant com as plantas dele, que ainda não estão no lugar: a anotação delas volta a zero (como
## antes da conta) até cada uma ser posta.
func _swap_group(source_index: int) -> void:
	var group: MultiMeshInstance3D = _sources[source_index][0]
	var key: int = _sources[source_index][1]
	var span: Vector2i = _spans[source_index]

	if not _seen_after_by_key.has(key):
		return

	if _content.swap(group, _before_by_key[key], _seen_after_by_key[key]):
		return

	_by_plant[group] = true
	_by_plant_entries.append_array(PackedInt32Array(range(span.x, span.y)))

	for entry in range(span.x, span.y):
		_hidden[entry] = 0
		_shifts[entry] = 0.0


## As plantas de um grupo de _sources de volta como estão de verdade. O grupo inteiro desenhado
## igual ao de verdade fica como está (nem sobe de novo para a placa): a comparação é uma só, e
## pega também a planta fora do lugar que nenhuma anotação daqui registrou (a quebrada que o golpe
## desenha na altura do chão, o grupo no meio do acerto planta por planta).
func _restore_group(source_index: int) -> void:
	var group: MultiMeshInstance3D = _sources[source_index][0]
	var real: PackedFloat32Array = _chunk.flora[_sources[source_index][1]]
	var span: Vector2i = _spans[source_index]

	if _content.swap(group, real, real):
		return

	# O chão cobre o grupo todo (quase sempre): um vetor só, em vez de planta por planta.
	if (span.y - span.x) * FLOATS == real.size() and _content.swap(group, [], real):
		return

	for entry in range(span.x, span.y):
		_content.place(group, _instance_indices[entry], _base_of(entry))


## Põe uma planta de um grupo que não deu para trocar onde a explosão prevista a deixa.
func _settle_entry(entry: int) -> void:
	var is_burnt: bool = _seen_hidden[entry] == 1
	var shift: float = _seen_shifts[entry]
	var placed: Transform3D = _base_of(entry)

	# A que o golpe já tirou fica escondida; a que a explosão não mexe fica como está.
	if placed.basis == HIDDEN_BASIS or not (is_burnt or shift != 0.0):
		return

	_hidden[entry] = int(is_burnt)
	_shifts[entry] = shift

	if is_burnt:
		placed.basis = HIDDEN_BASIS
	else:
		placed.origin.y += shift

	_content.place(_group_of(entry), _instance_indices[entry], placed)


func _add_entry(source_index: int, instance_index: int, spot: Vector2) -> void:
	var burns: bool = _sources[source_index][2]
	var bin: Vector2i = _bin_of(Vector3(spot.x, 0.0, spot.y))

	if burns and not _bins.has(bin):
		_bins[bin] = PackedInt32Array()

	if burns:
		_bins[bin].append(_source_indices.size())

	_spots.append(Vector3(spot.x, 0.0, spot.y))
	_hidden.append(0)
	_shifts.append(0.0)
	_source_indices.append(source_index)
	_keys.append(_sources[source_index][1])
	_instance_indices.append(instance_index)
	_burns.append(burns)
	_resting_heights.append(_chunk.height_at(spot.x, spot.y))


## A planta é guardada nas coordenadas do pedaço; a altura (y) já é a do mundo e o pedaço fica no
## y zero, então o ponto do mundo só soma o canto do pedaço em x e z.
## Quase todas já estão no lugar: só a que muda lê a transformação, o mais caro daqui.
func _conform_entry(ground: BlastGround, entry: int) -> void:
	var spot: Vector3 = _spots[entry]
	var is_burnt: bool = _burns[entry] and ground.burn_at(spot) > HIDDEN_BURN
	var shift: float = 0.0 if is_burnt else ground.height_at(spot) - _resting_heights[entry]
	var is_in_place: bool = is_burnt or absf(shift - _shifts[entry]) < SHIFT_STEP
	var placed: Transform3D

	if int(is_burnt) == _hidden[entry] and is_in_place:
		return

	placed = _base_of(entry)

	# A que o golpe tirou já está escondida.
	if placed.basis == HIDDEN_BASIS:
		return

	_hidden[entry] = int(is_burnt)
	_shifts[entry] = shift

	if is_burnt:
		placed.basis = HIDDEN_BASIS
	else:
		placed.origin.y += shift

	_content.place(_group_of(entry), _instance_indices[entry], placed)


## Quanto o chão em world está acima de onde o pedaço nasceu.
func _shift_at(world: Vector3, ground: BlastGround) -> float:
	return ground.height_at(world) - _content.chunk().height_at(world.x, world.z)


func _group_of(entry: int) -> MultiMeshInstance3D:
	return _sources[_source_indices[entry]][0]


func _base_of(entry: int) -> Transform3D:
	return _content.base_transform(_keys[entry], _instance_indices[entry])


func _placed_of(entry: int) -> Transform3D:
	return _content.placed_transform(_group_of(entry), _instance_indices[entry])


static func _bin_of(world_point: Vector3) -> Vector2i:
	return Vector2i(floori(world_point.x / BIN_SIZE), floori(world_point.z / BIN_SIZE))
