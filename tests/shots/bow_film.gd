extends SpellStage
## The Spirit Bow from close by, at nightfall (DuskGrove): called out of the wheel, a chain of
## arrows, each held level from the draw to where it lands, the walk with the free sight and the
## bow undone with the key. All of it through the input events of a player.
## Arguments after --: [--only=call,chain,levels,walk,away] [--stills=<folder>] [--step=0.1].

const PARTS: String = "call,chain,levels,walk,away"
const MUSIC: PackedScene = preload("res://features/audio/world_audio.tscn")
const RAGGED: Creature.Species = Creature.Species.GOBLIN_RAGGED
const BANDIT: Creature.Species = Creature.Species.BANDIT
const LEVEL_TEXTS: PackedStringArray = [
	"I    Toque: uma flecha rápida",
	"II    A flecha atravessa mais dois inimigos",
	"III    Cinco flechas, e todas atravessam",
	"IV    A flecha do meio chama uma chuva de flechas"
]
## Where the lens stands for the draw of each level: round him from straight ahead (degrees, to his
## left), how far and how high (m), and the lens (degrees).
const DRAWS: Array[Vector4] = [
	Vector4(62.0, 3.3, 1.5, 42.0), Vector4(38.0, 3.2, 1.25, 42.0), Vector4(78.0, 3.5, 1.0, 44.0)
]
const AWAY: float = 11.0
const CHEST_METRES: float = 1.15

var _lens: Camera3D = Camera3D.new()
var _bow: BowSpell
var _ahead: Vector3
var _mana: Label = Label.new()


func _run() -> void:
	var wanted: PackedStringArray = _arguments.get("--only", PARTS).split(",")

	_build_floor()
	add_child(MUSIC.instantiate())
	(get_tree().get_first_node_in_group(Soundscape.GROUP) as Soundscape).listener = _player
	await _wait(0.6)
	_get_ready()
	_learn(21)
	_bow = _player.get_node("BowSpell")
	_ahead = (_far_point - _home).normalized()
	_dress()
	add_child(_lens)
	await _wait(0.8)

	for part: StringName in PARTS.split(","):
		if part in wanted:
			_chapter = part
			print("FILM %s at %.2f s" % [part, _seconds])
			await call(&"_film_" + part)

	get_tree().quit()


func _process(delta: float) -> void:
	super(delta)

	if _is_looking:
		var vitals: Vitals = _player.get_node("Vitals")

		_mana.text = (
			"Mana   %d / %d"
			% [ceilf(vitals.value(Vitals.Pool.MANA)), vitals.maximum(Vitals.Pool.MANA)]
		)


func _dress() -> void:
	_caption.add_theme_font_override(&"font", VitalsHud.FONT)
	_caption.get_parent().add_child(_mana)
	_mana.position = _caption.position + Vector2.DOWN * 41.0
	_mana.add_theme_font_size_override(&"font_size", 19)
	_mana.add_theme_font_override(&"font", VitalsHud.FONT)
	_mana.add_theme_constant_override(&"outline_size", 5)
	_mana.add_theme_color_override(&"font_color", Color(1.0, 0.9, 0.72))


func _film_call() -> void:
	_say("Arco Espiritual    ·    Invocado pela roleta")
	_view(32.0, 3.4, 1.35, 44.0)
	await _click_slice((_player.get_node("SpellWheel") as SpellWheel).spells.find(_bow))
	await _wait(2.4)


## The same three taps from the string side, from ahead and over the shoulder, on somebody.
func _film_chain() -> void:
	_say("Três toques, três jeitos de atirar")
	_targets(BANDIT, 1, AWAY)
	_view(66.0, 3.6, 1.4, 46.0)

	for shot in QuickSpell.CHAIN:
		await _tap(CUT)
		await _wait(0.66)

	await _wait(0.7)
	_view(152.0, 3.6, 1.7, 52.0)

	for shot in QuickSpell.CHAIN:
		await _tap(CUT)
		await _wait(0.66)

	await _wait(0.8)
	await _clear()


func _film_levels() -> void:
	for level in range(2, _bow.level_count() + 1):
		var eye: Vector4 = DRAWS[level - 2]

		_say(LEVEL_TEXTS[level - 1])
		_targets(BANDIT, 3, AWAY)
		_targets(BANDIT, 3, AWAY + 2.6)
		_view(eye.x, eye.y, eye.z, eye.w)
		await _wait(0.3)
		_send_action(CUT, true)
		await _wait(_bow.numbers.at(level).charge_seconds + 0.45)
		_send_action(CUT, false)
		await _wait(0.2)

		if level == _bow.level_count():
			_view(150.0, 8.2, 2.8, 52.0, AWAY + 1.6)
		else:
			_view(148.0, 6.4, 1.9, 46.0, AWAY + 0.6)

		await _wait(3.2 if level == _bow.level_count() else 1.5)
		await _clear()


## As the player sees it, walking to one side and the other.
func _film_walk() -> void:
	_say("Mira livre    ·    Andando e atirando")
	_targets(RAGGED, 3, 12.0)
	_player.make_camera_current()
	_show_sight(true)
	Input.action_press(&"move_right")
	await _wait(0.4)

	for shot in 3:
		await _tap(CUT)
		await _wait(0.5)

	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	_send_action(CUT, true)
	await _wait(1.25)
	_send_action(CUT, false)
	await _wait(0.9)
	Input.action_release(&"move_left")
	await _wait(0.5)
	await _clear()


func _film_away() -> void:
	_say("Tecla 1    ·    O arco se desfaz")
	_view(40.0, 3.4, 1.4, 44.0)
	await _wait(0.7)
	await _tap(WeaponHands.TOGGLE_ACTION)
	await _wait(2.0)


## Seen from that much to his left (degrees from straight ahead), towards a point ahead of him.
func _view(angle: float, distance: float, height: float, fov: float, aim: float = 0.25) -> void:
	var middle: Vector3 = _player.global_position + _ahead * aim

	_lens.global_position = (
		middle + _ahead.rotated(Vector3.UP, deg_to_rad(angle)) * distance + Vector3.UP * height
	)
	_lens.look_at(middle + Vector3.UP * 1.2)
	_lens.fov = fov
	_lens.current = true
	_show_sight(false)


## The sight is of the player's camera: from anywhere else it marks nothing.
func _show_sight(is_shown: bool) -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	wheel._crosshair.modulate.a = float(is_shown)


## Some of them that only stand there, to show where the arrows land.
func _targets(kind: Creature.Species, count: int, away: float) -> void:
	var before: int = _creatures.size()

	_send(kind, count, away, false)

	for index in range(before, _creatures.size()):
		_creatures[index].set_physics_process(false)
		_creatures[index].look_at(_player.global_position, Vector3.UP, true)


## Over the shoulder, the point of the sight itself goes on the body, as a player would have it.
func _look(delta: float) -> void:
	var yaw: PlayerCamera = _player.get_node("CameraYaw")
	var target: Creature = _nearest_alive()

	super(delta)

	if target == null or (_player.get_node("SpellWheel") as SpellWheel).is_open:
		return

	var way: Vector3 = (
		target.global_position + Vector3.UP * CHEST_METRES - yaw.lens().global_position
	)

	yaw.global_rotation.y = atan2(-way.x, -way.z)
	(yaw.get_node("CameraPitch") as Node3D).rotation.x = atan2(
		way.y, Vector2(way.x, way.z).length()
	)
