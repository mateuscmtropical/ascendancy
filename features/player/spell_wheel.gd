class_name SpellWheel
extends CanvasLayer
## Roda de magias. Segurar `spell_wheel` (Q) abre a roda no meio da tela, sem cursor: mexer o
## mouse aponta uma direção e acende a magia daquele lado (a câmera fica parada enquanto isso).
## Clicar (`attack_punch`) escolhe a magia acesa e já começa a carregar; soltar o clique dispara.
## A magia que se desenha (corte) não: o clique a escolhe e a cena do corte já abre (tela fecha,
## câmera parada); um novo clique segurado risca e carrega, soltar dispara. Assim o clique da
## escolha não vira o começo do risco. Carga cheia segurada fica esperando, só soltar dispara; botão
## direito carregando ou armado desiste. Soltar o Q sem clicar cancela; um toque curto no Q
## não abre nada (a roda só abre depois de OPEN_HOLD_SECONDS segurando). Interagir (montar na
## Mula, passagem secreta) é o F e o inventário o E, separados da roda. Carregando uma magia
## mirada sem risco (bola de fogo) aparece uma mira pequena no meio da tela.

signal opened
signal closed
signal spell_chosen(index: int)

const WHEEL_ACTION: StringName = &"spell_wheel"
const CAST_ACTION: StringName = &"attack_punch"
## Botão direito carregando desiste da magia.
const CANCEL_ACTION: StringName = &"attack_kick"
const OPEN_HOLD_SECONDS: float = 0.15
## Mana de cada magia (pelo class_name): a explosão pede a barra cheia (é o golpe final).
const MANA_BY_SPELL: Dictionary[StringName, float] = {
	&"FireballSpell": 25.0,
	&"CleaveSpell": 35.0,
	&"ExplosionSpell": 100.0,
}
## Quanto o mouse anda (pixels de movimento relativo) até a direção valer, e o teto do ponteiro.
const AIM_DEAD_ZONE: float = 24.0
const AIM_REACH: float = 140.0
const DIAL_RADIUS: float = 230.0
const DIAL_HOLE: float = 78.0
const ARC_POINTS: int = 24
const SLICE_GAP: float = 0.04
const DIM_COLOR: Color = Color(0.06, 0.05, 0.1, 0.55)
const LABEL_COLOR: Color = Color(1.0, 0.97, 0.9)
const LABEL_SIZE: int = 20
## Lado do símbolo da magia na fatia (px); a fatia acesa cresce junto com o raio.
const ICON_SIZE: float = 116.0
## Quanto o símbolo puxa a cor da magia (0 = o dourado do desenho, 1 = só a cor da fatia).
const ICON_TINT: float = 0.12
const ICON_DIM_ALPHA: float = 0.85
## Símbolo um pouco para dentro do meio da fatia e o nome logo abaixo dele.
const ICON_INWARD: float = 6.0
const LABEL_BELOW_ICON: float = 0.64
const POINTER_RADIUS: float = 7.0
## Fatia e símbolo da magia que a mana não paga ficam apagados assim.
const UNAFFORDABLE_ALPHA: float = 0.35
## Mira: quatro traços em volta de um ponto, com contorno escuro para aparecer no céu claro.
const CROSSHAIR_GAP: float = 5.0
const CROSSHAIR_ARM: float = 9.0
const CROSSHAIR_WIDTH: float = 2.0
const CROSSHAIR_OUTLINE: float = 2.0
const CROSSHAIR_DOT: float = 1.6
const CROSSHAIR_COLOR: Color = Color(1.0, 0.97, 0.9, 0.95)
const CROSSHAIR_OUTLINE_COLOR: Color = Color(0.17, 0.13, 0.21, 0.6)
const CROSSHAIR_ARMS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]

