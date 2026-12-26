class_name WorldMapScreen
extends CanvasLayer
## O mapa do andar (tecla N; M já chama a montaria), que começa em branco e vai se desenhando por
## onde o jogador passa (pedido do dono, 09/12 e 19/12). Referências: Valheim (a névoa abre em
## círculo à volta dele e a roda do mouse aproxima) e Skyrim (o nome do lugar só aparece depois de
## descoberto). Pausa o jogo, como o inventário. O que se viu é do ExploredMap; o desenho
## (art/map/floor1.webp) sai de tools_src/paint_world_map.py e só vale para a semente padrão.
## Para testar (o dono, 20/12: "ficar andando tudo isso é uma merda"), o botão direito leva o
## herói até o ponto, como o .go do GM de World of Warcraft e o marcador dos menus de teste de
## GTA V; como o painel de admin, só existe na versão de desenvolvimento.

## O botão direito escolheu ir para spot (x e z do mundo); o mapa já fechou.
signal travel_chosen(spot: Vector2)

const TOGGLE_ACTION: StringName = &"map"
const CLOSE_ACTION: StringName = &"toggle_menu"
const FLOOR_NUMBER: int = 1
const PICTURE: Texture2D = preload("res://art/map/floor1.webp")
const SHADER: Shader = preload("res://features/map/world_map.gdshader")
const CHECK_SECONDS: float = 0.5
## De quanto em quanto o que se abriu vai para o disco (fechar o jogo também guarda).
const KEEP_SECONDS: float = 10.0
## Metros do mundo na altura da tela: o mais perto, ao abrir e o mais longe.
const METERS_CLOSEST: float = 500.0
const METERS_ON_OPEN: float = 1600.0
const METERS_FARTHEST: float = 10500.0
const ZOOM_STEP: float = 1.25
const REFERENCE_HEIGHT: float = 1080.0
const KEYS_HEIGHT: float = 56.0
const TEXT_SIZE: int = 24
const INK: Color = Color("3a2a14")
const HALO: Color = Color("f3e6c4")
const KEYS_BACK: Color = Color(0.95, 0.9, 0.77, 0.75)
const HERO_COLOR: Color = Color("c8321e")
const KEYS_TEXT: String = "Drag: move     Wheel: zoom     N / Esc: close"
const TRAVEL_TEXT: String = "     Right click: teleport (admin)"
const TOWN_NAME: String = "Home Town"
## Os lugares do plano do dono têm nome de rascunho (FloorLayout); estes são os que o jogo mostra.
const SHOWN_NAMES: Dictionary[String, String] = {
	"Big city": "Glasshaven",
	"Medium city": "Spirewick",
	"West village": "Westfold",
	"East village": "Eastwater",
	"North post": "North Watch",
	"Middle post": "Middle Watch",
	"East post": "East Watch",
}
const ANCHOR_NAME: String = "Anchorfoot"
const HOLDFAST_NAME: String = "Holdfast"
## O mapa já traz o desenho do lugar: o nome fica debaixo dele, a tantos metros do meio
## (tools_src/paint_world_map.py), e a tantos pontos da tela quando o desenho é pequeno.
const NAME_DROPS: Dictionary[String, float] = {
	"Glasshaven": 215.0,
	"Spirewick": 140.0,
	TOWN_NAME: 92.0,
	LAKE_NAME: 140.0,
	ANCHOR_NAME: 75.0,
	HOLDFAST_NAME: 90.0,
}
const NAME_DROP: float = 34.0
const NAME_GAP: float = 24.0
## A praça do povoado, à frente do portão da muralha.
const ANCHOR_FRONT: float = 60.0
const LAKE_NAME: String = "Great Lake"
const BARROW_NAME: String = "Old Barrow"
const BARROW_COLOR: Color = Color("e0902c")
const CROSS_COLOR: Color = Color("c8321f")
## Um lugar conta como descoberto quando o meio dele já clareou mais que isto.
const FOUND_SHARE: float = 0.5
## A ponta de flecha do herói, virada para cima (norte).
const HERO_ARROW: PackedVector2Array = [
	Vector2(0.0, -17.0), Vector2(11.0, 13.0), Vector2(0.0, 6.0), Vector2(-11.0, 13.0)
]

@export var player: PlayerController

var explored: ExploredMap = ExploredMap.new()
## O ponto do mundo (x, z) no meio da tela.
var center: Vector2 = Vector2.ZERO
var meters_high: float = METERS_ON_OPEN

## Onde está a colina que anda agora (x, z do mundo); vazio, o andar não tem uma.
var barrow_spot: Callable

