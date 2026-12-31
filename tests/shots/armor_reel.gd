extends "res://tests/shots/armor_wake_film.gd"
## O repertório inteiro de cada classe de armadura viva na praça das armas, para gravar e comparar
## duas versões (Movie Maker, --fixed-fps 30): "warrior_moves" dá um golpe de cada vez, com o nome e
## o segundo dele na tela, e "warrior_fight" luta de verdade com o herói andando em volta; o mesmo
## para as outras três. [--takes=nome,...] só essas. Imprime CUES como o armor_wake_film, e "MOVE
## classe golpe quadro" no começo de cada golpe.

const MOVES_TAKE: String = "_moves"
const FIGHT_TAKE: String = "_fight"
## Parada na guarda antes e depois de cada golpe.
const BEFORE_SECONDS: float = 0.3
const AFTER_SECONDS: float = 0.25
## Um golpe não emenda no outro quando a cadeia já passou disto.
const NO_CHAIN: int = 99
## Onde o golpe é dado, dentro do alcance dele, e entre que distâncias (m) cabe no quadro.
const SHARE_OF_RANGE: float = 0.55
const APART_RANGE: Vector2 = Vector2(1.9, 5.6)
const LIGHT: float = 1.1
const AMBIENT: float = 1.15
const MOVES_FROM: Vector3 = Vector3(4.4, 1.0, 0.6)
const FIGHT_FROM: Vector3 = Vector3(5.2, 1.6, -1.6)
## O que o herói faz na luta livre: [segundos, teclas].
const WALK: Array = [
	[3.0, []],
	[1.1, [&"move_left"]],
	[1.6, []],
	[1.0, [&"move_back"]],
	[2.2, []],
	[1.2, [&"move_right"]],
	[3.0, []],
]

var _label: Label = Label.new()
var _shown: String = ""


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "").split(",", false)
	var overlay: CanvasLayer = CanvasLayer.new()

	_label.position = Vector2(24.0, 18.0)
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_constant_override("outline_size", 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	overlay.add_child(_label)
	add_child(overlay)
	($Sun as DirectionalLight3D).light_energy = LIGHT
	($WorldEnvironment as WorldEnvironment).environment.ambient_light_energy = AMBIENT
	await get_tree().create_timer(READY_SECONDS).timeout

	for role: String in STRIKES:
		if chosen.is_empty() or role + MOVES_TAKE in chosen:
			await _film_moves(role)

		if chosen.is_empty() or role + FIGHT_TAKE in chosen:
			await _film_fight(role)

	get_tree().quit()


func _process(delta: float) -> void:
	var alive: Array = _awake.filter(is_instance_valid)

	super(delta)

	if alive.is_empty() or _shown.is_empty():
		_label.text = _shown

		return

	var artist: CreatureArtist = (alive[0] as Creature)._artist
	var now: String = _shown

	if artist.is_busy():
		now = "%s  %s  %.2f" % [_shown, artist.current(), artist._clock]

	_label.text = now


func _film_moves(role: String) -> void:
	var book: Dictionary = ArtBook.BOOK_BY_ROLE.get(role, ArmorArts.WARRIOR)
	var first: int

	_from = MOVES_FROM
	_share = 0.55
	_shown = role
	_is_fight = true
	first = Engine.get_process_frames()

	for move: StringName in book["moves"]:
		await _show_move(role, move, book["moves"][move])

	_shown = ""
	await _cut(role + MOVES_TAKE, first)


func _show_move(role: String, move: StringName, art: Dictionary) -> void:
	var reach: Vector2 = art["range"]
	var apart: float = lerpf(reach.x, reach.y, SHARE_OF_RANGE)
	var creature: Creature = _station(
		role, Vector3(0.0, 0.0, clampf(apart, APART_RANGE.x, APART_RANGE.y))
	)

	_awake.assign([creature])
	creature.alert()
	_aim_at_fight()
	_settle_lens()
	# Já desperta e na guarda: aqui interessa o golpe.
	creature._body._model._process(0.0)
	creature._body._animation_player.play(&"Idle", 0.0)
	creature._body._is_busy = false
	await get_tree().create_timer(BEFORE_SECONDS).timeout
	creature._artist._chain = NO_CHAIN
	creature._artist._begin(move)
	print("MOVE %s %s %d" % [role, move, Engine.get_process_frames()])
	creature.set_physics_process(true)

	while creature._artist.is_busy() and creature._artist.current() == move:
		await get_tree().physics_frame

	creature.set_physics_process(false)
	await get_tree().create_timer(AFTER_SECONDS).timeout
	creature.queue_free()
	_awake.clear()
	get_tree().call_group(CreatureArrow.IN_BODY_GROUP, &"queue_free")
	_player.global_position = _on_plan(Vector3.ZERO)


func _film_fight(role: String) -> void:
	var creature: Creature = _station(role, Vector3(0.0, 0.0, 6.0))
	var first: int

	_awake.append(creature)
	_from = FIGHT_FROM
	_share = 0.5
	_shown = role
	creature.pen = creature.pen.grow(3.0)
	_aim_at_fight()
	_settle_lens()
	first = Engine.get_process_frames()
	await get_tree().create_timer(ASLEEP_SECONDS).timeout
	creature.alert()
	creature.set_physics_process(true)
	_is_fight = true
	_player.is_input_enabled = true
	await _walk_about()
	_player.is_input_enabled = false
	_shown = ""
	await _cut(role + FIGHT_TAKE, first)


func _walk_about() -> void:
	for step: Array in WALK:
		step[1].map(func(key: StringName) -> void: Input.action_press(key))
		await get_tree().create_timer(step[0]).timeout
		step[1].map(func(key: StringName) -> void: Input.action_release(key))
