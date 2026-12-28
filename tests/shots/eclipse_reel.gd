extends SpellStage
## Eclipse demonstration. Real wheel and input events. --world uses the full hub.
## Otherwise the clearing at nightfall of the spell bench (DuskGrove).
## --stills and --step use SpellStage's frame sampler.

const TAGS: PackedStringArray = [
	"Golpes pesados", "I    Estocada de fogo", "II    Corte lateral", "III    Ruptura"
]
const HOLD: Array[float] = [0.07, 0.84, 1.58, 2.62]
const MUSIC: PackedScene = preload("res://features/audio/world_audio.tscn")

var _lens: Camera3D = Camera3D.new()
var _sword: EclipseSpell
var _ahead: Vector3
var _peak: int = 0
var _mana: Label = Label.new()


func _run() -> void:
	if _arguments.has("--world"):
		await _open_world()
	else:
		_build_floor()
		add_child(MUSIC.instantiate())
		(get_tree().get_first_node_in_group(Soundscape.GROUP) as Soundscape).listener = _player
		await _wait(0.65)

	_get_ready()
	_learn(21)
	_sword = _player.get_node("EclipseSpell")
	_ahead = _sword.front()
	_far_point = _player.global_position + _ahead * 32.0
	_chapter = &"Eclipse"
	_caption.add_theme_font_override(&"font", VitalsHud.FONT)
	_caption.add_theme_font_size_override(&"font_size", 32)
	_caption.get_parent().add_child(_mana)
	_mana.position = _caption.position + Vector2.DOWN * 41
	_mana.add_theme_font_size_override(&"font_size", 19)
	_mana.add_theme_font_override(&"font", VitalsHud.FONT)
	_mana.add_theme_constant_override(&"outline_size", 5)
	_mana.add_theme_color_override(&"font_color", Color(0.86, 0.83, 1.0))
	add_child(_lens)
	await _wait(0.95)
	_say("Eclipse    ·    Espada de fogo negro")
	await _summon()
	_see_as_player()
	await _wait(0.55)
	await _blows()
	await _clear()
	await _charged(1)
	await _clear()
	await _charged(2)
	await _clear()
	_say("Tecla 1    ·    A espada se desfaz")
	_view(0.45, 4.2, 1.35, 0.0, 38)
	await _wait(0.7)
	await _tap(WeaponHands.TOGGLE_ACTION)
	await _wait(1.65)
	_say("Eclipse    ·    Invocação pela roleta")
	await _summon()
	await _charged(3)
	_see_as_player()
	await _wait(1.1)
	print("Eclipse video memory peak reported by Godot (MiB) ", _peak / 1048576.0)
	get_tree().quit()


func _process(delta: float) -> void:
	super(delta)

	if not _is_looking:
		return

	var vitals: Vitals = _player.get_node("Vitals")
	var mana: float = vitals.value(Vitals.Pool.MANA)
	_peak = maxi(
		_peak, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	)
	_mana.text = "Mana   %d / %d" % [ceilf(mana), vitals.maximum(Vitals.Pool.MANA)]


func _summon() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	_view(0.31, 3.75, 1.25, 0.0, 35.0)
	await _click_slice(wheel.spells.find(_sword))
	await _wait(2.16)


func _view(angle: float, distance: float, height: float, aim: float, fov: float) -> void:
	var center: Vector3 = _player.global_position + _ahead * aim
	var offset: Vector3 = _ahead.rotated(Vector3.UP, angle) * distance

	_lens.global_position = center + offset + Vector3.UP * height
	_lens.look_at(center + Vector3.UP * (1.06 if aim == 0.0 else 1.22))
	_lens.fov = fov
	_lens.current = true
	_show_sight(false)


func _see_as_player() -> void:
	_player.make_camera_current()
	_show_sight(true)


## The sight is of the player's camera: from anywhere else it marks nothing.
func _show_sight(is_shown: bool) -> void:
	(_player.get_node("SpellWheel") as SpellWheel)._crosshair.modulate.a = float(is_shown)


func _blows() -> void:
	_say(TAGS[0])
	_targets(Creature.Species.LIVING_ARMOR, 1, 1.9)
	await _wait(0.45)
	await _tap(CUT)
	await _wait(1.25)
	_view(-1.78, 5.6, 1.6, 1.35, 34)
	await _tap(CUT)
	await _wait(0.8)
	await _tap(CUT)
	await _wait(1.45)


func _charged(level: int) -> void:
	_say(TAGS[level])
	_see_as_player()
	_targets(Creature.Species.BANDIT, 3 if level == 2 else 1, 4.3)
	await _wait(0.43)
	if level == 1:
		_view(-1.96, 6.3, 1.8, 2.25, 34)
	elif level == 2:
		_view(-2.55, 7.4, 3.1, 2.4, 40)
	elif level == 3:
		_view(-2.2, 9.2, 2.7, 3.7, 40)
	await _hold_attack(level)
	await _wait(1.88)
	print("Eclipse stroke ", level, " actual table entry ", _sword.level, " at ", _seconds)


func _hold_attack(level: int) -> void:
	_send_action(CUT, true)
	await _wait(HOLD[level])
	_send_action(CUT, false)


func _targets(kind: Creature.Species, count: int, away: float) -> void:
	_send(kind, count, away, false)

	for creature in _creatures:
		creature.set_physics_process(false)
		creature.look_at(_player.global_position, Vector3.UP, true)