var _paper: ColorRect = ColorRect.new()
var _marks: Control = Control.new()
var _material: ShaderMaterial = ShaderMaterial.new()
var _places: Array[Dictionary] = []
var _seconds_to_check: float = 0.23
var _seconds_to_keep: float = KEEP_SECONDS
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _is_foreman_marked: bool = false
var _has_foreman_mark: bool = false


func _ready() -> void:
	layer = 21
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_places = _places_of(FloorLayout.of_floor(FLOOR_NUMBER))
	_material.shader = SHADER
	_material.set_shader_parameter(&"picture", PICTURE)
	_material.set_shader_parameter(&"explored", explored.texture)
	_paper.material = _material
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.gui_input.connect(_on_paper_input)
	add_child(_paper)
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_paper.resized.connect(_show_view)


func _process(delta: float) -> void:
	_seconds_to_check -= delta

	if _seconds_to_check > 0.0 or player == null:
		return

	_seconds_to_check = CHECK_SECONDS
	explored.reveal_around(_flat(player.global_position))
	_seconds_to_keep -= CHECK_SECONDS

	if _seconds_to_keep <= 0.0:
		_seconds_to_keep = KEEP_SECONDS
		explored.keep()


func _exit_tree() -> void:
	explored.keep(true)


## O mapa volta como a última sessão o deixou e passa a ser guardado.
func open_book() -> void:
	explored.open_book()
	GameExit.closing.connect(explored.keep.bind(true))


func _input(event: InputEvent) -> void:
	if not visible:
		return

	# Aberto, nenhuma tecla passa para o jogo ou para as outras telas.
	if event is InputEventKey:
		get_viewport().set_input_as_handled()

	if event.is_action_pressed(CLOSE_ACTION) or event.is_action_pressed(TOGGLE_ACTION):
		set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(TOGGLE_ACTION) and not event.is_echo() and _can_open():
		get_viewport().set_input_as_handled()
		set_open(true)


func set_open(should_open: bool) -> void:
	if should_open == visible:
		return

	visible = should_open
	get_tree().paused = should_open

	if not should_open:
		Input.mouse_mode = _mouse_mode_before

		return

	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_is_foreman_marked = ForemanDig.is_marked()
	_has_foreman_mark = true
	explored.reveal_around(_flat(player.global_position))
	center = _flat(player.global_position)
	_show_view()


## Aproxima (steps > 0) ou afasta com o ponto do mundo embaixo de at (na tela) parado no lugar.
func zoom(steps: float, at: Vector2) -> void:
	var under: Vector2 = world_at(at)

	meters_high = clampf(meters_high / pow(ZOOM_STEP, steps), METERS_CLOSEST, METERS_FARTHEST)
	center += under - world_at(at)
	_show_view()


## Arrasta o mapa por pixels da tela.
func pan(pixels: Vector2) -> void:
	center -= pixels * _meters_per_pixel()
	_show_view()


## O ponto do mundo (x, z) embaixo do ponto at da tela.
func world_at(at: Vector2) -> Vector2:
	return center + (at - _paper.size * 0.5) * _meters_per_pixel()


func screen_at(point: Vector2) -> Vector2:
	return (point - center) / _meters_per_pixel() + _paper.size * 0.5


## Os lugares já descobertos: {name, spot}.
func found_places() -> Array[Dictionary]:
	return _places.filter(
		func(place: Dictionary) -> bool: return explored.share_at(place["spot"]) >= FOUND_SHARE
	)


static func _places_of(layout: FloorLayout) -> Array[Dictionary]:
	var found: Array[Dictionary] = [{"name": TOWN_NAME, "spot": Vector2.ZERO}]

	for entry: Dictionary in layout.towns + layout.posts + layout.bandit_camps:
		found.append(
			{
				"name": SHOWN_NAMES.get(entry["name"], entry["name"]),
				"spot": FloorLayout.spot_of(entry)
			}
		)

	found.append(
		{"name": ANCHOR_NAME, "spot": AnchorGround.GATE - AnchorGround.UPHILL * ANCHOR_FRONT}
	)
	found.append({"name": HOLDFAST_NAME, "spot": HoldfastGround.TREE})

	if not layout.lake.is_empty():
		found.append({"name": LAKE_NAME, "spot": FloorLayout.spot_of(layout.lake)})

	return found


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _can_open() -> bool:
	return player != null and player.is_input_enabled and not get_tree().paused


func _meters_per_pixel() -> float:
	return meters_high / maxf(_paper.size.y, 1.0)


