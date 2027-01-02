class_name QuickUseWheel
extends CanvasLayer
## Acesso rápido aos consumíveis, sem abrir o inventário (E): segurar `quick_use` (R) abre uma
## roda (RadialDial, a mesma das magias) com a comida, o remédio e a poção que o jogador tem, até
## MAX_SLICES, cada fatia com o símbolo, o nome e a contagem. O jogo não pausa, mas corre a
## OPEN_TIME_SCALE enquanto ela está aberta (no Zelda pausa; aqui o perigo continua, devagar): o
## mouse aponta uma fatia (a câmera fica parada) e soltar a tecla ou clicar come ou bebe o item
## aceso; soltar sem nada aceso, ou o botão direito, só fecha. Vale a pé, montado e voando, e
## dentro da vila. Não abre com a roda de magias aberta, carregando ou armada, e fecha se ela abrir.
## Sem consumíveis a roda abre mesmo assim, com o aviso da loja no meio. Usar é um gesto de
## USE_SECONDS (comer ou beber) com a barra subindo nele e um brilho verde no boneco: no Elden Ring
## beber o frasco é um gesto que se encaixa entre os golpes, não uma cura no ato. Como o frasco de
## lá, o item aparece na mão que sobe à boca, e o brilho sobe em volta do corpo (não só no chão),
## para ler de costas, que é como a câmera vê.

signal opened
signal closed
signal item_used(item: StringName)

const WHEEL_ACTION: StringName = &"quick_use"
const CHOOSE_ACTION: StringName = &"attack_punch"
const CANCEL_ACTION: StringName = &"attack_kick"
## Um toque curto na tecla não abre nada.
const OPEN_HOLD_SECONDS: float = 0.15
const OPEN_TIME_SCALE: float = 0.2
const USE_SECONDS: float = 0.7
const USE_CLIP: StringName = &"ual2/Consume"
const USE_BLEND_SECONDS: float = 0.12
const USE_GLOW_COLOR: Color = Color(0.35, 1.0, 0.45)
const USE_GLOW_ENERGY: float = 2.5
const USE_GLOW_RANGE: float = 1.6
const USE_GLOW_HEIGHT: float = 1.2
## Pontos de luz subindo em volta do corpo durante o gesto, e o tamanho do item na mão (m).
## Números do Claude, dono não escolheu.
const USE_MOTES: int = 28
const USE_MOTE_SIZE: float = 0.06
const USE_MOTE_RING: float = 0.45
const USE_ITEM_SIZE: float = 0.22
const MAX_SLICES: int = 8
## A partir daqui as fatias ficam estreitas: símbolo e letra menores.
const CROWDED_FROM: int = 6
const CROWDED_ICON_SCALE: float = 0.7
const CROWDED_LABEL_SIZE: int = 15
const EMPTY_TEXT_SIZE: int = 26
const EMPTY_OUTLINE_SIZE: int = 6
const EMPTY_TEXT_COLOR: Color = Color(1.0, 0.97, 0.9, 0.9)
## A cor da fatia é a da barra que o item enche, como no HUD.
const COLOR_BY_POOL: Dictionary[Vitals.Pool, Color] = {
	Vitals.Pool.HEALTH: Color(0.9, 0.25, 0.25),
	Vitals.Pool.STAMINA: Color(0.35, 0.85, 0.4),
	Vitals.Pool.MANA: Color(0.3, 0.55, 1.0),
}
const CONSUME_DRINK_SOUND: AudioStream = preload("res://art/audio/ui/consume_drink.wav")
const CONSUME_EAT_SOUND: AudioStream = preload("res://art/audio/ui/consume_eat.wav")
const CONSUME_VOLUME_DB: float = -3.0

static var _mote_process: ParticleProcessMaterial
static var _mote_mesh: QuadMesh

@export var inventory: Inventory
@export var player: PlayerController
@export var spell_wheel: SpellWheel

var is_open: bool = false
## Os itens das fatias, na ordem em volta do relógio a partir do topo.
var items: Array[StringName] = []
## A fatia acesa (-1 = nenhuma); vive na RadialDial.
var selected_index: int:
	get:
		return _dial.selected_index
	set(value):
		_dial.selected_index = value

var _is_held: bool = false
var _held_seconds: float = 0.0
var _used_this_open: bool = false
var _dial: RadialDial = RadialDial.new()
var _icons: ItemIcons
var _sounds: InventorySounds = InventorySounds.new()
var _consume_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _empty: Label = InventoryStyle.label(
	InventoryScreen.EMPTY_TEXT_BY_TAB[ItemCatalog.Tab.CONSUMABLES],
	EMPTY_TEXT_SIZE,
	EMPTY_TEXT_COLOR
)


