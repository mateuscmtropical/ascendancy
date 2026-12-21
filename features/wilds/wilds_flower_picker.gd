class_name WildsFlowerPicker
extends Node3D
## Colher flor no mundo gerado: a flor não cai quando se destrói nada, o jogador a pé chega perto
## (PICK_REACH) e aperta interagir. A cada SCAN_SECONDS acha a flor em pé mais perto (as espécies
## de GatheredItems.FLOWER_BY_KIND, plantas de chunk.flora) e mostra o aviso em cima dela; colher a
## tira do mundo como o estrago de WildsBreakables (Damage.GONE: não volta quando o pedaço
## recarrega) e põe a flor na bolsa. Montado, não colhe.

const PROMPT_ACTION: StringName = &"interact"
const PROMPT_TEXT: String = "Pick flower"
const PROMPT_LIFT: float = 0.6
const PICK_REACH: float = 1.4
## A flor tem de estar mais ou menos na altura dos pés.
const PICK_HEIGHT: float = 1.5
const SCAN_SECONDS: float = 0.15

var streamer: WildsStreamer
var harm: WildsFloraDamage
## Callable(WildsChunk) -> WildsFloraIndex, o do WildsBreakables.
var index_of: Callable

var _content: WildsChunkContent
var _plant: Vector2i
var _spot: Vector3
var _best_distance: float = INF
var _clock: float = 0.0
var _prompt: Label3D = Label3D.new()


func _ready() -> void:
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.top_level = true
	_prompt.font_size = 40
	_prompt.outline_size = 10
	_prompt.pixel_size = 0.003
	_prompt.visible = false
	_prompt.text = InputHints.prompt(PROMPT_ACTION, PROMPT_TEXT)
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_clock += delta

	if _clock >= SCAN_SECONDS:
		_clock = 0.0
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _content == null or not event.is_action_pressed(PROMPT_ACTION):
		return

	get_viewport().set_input_as_handled()
	pick()


## Procura de novo a flor mais perto de quem anda (nenhuma se ele está montado ou longe delas).
func refresh() -> void:
	var walker: PlayerController = streamer.focus as PlayerController
	var center: Vector2

	_content = null
	_best_distance = INF

	if walker != null and not walker.is_riding():
		center = Vector2(walker.global_position.x, walker.global_position.z)
		streamer.views_in(Rect2(center, Vector2.ZERO).grow(PICK_REACH)).map(
			_look_in.bind(center, walker.global_position.y)
		)

	_prompt.visible = _content != null

	if _content != null:
		_prompt.global_position = _spot + Vector3.UP * PROMPT_LIFT


## A flor que o aviso mostra, ou vazio.
func target_item() -> StringName:
	if _content == null:
		return &""

	return GatheredItems.FLOWER_BY_KIND[WildsFlora.kind_of(_plant.x)]


## Colhe a flor do aviso: ela some do mundo e vai para a bolsa. Falso se não havia nenhuma.
func pick() -> bool:
	var item: StringName = target_item()

	if not is_instance_valid(_content) or item == &"":
		return false

	harm.note(_content, _plant.x, _plant.y, WildsBreakables.Damage.GONE)
	WildsHarvest.give(get_tree(), item, 1)
	_content = null
	_prompt.visible = false

	return true


func _look_in(view: WildsChunkView, center: Vector2, height: float) -> void:
	var content: WildsChunkContent = view.content()
	var area: Rect2

	if content == null or content.chunk() == null:
		return

	area = Rect2(center, Vector2.ZERO).grow(PICK_REACH)

	for kind: WildsFlora.Kind in GatheredItems.FLOWER_BY_KIND:
		_look_kind(content, kind, area, center, height)


func _look_kind(
	content: WildsChunkContent, kind: WildsFlora.Kind, area: Rect2, center: Vector2, height: float
) -> void:
	var chunk: WildsChunk = content.chunk()
	var cells: int = WildsFlora.rules()[kind].cells
	var cell_size: float
	var corner: Vector2
	var first: Vector2i
	var last: Vector2i
	var span: Vector2i

	if cells <= 1:
		if chunk.flora.has(kind):
			_scan_key(content, kind, center, height)

		return

	cell_size = WildsChunk.SIZE / cells
	corner = Vector2(chunk.origin().x, chunk.origin().z)
	first = Vector2i(((area.position - corner) / cell_size).floor()).clampi(0, cells - 1)
	last = Vector2i(((area.end - corner) / cell_size).floor()).clampi(0, cells - 1)
	span = last - first + Vector2i.ONE

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var cell: Vector2i = first + Vector2i(offset % span.x, offset / span.x)
		var key: int = WildsFlora.kind_key(kind, cell.y * cells + cell.x)

		if chunk.flora.has(key):
			_scan_key(content, key, center, height)


@warning_ignore("integer_division")
func _scan_key(content: WildsChunkContent, key: int, center: Vector2, height: float) -> void:
	var chunk: WildsChunk = content.chunk()
	var buffer: PackedFloat32Array = chunk.flora[key]
	var origin: Vector3 = chunk.origin()

	for index in buffer.size() / WildsFloraIndex.FLOATS:
		var offset: int = index * WildsFloraIndex.FLOATS
		var spot: Vector3
		var distance: float

		if WildsFloraIndex.is_hidden(buffer, offset):
			continue

		spot = (
			origin
			+ Vector3(
				buffer[offset + WildsFloraIndex.ORIGIN_X],
				buffer[offset + WildsFloraIndex.ORIGIN_Y],
				buffer[offset + WildsFloraIndex.ORIGIN_Z]
			)
		)
		distance = center.distance_to(Vector2(spot.x, spot.z))

		if (
			distance <= PICK_REACH
			and distance < _best_distance
			and absf(spot.y - height) <= PICK_HEIGHT
		):
			_best_distance = distance
			_content = content
			_plant = Vector2i(key, index)
			_spot = spot