## Magias da roda, na ordem em volta do relógio a partir do topo.
@export var spells: Array[Node3D] = []
@export var spell_names: PackedStringArray = []
@export var spell_colors: PackedColorArray = []
## Símbolo de cada magia (PNG com alfa, desenho claro), na mesma ordem de `spells`.
@export var spell_icons: Array[Texture2D] = []
@export var player: PlayerController

var is_open: bool = false
var selected_index: int = -1
var charging_spell: Node3D
## Magia desenhada já escolhida, esperando o clique que começa o risco.
var armed_spell: Node3D

var _is_wheel_held: bool = false
var _held_seconds: float = 0.0
var _aim: Vector2 = Vector2.ZERO
var _dial: Control = Control.new()
var _crosshair: Control = Control.new()


func _ready() -> void:
	layer = 5
	_dial.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.draw.connect(_draw_dial)
	_dial.visible = false
	add_child(_dial)
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_crosshair.visible = false
	add_child(_crosshair)


func _process(delta: float) -> void:
	# Dentro dos muros da vila não há magia: a roda fecha e o que estava na mão se desfaz.
	if player != null and PlayerCombat.is_at_peace(player):
		release_wheel()

		if armed_spell != null or charging_spell != null:
			cancel_cast()

	if _crosshair.visible:
		_crosshair.queue_redraw()

	if not _is_wheel_held or is_open:
		return

	advance(delta)


## O E entra pelo _unhandled_input (quem está perto da Mula ou da passagem fica com o toque); o
## mouse e o clique entram antes de todos enquanto a roda está aberta ou a magia carrega.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(WHEEL_ACTION) and not event.is_echo():
		press_wheel()

	if event.is_action_released(WHEEL_ACTION):
		release_wheel()