func _ready() -> void:
	layer = 5
	# Sempre vivo para saber do inventário (E), que pausa o jogo: aí a roda se desfaz.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dial.is_available = _can_use_slice
	add_child(_dial)
	_icons = ItemIcons.shared_in(self)
	_icons.picture_taken.connect(_dial.queue_redraw)
	add_child(_sounds)
	_consume_player.bus = InventorySounds.BUS
	_consume_player.volume_db = CONSUME_VOLUME_DB
	add_child(_consume_player)
	_empty.set_anchors_preset(Control.PRESET_FULL_RECT)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override(&"font_outline_color", RadialDial.OUTLINE_COLOR)
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty.visible = false
	add_child(_empty)
	get_viewport().size_changed.connect(_fit)
	_fit()
	inventory.changed.connect(_on_inventory_changed)

	if spell_wheel != null:
		spell_wheel.opened.connect(close)


func _exit_tree() -> void:
	close()


func _process(delta: float) -> void:
	if get_tree().paused:
		_is_held = false
		close()

		return

	if is_open and not player.is_input_enabled:
		close()

	if _is_held and not is_open:
		advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return

	if event.is_action_pressed(WHEEL_ACTION) and not event.is_echo():
		press_key()

	if event.is_action_released(WHEEL_ACTION):
		release_key()


