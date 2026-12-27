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
## mirada sem risco (bola de fogo) aparece uma mira pequena no meio da tela. Magia que pede mais
## inteligência do que o herói tem (HeroAttributes.INTELLIGENCE_BY_SPELL) fica apagada na roda com
## a inteligência que falta escrita embaixo, e não abre nem gasta mana.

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
	&"DragonSpell": 80.0,
}
## Solta sem carga, a magia custa só esta parte da mana, subindo com a carga até a mana inteira (no
## Elden Ring e no Genshin o golpe carregado custa mais): o toque rápido da bola de fogo sai por 8.
## A carga só começa com a mana inteira na barra, para não carregar além do que se paga.
const QUICK_MANA_SHARE_BY_SPELL: Dictionary[StringName, float] = {
	&"FireballSpell": 0.32,
}
## Quanto o mouse anda (pixels de movimento relativo) até a direção valer: o mesmo da
## RadialDial, que desenha a roda.
const AIM_REACH: float = RadialDial.AIM_REACH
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
## A fatia acesa (-1 = nenhuma); vive na RadialDial.
var selected_index: int:
	get:
		return _dial.selected_index
	set(value):
		_dial.selected_index = value
var charging_spell: Node3D
## Magia desenhada já escolhida, esperando o clique que começa o risco.
var armed_spell: Node3D

var _queued_spell: Node3D
var _skill_left: float = 0.0
var _released_early: bool = false
var _is_wheel_held: bool = false
var _held_seconds: float = 0.0
var _dial: RadialDial = RadialDial.new()
var _crosshair: Control = Control.new()


func _ready() -> void:
	layer = 5
	_dial.names = spell_names
	_dial.colors = spell_colors
	_dial.icons = spell_icons
	_dial.is_available = _can_afford_index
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

		if armed_spell != null or charging_spell != null or _queued_spell != null:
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
	var is_busy: bool = (
		_queued_spell != null or is_open or charging_spell != null or armed_spell != null
	)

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

	if event.is_action_released(CAST_ACTION) and (_queued_spell != null or charging_spell != null):
		release_cast()
		get_viewport().set_input_as_handled()

	if event.is_action_pressed(CANCEL_ACTION) and not is_open:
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
	_dial.point(relative)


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

	if not can_use(spells[index]):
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

	if not can_use(spell):
		spell.call(&"disarm")

		return

	_charge(spell)


## O herói sabe a magia (inteligência), a mana paga e ela está livre (um dragão por vez:
## DragonSpell.is_ready).
func can_use(spell: Node3D) -> bool:
	var is_ready: bool = not spell.has_method(&"is_ready") or spell.call(&"is_ready")

	return is_ready and not _is_area_taken(spell) and knows(spell) and can_afford(spell)


func _is_area_taken(spell: Node3D) -> bool:
	return spell is AreaSpell and spells.any(_is_other_in_flight.bind(spell))


static func _is_other_in_flight(other: Node3D, spell: Node3D) -> bool:
	return other != spell and other is AreaSpell and (other as AreaSpell).is_in_flight()


## A inteligência do herói chega à que spell pede; sem PlayerCombat, sabe todas.
func knows(spell: Node3D) -> bool:
	var combat: PlayerCombat = player.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return combat == null or combat.attributes.knows(spell.get_script().get_global_name())


## A mana na barra paga esta magia (MANA_BY_SPELL); sem barra de mana, tudo paga.
func can_afford(spell: Node3D) -> bool:
	var vitals: Vitals = _vitals()

	return vitals == null or vitals.value(Vitals.Pool.MANA) >= _mana_cost(spell)


## Soltar o clique dispara a magia que carregava (cheia ou não).
func release_cast() -> void:
	if _queued_spell != null:
		_released_early = true
		return
	var spell: Node3D = charging_spell
	var vitals: Vitals = _vitals()

	charging_spell = null
	_crosshair.visible = false

	if vitals != null:
		vitals.spend(Vitals.Pool.MANA, release_cost(spell))

	spell.call(&"release")


## Botão direito carregando ou armado: a magia apaga sem disparar.
func cancel_cast() -> void:
	_drop_pending()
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
	if not can_use(spell):
		return

	var fighter: UnarmedFighter = player._fighter
	if fighter != null:
		if not fighter.windows.can_cancel_into_dash(fighter):
			_queued_spell = spell
			_skill_left = fighter.windows.buffer_seconds()
			_released_early = false
			return
		fighter.cancel()
	charging_spell = spell
	charging_spell.call(&"begin_charge")
	_crosshair.visible = charging_spell.has_method(&"aim_at") and not draws_stroke()


func _physics_process(delta: float) -> void:
	if _queued_spell == null:
		return
	_skill_left -= UnarmedFighter.AttackWindows.elapsed(delta)
	if _skill_left < 0.0 or not _can_cast() or PlayerCombat.is_at_peace(player):
		_drop_pending()
	elif player._fighter.windows.can_cancel_into_dash(player._fighter):
		var spell: Node3D = _queued_spell
		var released: bool = _released_early
		_queued_spell = null
		if can_use(spell):
			_charge(spell)
			if released and charging_spell != null:
				release_cast()
		elif spell.has_method(&"disarm"):
			spell.call(&"disarm")


func _drop_pending() -> void:
	if _queued_spell != null and _queued_spell.has_method(&"disarm"):
		_queued_spell.call(&"disarm")
	_queued_spell = null


func _can_cast() -> bool:
	var is_free: bool = not player.is_riding() and not player.is_flying

	return player.is_input_enabled and is_free and not spells.is_empty()


func _open() -> void:
	if armed_spell != null:
		armed_spell.call(&"disarm")

	is_open = true
	armed_spell = null
	_dial.notes = spell_notes()
	_dial.reset()
	_dial.visible = true
	opened.emit()


func _close() -> void:
	is_open = false
	_dial.visible = false
	closed.emit()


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


func _can_afford_index(index: int) -> bool:
	return can_use(spells[index])


## Embaixo do nome de cada magia, a inteligência que ela pede quando o herói ainda não tem.
func spell_notes() -> PackedStringArray:
	var notes: PackedStringArray = []

	for spell in spells:
		var asks: int = HeroAttributes.intelligence_for(spell.get_script().get_global_name())

		notes.append("" if knows(spell) else "Needs Intelligence %d" % asks)

	return notes


## A mana que sai ao soltar spell com a carga que ela tem agora; solta cedo demais para disparar,
## nenhuma.
func release_cost(spell: Node3D) -> float:
	var spell_name: StringName = spell.get_script().get_global_name()
	var share: float = QUICK_MANA_SHARE_BY_SPELL.get(spell_name, 1.0)
	var charge: float = spell.call(&"charge_ratio") if spell.has_method(&"charge_ratio") else 1.0

	if spell is AreaSpell and not (spell as AreaSpell).is_ready_to_fire():
		return 0.0

	return _mana_cost(spell) * lerpf(share, 1.0, charge)


func _mana_cost(spell: Node3D) -> float:
	var spell_name: StringName = spell.get_script().get_global_name()

	return MANA_BY_SPELL.get(spell_name, 0.0)


func _vitals() -> Vitals:
	return player.get_node_or_null(^"Vitals") as Vitals
