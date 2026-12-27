class_name SpellWheel
extends CanvasLayer
## Roda de magias. Segurar `spell_wheel` (Q) abre a roda no meio da tela, sem cursor: mexer o mouse
## aponta uma direção e acende a magia daquele lado (a câmera fica parada enquanto isso). Clicar
## (`attack_punch`) escolhe a magia acesa e já começa a carregar; soltar o clique dispara. A magia
## que se desenha (corte) não: o clique a escolhe e a cena do corte já abre (tela fecha, câmera
## parada); um novo clique segurado risca e carrega, soltar dispara. Assim o clique da escolha não
## vira o começo do risco. Carga cheia segurada fica esperando, só soltar dispara; botão direito
## carregando ou armado desiste. Soltar o Q sem clicar cancela; um toque curto no Q não abre nada
## (a roda só abre depois de OPEN_HOLD_SECONDS segurando): lança de novo a última magia inicial
## escolhida (tapped, QuickCast). As iniciais (QuickSpell) saem no clique curto e, segurado,
## carregam na mão (QuickCast). Interagir (montar na Mula, passagem secreta) é o F e o inventário o
## E, separados da roda. Carregando uma magia mirada sem risco (bola de fogo) aparece uma mira
## pequena no meio da tela. Magia que pede mais inteligência do que o herói tem
## (HeroAttributes.INTELLIGENCE_BY_SPELL) fica apagada na roda com a inteligência que falta escrita
## embaixo, e não abre nem gasta mana.

signal opened
signal closed
signal spell_chosen(index: int)
## O Q foi solto antes de a roda abrir.
signal tapped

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

## Sete fatias (RadialDial): a roda maior, o símbolo menor e mais alto e a nota pequena, para o nome
## e a nota caberem na fatia.
const DIAL_SCALE: float = 1.25
const ICON_SCALE: float = 0.86
const ICON_LIFT: float = 18.0
const NOTE_SIZE: int = 15

## Magias da roda, na ordem em volta do relógio a partir do topo.
@export var spells: Array[Node3D] = []
@export var spell_names: PackedStringArray = []
@export var spell_colors: PackedColorArray = []
## Símbolo de cada magia (PNG com alfa, desenho claro), na mesma ordem de `spells`.
@export var spell_icons: Array[Texture2D] = []
@export var player: PlayerController
## Quem lança as magias iniciais.
@export var quick_cast: QuickCast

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
var _crosshair: SpellCrosshair = SpellCrosshair.new()


func _ready() -> void:
	layer = 5
	_name_quick_spells()
	_dial.names = spell_names
	_dial.colors = spell_colors
	_dial.icons = spell_icons
	_dial.is_available = _can_afford_index
	_dial.dial_scale = DIAL_SCALE
	_dial.icon_scale = ICON_SCALE
	_dial.icon_lift = ICON_LIFT
	_dial.note_size = NOTE_SIZE
	add_child(_dial)
	_crosshair.player = player
	add_child(_crosshair)


func _process(delta: float) -> void:
	# Dentro dos muros da vila não há magia: a roda fecha e o que estava na mão se desfaz.
	if player != null and PlayerCombat.is_at_peace(player):
		release_wheel()

		if armed_spell != null or charging_spell != null or _queued_spell != null:
			cancel_cast()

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


## A roda aberta ou uma magia de carga na mão (ou esperando a vez): o clique é dela.
func is_busy() -> bool:
	return _queued_spell != null or is_open or charging_spell != null or armed_spell != null


func _input(event: InputEvent) -> void:
	if not is_busy():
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


## Soltar o Q: com a roda aberta e sem clique, cancela; antes de ela abrir, foi um toque (tapped).
func release_wheel() -> void:
	var is_tap: bool = _is_wheel_held and not is_open and _held_seconds < OPEN_HOLD_SECONDS

	_is_wheel_held = false

	if is_open:
		_close()
	elif is_tap and not is_busy():
		tapped.emit()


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

	if spells[index] is QuickSpell:
		quick_cast.pick(spells[index])
		quick_cast.ask(CAST_ACTION)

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

	return (
		combat == null
		or combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE) >= _intelligence_of(spell)
	)


static func _intelligence_of(spell: Node3D) -> int:
	if spell is QuickSpell:
		return (spell as QuickSpell).numbers.intelligence

	return HeroAttributes.intelligence_for(spell.get_script().get_global_name())