## O mouse e o clique entram antes de todos enquanto a roda está aberta (a câmera não gira, o
## golpe não sai).
func _input(event: InputEvent) -> void:
	if not is_open:
		return

	if event is InputEventMouseMotion:
		point((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()

	if event.is_action_pressed(CHOOSE_ACTION):
		_is_held = false
		use_selected()
		close()
		get_viewport().set_input_as_handled()

	if event.is_action_pressed(CANCEL_ACTION):
		_is_held = false
		close()
		get_viewport().set_input_as_handled()


func press_key() -> void:
	_is_held = true
	_held_seconds = 0.0


## Conta o tempo da tecla segurada e abre a roda passado OPEN_HOLD_SECONDS.
func advance(delta: float) -> void:
	_held_seconds += delta

	if _held_seconds >= OPEN_HOLD_SECONDS and _can_open():
		open()


## Soltar a tecla: com a roda aberta, usa o item aceso (se há) e fecha.
func release_key() -> void:
	_is_held = false

	if is_open:
		use_selected()
		close()


func open() -> void:
	is_open = true
	_used_this_open = false
	_refresh()
	_dial.reset()
	_dial.visible = true
	_sounds.play(InventorySounds.Kind.OPEN)
	HitStop.set_base_scale(OPEN_TIME_SCALE)
	opened.emit()


func close() -> void:
	if not is_open:
		return

	is_open = false
	_dial.visible = false
	_empty.visible = false
	if not _used_this_open and _sounds.is_inside_tree():
		_sounds.play(InventorySounds.Kind.CLOSE)
	HitStop.set_base_scale(1.0)
	closed.emit()


## Movimento do mouse com a roda aberta: acende a fatia daquele lado.
func point(relative: Vector2) -> void:
	var before: int = selected_index

	_dial.point(relative)

	if selected_index != before and selected_index >= 0 and _sounds.is_inside_tree():
		_sounds.play(InventorySounds.Kind.HOVER)


## Come ou bebe o item aceso. A roda continua aberta; quem chama fecha.
func use_selected() -> void:
	var index: int = selected_index

	if index < 0 or index >= items.size() or not inventory.can_use(items[index]):
		return

	var item: StringName = items[index]

	inventory.use_item(item, USE_SECONDS)
	_used_this_open = true
	_consume_player.stream = consume_sound_for(item)
	_consume_player.play()
	_show_use(item)
	item_used.emit(item)


## Returns true for liquid consumables (potions/drinks) and false for solid food/bandages.
static func is_drink(item: StringName) -> bool:
	return ItemCatalog.info(item).get("type", "") == "Potion" or String(item).contains("potion")


## Returns the consume sound stream appropriate for item.
static func consume_sound_for(item: StringName) -> AudioStream:
	return CONSUME_DRINK_SOUND if is_drink(item) else CONSUME_EAT_SOUND


## O gesto de comer ou beber só no tronco (as pernas seguem andando), o item na mão, os pontos de
## luz subindo em volta do corpo e o brilho verde apagando.
func _show_use(item: StringName) -> void:
	var model: CharacterModel = player.get_node_or_null(^"CharacterModel") as CharacterModel
	var glow: OmniLight3D = OmniLight3D.new()
	var held: Sprite3D = Sprite3D.new()
	var fade: Tween
	var seconds_left: float = USE_SECONDS

	glow.light_color = USE_GLOW_COLOR
	glow.light_energy = USE_GLOW_ENERGY
	glow.omni_range = USE_GLOW_RANGE
	glow.position = Vector3.UP * USE_GLOW_HEIGHT
	player.add_child(glow)
	player.add_child(_use_motes())
	fade = glow.create_tween()
	fade.tween_property(glow, "light_energy", 0.0, USE_SECONDS).set_ease(Tween.EASE_IN)
	fade.tween_callback(glow.queue_free)

	if model == null:
		return

	model.play_upper_body(
		USE_CLIP, model.animation_length(USE_CLIP) / USE_SECONDS, USE_BLEND_SECONDS
	)
	held.texture = _icons.icon_for(item)
	held.pixel_size = USE_ITEM_SIZE / maxf(held.texture.get_width(), 1.0) if held.texture else 0.01
	held.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	held.top_level = true
	player.add_child(held)

	# O item vai na mão que está mais alta: é a que sobe à boca.
	while seconds_left > 0.0 and is_instance_valid(model):
		held.global_position = _higher(model.hand_point(&"hand_l"), model.hand_point(&"hand_r"))
		await get_tree().process_frame
		seconds_left -= get_process_delta_time()

	held.queue_free()

	if is_instance_valid(model) and model.is_upper_body_playing(USE_CLIP):
		model.stop_upper_body()


static func _higher(a: Vector3, b: Vector3) -> Vector3:
	return a if a.y > b.y else b


## Pontos verdes que sobem de um anel em volta do corpo durante USE_SECONDS e se apagam sozinhos.
func _use_motes() -> GPUParticles3D:
	var motes: GPUParticles3D = GPUParticles3D.new()

	_ensure_mote_resources()
	motes.amount = USE_MOTES
	motes.lifetime = USE_SECONDS
	motes.one_shot = true
	motes.explosiveness = 0.3
	motes.process_material = _mote_process
	motes.draw_pass_1 = _mote_mesh
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.position = Vector3.UP * 0.8
	motes.finished.connect(motes.queue_free)
	motes.emitting = true

	return motes


static func _ensure_mote_resources() -> void:
	if _mote_process != null:
		return

	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var dot: QuadMesh = QuadMesh.new()
	var look: StandardMaterial3D = StandardMaterial3D.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = USE_MOTE_RING
	process.emission_ring_inner_radius = USE_MOTE_RING * 0.7
	process.emission_ring_height = 1.4
	process.direction = Vector3.UP
	process.spread = 10.0
	process.initial_velocity_min = 0.6
	process.initial_velocity_max = 1.2
	process.gravity = Vector3.ZERO
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.albedo_color = USE_GLOW_COLOR
	look.albedo_texture = _soft_dot()
	dot.size = Vector2.ONE * USE_MOTE_SIZE
	dot.material = look
	_mote_process = process
	_mote_mesh = dot


## Um ponto redondo de borda macia (sem ele o ponto é um quadrado chapado).
static func _soft_dot() -> GradientTexture2D:
	var dot: GradientTexture2D = GradientTexture2D.new()

	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)

	return dot


func _can_open() -> bool:
	var is_spell_busy: bool = (
		spell_wheel != null
		and (
			spell_wheel.is_open
			or spell_wheel.charging_spell != null
			or spell_wheel.armed_spell != null
		)
	)

	return player.is_input_enabled and not is_spell_busy


func _can_use_slice(index: int) -> bool:
	return index < items.size() and inventory.can_use(items[index])


func _on_inventory_changed() -> void:
	if is_open:
		_refresh()


## Monta as fatias com o que há na bolsa agora; se a fatia acesa sumiu, apaga a luz.
func _refresh() -> void:
	var names: PackedStringArray = PackedStringArray()
	var notes: PackedStringArray = PackedStringArray()
	var colors: PackedColorArray = PackedColorArray()
	var icons: Array[Texture2D] = []
	var is_crowded: bool = false

	items = inventory.items_in(ItemCatalog.Tab.CONSUMABLES).slice(0, MAX_SLICES)
	is_crowded = items.size() >= CROWDED_FROM

	for item in items:
		names.append(ItemCatalog.info(item)["name"])
		notes.append("x%d" % inventory.count_of(item))
		colors.append(_color_of(item))
		icons.append(_icons.icon_for(item))

	_dial.names = names
	_dial.notes = notes
	_dial.colors = colors
	_dial.icons = icons
	_dial.icon_scale = CROWDED_ICON_SCALE if is_crowded else 1.0
	_dial.label_size = CROWDED_LABEL_SIZE if is_crowded else 20
	_empty.visible = items.is_empty()

	if selected_index >= items.size():
		_dial.reset()

	_dial.queue_redraw()


func _color_of(item: StringName) -> Color:
	var pools: Array = ItemCatalog.restores_of(item).keys()

	return COLOR_BY_POOL.get(pools[0], Color.WHITE) if not pools.is_empty() else Color.WHITE


func _fit() -> void:
	var scale_by: float = get_viewport().get_visible_rect().size.y / RadialDial.REFERENCE_HEIGHT

	_empty.add_theme_font_size_override(&"font_size", maxi(roundi(EMPTY_TEXT_SIZE * scale_by), 1))
	_empty.add_theme_constant_override(
		&"outline_size", maxi(roundi(EMPTY_OUTLINE_SIZE * scale_by), 1)
	)