func _input(event: InputEvent) -> void:
	var is_busy: bool = is_open or charging_spell != null or armed_spell != null

	if not is_busy:
		return

	if event is InputEventMouseMotion and is_open:
		point((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()

	# Na cena do corte a câmera fica parada e o mouse leva a faísca até onde o risco vai começar.
	if event is InputEventMouseMotion and armed_spell != null and charging_spell == null:
		armed_spell.call(&"aim_stroke", (event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion and draws_stroke():
		charging_spell.call(&"draw_stroke", (event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()

	if event.is_action_pressed(CAST_ACTION):
		_press_cast_now()
		get_viewport().set_input_as_handled()

	if event.is_action_released(CAST_ACTION) and charging_spell != null:
		release_cast()
		get_viewport().set_input_as_handled()

	if event.is_action_pressed(CANCEL_ACTION) and (charging_spell != null or armed_spell != null):
		cancel_cast()
		get_viewport().set_input_as_handled()


func press_wheel() -> void:
	_is_wheel_held = true
	_held_seconds = 0.0


## Conta o tempo do Q segurado e abre a roda passado OPEN_HOLD_SECONDS.
func advance(delta: float) -> void:
	_held_seconds += delta

	if _held_seconds >= OPEN_HOLD_SECONDS and _can_cast():
		_open()


## Soltar o E: com a roda aberta e sem clique, cancela.
func release_wheel() -> void:
	_is_wheel_held = false

	if is_open:
		_close()


## Movimento do mouse com a roda aberta: empurra o ponteiro e acende a magia daquele lado.
func point(relative: Vector2) -> void:
	_aim = (_aim + relative).limit_length(AIM_REACH)
	selected_index = _index_at(_aim)
	_dial.queue_redraw()


## A magia que carrega agora é desenhada: o mouse risca a tela em vez de girar a câmera.
func draws_stroke() -> bool:
	return charging_spell != null and charging_spell.has_method(&"draw_stroke")


## Clique com a roda aberta: escolhe a magia acesa e fecha a roda. A desenhada fica armada; as
## outras já começam a carregar. Sem mana para ela, a roda só fecha (a fatia já estava apagada).
func press_cast() -> void:
	var index: int = selected_index

	if index < 0:
		return

	# O E ainda apertado não reabre a roda: só um novo aperto abre.
	_is_wheel_held = false
	_close()
	spell_chosen.emit(index)

	if not can_afford(spells[index]):
		return

	if spells[index].has_method(&"draw_stroke"):
		armed_spell = spells[index]
		armed_spell.call(&"arm")

		return

	_charge(spells[index])


## Clique com a magia desenhada armada: começa o risco e a carga. Se a mana não paga mais, a cena
## do corte fecha em vez de ficar parada esperando.
func press_armed() -> void:
	var spell: Node3D = armed_spell

	armed_spell = null

	if spell == null:
		return

	if not can_afford(spell):
		spell.call(&"disarm")

		return

	_charge(spell)


## A mana na barra paga esta magia (MANA_BY_SPELL); sem barra de mana, tudo paga.
func can_afford(spell: Node3D) -> bool:
	var vitals: Vitals = _vitals()

	return vitals == null or vitals.value(Vitals.Pool.MANA) >= _mana_cost(spell)


## Soltar o clique dispara a magia que carregava (cheia ou não).
func release_cast() -> void:
	var spell: Node3D = charging_spell
	var vitals: Vitals = _vitals()

	charging_spell = null
	_crosshair.visible = false

	if vitals != null:
		vitals.spend(Vitals.Pool.MANA, _mana_cost(spell))

	spell.call(&"release")


## Botão direito carregando ou armado: a magia apaga sem disparar.
func cancel_cast() -> void:
	var spell: Node3D = charging_spell

	if armed_spell != null:
		armed_spell.call(&"disarm")

	armed_spell = null
	charging_spell = null
	_crosshair.visible = false

	if spell != null:
		spell.call(&"cancel")


func _press_cast_now() -> void:
	if is_open:
		press_cast()
	elif armed_spell != null and charging_spell == null:
		press_armed()


## A carga só abre se a mana paga a magia (MANA_BY_SPELL); ela sai da barra ao soltar, então
## desistir (botão direito) não custa nada.
func _charge(spell: Node3D) -> void:
	if not can_afford(spell):
		return

	charging_spell = spell
	charging_spell.call(&"begin_charge")
	_crosshair.visible = charging_spell.has_method(&"aim_at") and not draws_stroke()


func _can_cast() -> bool:
	var is_free: bool = not player.is_riding() and not player.is_flying

	return player.is_input_enabled and is_free and not spells.is_empty()


func _open() -> void:
	if armed_spell != null:
		armed_spell.call(&"disarm")

	is_open = true
	armed_spell = null
	_aim = Vector2.ZERO
	selected_index = -1
	_dial.visible = true
	_dial.queue_redraw()
	opened.emit()


func _close() -> void:
	is_open = false
	_dial.visible = false
	closed.emit()


## Fatia apontada pelo ponteiro (topo = 0, em volta do relógio), ou -1 perto do meio.
func _index_at(aim: Vector2) -> int:
	var slice: float = TAU / spells.size()
	var clockwise_from_top: float = fposmod(aim.angle() + PI / 2.0 + slice / 2.0, TAU)

	if aim.length() < AIM_DEAD_ZONE:
		return -1

	return int(clockwise_from_top / slice) % spells.size()


func _draw_dial() -> void:
	var center: Vector2 = _dial.size / 2.0

	_dial.draw_circle(center, DIAL_RADIUS + 12.0, DIM_COLOR)

	for index in spells.size():
		_draw_slice(center, index)

	if _aim.length() >= AIM_DEAD_ZONE:
		_dial.draw_circle(
			center + _aim.normalized() * (DIAL_HOLE - 14.0), POINTER_RADIUS, LABEL_COLOR
		)


func _draw_slice(center: Vector2, index: int) -> void:
	var slice: float = TAU / spells.size()
	var start: float = -PI / 2.0 - slice / 2.0 + slice * index + SLICE_GAP
	var end: float = start + slice - SLICE_GAP * 2.0
	var is_lit: bool = index == selected_index
	var reach: float = DIAL_RADIUS * (1.08 if is_lit else 1.0)
	var color: Color = spell_colors[index]
	var outline: PackedVector2Array = PackedVector2Array()
	var middle: Vector2 = Vector2.from_angle((start + end) / 2.0)
	var font: Font = ThemeDB.fallback_font
	var label: String = spell_names[index]
	var label_width: float = (
		font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
	)
	var icon: Texture2D = spell_icons[index] if index < spell_icons.size() else null
	var growth: float = reach / DIAL_RADIUS
	var icon_side: float = ICON_SIZE * growth
	var slice_middle: Vector2 = center + middle * ((DIAL_HOLE + reach) / 2.0 - ICON_INWARD)
	var label_spot: Vector2 = slice_middle
	var icon_color: Color = Color.WHITE.lerp(spell_colors[index], ICON_TINT)
	var dim: float = 1.0 if can_afford(spells[index]) else UNAFFORDABLE_ALPHA

	color.a = (0.85 if is_lit else 0.3) * dim

	for step in ARC_POINTS + 1:
		outline.append(
			center + Vector2.from_angle(lerpf(start, end, float(step) / ARC_POINTS)) * reach
		)

	for step in ARC_POINTS + 1:
		var angle: float = lerpf(end, start, float(step) / ARC_POINTS)

		outline.append(center + Vector2.from_angle(angle) * DIAL_HOLE)

	_dial.draw_colored_polygon(outline, color)

	if icon != null:
		icon_color.a = (1.0 if is_lit else ICON_DIM_ALPHA) * dim
		label_spot.y += icon_side * LABEL_BELOW_ICON
		_dial.draw_texture_rect(
			icon,
			Rect2(slice_middle - Vector2.ONE * icon_side / 2.0, Vector2.ONE * icon_side),
			false,
			icon_color
		)

	_dial.draw_string(
		font,
		label_spot + Vector2(-label_width / 2.0, LABEL_SIZE / 3.0),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		LABEL_SIZE,
		LABEL_COLOR
	)


func _draw_crosshair() -> void:
	var center: Vector2 = _crosshair_center()

	for arm in CROSSHAIR_ARMS:
		var start: Vector2 = center + arm * CROSSHAIR_GAP
		var end: Vector2 = center + arm * (CROSSHAIR_GAP + CROSSHAIR_ARM)

		_crosshair.draw_line(
			start - arm,
			end + arm,
			CROSSHAIR_OUTLINE_COLOR,
			CROSSHAIR_WIDTH + CROSSHAIR_OUTLINE * 2.0
		)
		_crosshair.draw_line(start, end, CROSSHAIR_COLOR, CROSSHAIR_WIDTH)

	_crosshair.draw_circle(center, CROSSHAIR_DOT + CROSSHAIR_OUTLINE, CROSSHAIR_OUTLINE_COLOR)
	_crosshair.draw_circle(center, CROSSHAIR_DOT, CROSSHAIR_COLOR)


## O meio da tela, ou o alvo travado na tela (a magia vai nele).
func _crosshair_center() -> Vector2:
	var lock: TargetLock = player.get_node_or_null(^"TargetLock") as TargetLock
	var camera: Camera3D = get_viewport().get_camera_3d()
	var point: Vector3 = lock.aim_point() if lock != null else Vector3.INF

	if not point.is_finite() or camera == null or camera.is_position_behind(point):
		return (_crosshair.size / 2.0).round()

	return camera.unproject_position(point).round()


func _mana_cost(spell: Node3D) -> float:
	var spell_name: StringName = spell.get_script().get_global_name()

	return MANA_BY_SPELL.get(spell_name, 0.0)


func _vitals() -> Vitals:
	return player.get_node_or_null(^"Vitals") as Vitals