## A mana na barra paga esta magia (MANA_BY_SPELL; a bola de fogo, o primeiro nível dela); sem barra
## de mana, tudo paga.
func can_afford(spell: Node3D) -> bool:
	var vitals: Vitals = _vitals()

	if spell is FireballSpell:
		return _payable_level() > 0

	return vitals == null or vitals.value(Vitals.Pool.MANA) >= _mana_cost(spell)


## O nível mais alto da bola de fogo que a mana de agora paga (0 = nem o primeiro): a carga para
## nele, para ninguém carregar além do que paga.
func _payable_level() -> int:
	var vitals: Vitals = _vitals()
	var levels: FireballLevels = FireballLevels.table()
	var payable: int = 0

	if vitals == null:
		return levels.count()

	for level in range(1, levels.count() + 1):
		var charge: float = levels.top_of(level) / FireballSpell.FULL_CHARGE_SECONDS

		if vitals.value(Vitals.Pool.MANA) >= _cost_at(&"FireballSpell", charge):
			payable = level

	return payable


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


## A magia inicial presa na mão (QuickCast): a mira e as marcas dos níveis dela.
func show_charge(spell: QuickSpell) -> void:
	_crosshair.show_for(spell)


func hide_charge() -> void:
	_crosshair.visible = false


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
	if spell is FireballSpell:
		(spell as FireballSpell).affordable_level = _payable_level()
	charging_spell.call(&"begin_charge")
	if charging_spell.has_method(&"aim_at") and not draws_stroke():
		_crosshair.show_for(charging_spell)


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


func _can_afford_index(index: int) -> bool:
	return can_use(spells[index])


## O nome das magias iniciais é o dos números delas (QuickSpellNumbers).
func _name_quick_spells() -> void:
	for index in spells.size():
		var quick: QuickSpell = spells[index] as QuickSpell

		if quick != null:
			spell_names[index] = quick.numbers.title
			spell_colors[index] = quick.numbers.color


## Embaixo do nome de cada magia, a inteligência que ela pede quando o herói ainda não tem; na bola
## de fogo, o nível que ele alcança e o que o próximo pede.
func spell_notes() -> PackedStringArray:
	var notes: PackedStringArray = []

	for spell in spells:
		if not knows(spell):
			notes.append("Needs Intelligence %d" % _intelligence_of(spell))
		else:
			notes.append(_level_note(spell))

	return notes


func _level_note(spell: Node3D) -> String:
	var combat: PlayerCombat = player.get_node_or_null(^"PlayerCombat") as PlayerCombat
	var levels: Resource = null

	if spell is FireballSpell:
		levels = FireballLevels.table()
	elif spell is QuickSpell and (spell as QuickSpell).level_count() > 1:
		levels = (spell as QuickSpell).numbers

	if combat == null or levels == null:
		return ""

	var points: int = combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE)
	var level: String = FireballLevels.NUMERALS[levels.call(&"unlocked_by", points)]
	var next: String = levels.call(&"next_text", points)

	return "Level %s" % level if next.is_empty() else "Level %s, %s" % [level, next]


## A mana que sai ao soltar spell com a carga que ela tem agora; solta cedo demais para disparar,
## nenhuma.
func release_cost(spell: Node3D) -> float:
	var charge: float = spell.call(&"charge_ratio") if spell.has_method(&"charge_ratio") else 1.0

	if spell is AreaSpell and not (spell as AreaSpell).is_ready_to_fire():
		return 0.0

	return _cost_at(spell.get_script().get_global_name(), charge)


## Com a carga acima de 1 (níveis altos da bola de fogo) o preço segue subindo na mesma reta.
static func _cost_at(spell_name: StringName, charge: float) -> float:
	var share: float = QUICK_MANA_SHARE_BY_SPELL.get(spell_name, 1.0)

	return MANA_BY_SPELL.get(spell_name, 0.0) * lerpf(share, 1.0, charge)


func _mana_cost(spell: Node3D) -> float:
	if spell is QuickSpell:
		return (spell as QuickSpell).numbers.mana

	var spell_name: StringName = spell.get_script().get_global_name()

	return MANA_BY_SPELL.get(spell_name, 0.0)


func _vitals() -> Vitals:
	return player.get_node_or_null(^"Vitals") as Vitals