func _show_view() -> void:
	var limit: Vector2 = Vector2.ONE * WildsTerrain.WORLD_HALF_SIZE
	var world_side: float = WildsTerrain.WORLD_HALF_SIZE * 2.0

	center = center.clamp(-limit, limit)
	_material.set_shader_parameter(&"center", ExploredMap.uv_of(center))
	_material.set_shader_parameter(&"extent", _paper.size * _meters_per_pixel() / world_side)
	_marks.queue_redraw()


func _on_paper_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	var steps_by_button: Dictionary = {MOUSE_BUTTON_WHEEL_UP: 1.0, MOUSE_BUTTON_WHEEL_DOWN: -1.0}

	if button != null and button.pressed and steps_by_button.has(button.button_index):
		zoom(steps_by_button[button.button_index], button.position)
	elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		_travel_to(button.position)
	elif motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan(motion.relative)


func _travel_to(at: Vector2) -> void:
	var spot: Vector2 = WildsTerrain.keep_inside(world_at(at))

	if not OS.is_debug_build():
		return

	set_open(false)
	travel_chosen.emit(spot)


func _draw_marks() -> void:
	var scale: float = _paper.size.y / REFERENCE_HEIGHT

	for place in found_places():
		_draw_place(place, scale)

	if barrow_spot.is_valid():
		_draw_barrow(scale)

	if not _has_foreman_mark:
		_is_foreman_marked = ForemanDig.is_marked()
		_has_foreman_mark = true

	if _is_foreman_marked:
		_draw_cross(ForemanSpot.SPOT, scale)

	_draw_hero(scale)
	_draw_keys(scale)


func _draw_place(place: Dictionary, scale: float) -> void:
	var drop: float = NAME_DROPS.get(place["name"], NAME_DROP) / _meters_per_pixel()

	_write(place["name"], screen_at(place["spot"]) + Vector2(0.0, drop + NAME_GAP * scale), scale)


## Ela muda de lugar: a marca é maior que a dos lugares e tem cor própria.
func _draw_barrow(scale: float) -> void:
	var spot: Vector2 = screen_at(barrow_spot.call())

	_marks.draw_circle(spot, 12.0 * scale, HALO, true, -1.0, true)
	_marks.draw_circle(spot, 9.0 * scale, BARROW_COLOR, true, -1.0, true)
	_write(BARROW_NAME, spot + Vector2(0.0, -20.0 * scale), scale)


## O X do mapa do Capataz (ForemanDig), riscado à mão: aparece mesmo onde o herói não esteve.
func _draw_cross(place: Vector3, scale: float) -> void:
	var spot: Vector2 = screen_at(_flat(place))

	for look: Array in [[HALO, 8.0], [CROSS_COLOR, 4.5]]:
		_marks.draw_line(
			spot + Vector2(-11.0, -10.0) * scale,
			spot + Vector2(10.0, 11.0) * scale,
			look[0],
			look[1] * scale,
			true
		)
		_marks.draw_line(
			spot + Vector2(10.0, -12.0) * scale,
			spot + Vector2(-10.0, 10.0) * scale,
			look[0],
			look[1] * scale,
			true
		)


func _draw_hero(scale: float) -> void:
	var forward: Vector2 = _flat(player.model_forward())
	var turn: Transform2D = Transform2D(
		Vector2.UP.angle_to(forward), screen_at(_flat(player.global_position))
	)
	var arrow: PackedVector2Array = turn.scaled_local(Vector2.ONE * scale) * HERO_ARROW
	var edge: PackedVector2Array = arrow.duplicate()

	edge.append(arrow[0])
	_marks.draw_colored_polygon(arrow, HERO_COLOR)
	_marks.draw_polyline(edge, HALO, 3.0 * scale, true)


func _draw_keys(scale: float) -> void:
	var strip: Rect2 = Rect2(
		0.0, _marks.size.y - KEYS_HEIGHT * scale, _marks.size.x, KEYS_HEIGHT * scale
	)

	_marks.draw_rect(strip, KEYS_BACK)
	_write(
		KEYS_TEXT + (TRAVEL_TEXT if OS.is_debug_build() else ""),
		strip.get_center() + Vector2(0.0, TEXT_SIZE * 0.35 * scale),
		scale
	)


## Texto centrado em x, com halo de papel.
func _write(text: String, at: Vector2, scale: float) -> void:
	var font: Font = InventoryStyle.font(800)
	var size: int = roundi(TEXT_SIZE * scale)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var corner: Vector2 = at - Vector2(width * 0.5, 0.0)

	_marks.draw_string_outline(
		font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, roundi(8.0 * scale), HALO
	)
	_marks.draw_string(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
