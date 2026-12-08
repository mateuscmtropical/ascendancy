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
	var index: WildsFloraIndex

	if content == null or content.chunk() == null:
		return

	index = index_of.call(content.chunk())
	index.plants_within(center, PICK_REACH).map(_consider.bind(content, center, height))


func _consider(plant: Vector2i, content: WildsChunkContent, center: Vector2, height: float) -> void:
	var placed: Transform3D = content.base_transform(plant.x, plant.y)
	var spot: Vector3 = content.chunk().origin() + placed.origin
	var distance: float = center.distance_to(Vector2(spot.x, spot.z))
	var is_flower: bool = GatheredItems.FLOWER_BY_KIND.has(WildsFlora.kind_of(plant.x))

	if not is_flower or placed.basis == WildsChunkContent.NOTHING.basis:
		return

	if distance >= _best_distance or absf(spot.y - height) > PICK_HEIGHT:
		return

	_best_distance = distance
	_content = content
	_plant = plant
	_spot = spot
