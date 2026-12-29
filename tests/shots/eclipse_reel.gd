extends SpellStage
## Eclipse demonstration. Real wheel and input events. --world uses the full hub.
## Otherwise the clearing at nightfall of the spell bench (DuskGrove).
## --only=N shows the call and one blow (0 to 3).
## --short leaves out the walk and shows the chain of taps from one side only.
## --no-music leaves the theme out.
## --stills and --step use SpellStage's frame sampler.

const TAGS: PackedStringArray = [
	"Golpes pesados", "I    Estocada de fogo", "II    Corte lateral", "III    Ruptura"
]
const HOLD: Array[float] = [0.07, 1.0, 1.9, 3.7]
## The chain of taps, seen from the side, from behind to one side and as who plays sees it.
const CHAIN_FROM: Array[Array] = [
	[-PI * 0.5, 7.0, 1.5, 2.95, 42.0, 0.98], [-2.25, 5.2, 1.75, 1.35, 43.0, 0.95], []
]
const CHAIN_TAGS: PackedStringArray = [
	"Golpes ligados    ·    De lado", "Golpes ligados    ·    De três quartos", "Golpes ligados"
]
## Who else takes the first two held blows, and from how far: every body is opened, whatever it is.
const OTHERS: Array[Array] = [
	[],
	[[Creature.Species.WOLF, 2.7, "Lobo"], [&"mini_island", 3.6, "Chefe"]],
	[[Creature.Species.SLIME_BRUTE, 3.6, "Limo"], [&"boss_2", 3.4, "Chefe"]],
	[],
]
const MUSIC: PackedScene = preload("res://features/audio/world_audio.tscn")

## He is still alive after the first three blows, and nearly spent after the fourth.
const RIVAL_HEALTH: float = 580.0

var _lens: Camera3D = Camera3D.new()
var _sword: EclipseSpell
var _ahead: Vector3
var _peak: int = 0
## The lens goes with him from there while this is not empty (_view).
var _follows: Array = []
var _mana: Label = Label.new()


func _run() -> void:
	# The theme is laid over the film afterwards, from the moment printed at each calling.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), _arguments.has("--no-music"))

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
	_caption.add_theme_color_override(&"font_color", Color.WHITE)
	_caption.get_parent().add_child(_mana)
	_mana.position = _caption.position + Vector2.DOWN * 41
	_mana.add_theme_font_size_override(&"font_size", 19)
	_mana.add_theme_font_override(&"font", VitalsHud.FONT)
	_mana.add_theme_constant_override(&"outline_size", 5)
	_mana.add_theme_color_override(&"font_color", Color(0.86, 0.83, 1.0))
	add_child(_lens)
	# Room to walk and run towards the eye.
	_player.global_position -= _ahead * 5.0
	await _wait(0.95)
	_say("Eclipse    ·    Espada de fogo negro")
	await _summon(_arguments.get("--angle", "0.31").to_float())
	_view(PI - 0.42, 3.3, 1.75, 0.5, 42)
	await _wait(1.2)

	if _arguments.has("--close"):
		await _from_close_by()
		get_tree().quit()

		return

	if _arguments.has("--only"):
		await _part(_arguments["--only"].to_int())
		get_tree().quit()

		return

	if not _arguments.has("--short"):
		await _stroll()

	await _blows()

	for level in range(1, 4):
		await _clear()
		_start_over()
		await _charged(level)

		for other: Array in OTHERS[level]:
			await _clear()
			_start_over()
			await _on_another(level, other)

	await _go_dark(1.6)
	print("Eclipse video memory peak reported by Godot (MiB) ", _peak / 1048576.0)
	get_tree().quit()


## The sword in his hand, from close by and from all round, one still of each (--close=folder).
func _from_close_by() -> void:
	const FROM: Array[Vector3] = [
		Vector3(0.5, 2.6, 34.0),
		Vector3(-0.9, 2.0, 40.0),
		Vector3(-1.9, 2.4, 40.0),
		Vector3(2.8, 2.6, 40.0),
		Vector3(0.0, 4.2, 40.0),
		Vector3(-0.5, 1.4, 44.0)
	]
	var blade: EclipseBlade = _sword._motion.blade

	_caption.get_parent().hide()

	for index in FROM.size():
		var aim: Vector3 = blade.to_global(Vector3.UP * 0.45)

		if index == 4:
			aim = _player.global_position + Vector3.UP * 1.1

		_view(FROM[index].x, FROM[index].y, 1.2, 0.0, FROM[index].z)
		_lens.global_position += aim - _player.global_position - Vector3.UP * 1.1
		_lens.look_at(aim)
		await _snap("close_%d" % index)

	# Held up at the last level, against the sky.
	_send_action(CUT, true)
	await _wait(HOLD[3])
	_view(0.5, 3.4, 0.35, 0.0, 44.0, 1.75)
	await _snap("raised_0")
	_view(-0.75, 2.6, 0.7, 0.0, 44.0, 2.0)
	await _snap("raised_1")
	_send_action(CUT, false)


func _snap(called: String) -> void:
	await _wait(0.25)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_arguments["--close"], called])


## One blow alone, for a close look: 0 the heavy ones, 1 to 3 the held ones, 4 the walk,
## 5 nothing more than the calling, 6 the sword let go and 7 its end when the mana is gone.
func _part(level: int) -> void:
	if level == 0:
		await _blows()
	elif level == 4:
		await _stroll()
	elif level == 5:
		await _wait(0.3)
	elif level == 6:
		await _let_go()
	elif level == 7:
		await _run_dry()
	else:
		await _charged(level)


func _process(delta: float) -> void:
	super(delta)

	if not _is_looking:
		return

	if not _follows.is_empty():
		_view.callv(_follows)

	var vitals: Vitals = _player.get_node("Vitals")
	var mana: float = vitals.value(Vitals.Pool.MANA)
	_peak = maxi(
		_peak, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	)
	_mana.text = "Mana   %d / %d" % [ceilf(mana), vitals.maximum(Vitals.Pool.MANA)]


## Close, from angle: the hands meet, part, and the sword comes out between them.
func _summon(angle: float) -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	_view(angle, 3.5, 1.35, 0.0, 34.0)
	await _click_slice(wheel.spells.find(_sword))
	print("called at frame ", Engine.get_frames_drawn())
	await _wait(2.75)


func _view(
	angle: float, distance: float, height: float, aim: float, fov: float, look: float = 1.06
) -> void:
	var center: Vector3 = _player.global_position + _ahead * aim
	var offset: Vector3 = _ahead.rotated(Vector3.UP, angle) * distance

	_lens.global_position = center + offset + Vector3.UP * height
	_lens.look_at(center + Vector3.UP * look)
	_lens.fov = fov
	_lens.current = true
	_show_sight(false)


func _see_as_player() -> void:
	_player.make_camera_current()
	_show_sight(true)


## The sight is of the player's camera: from anywhere else it marks nothing.
func _show_sight(is_shown: bool) -> void:
	(_player.get_node("SpellWheel") as SpellWheel)._crosshair.modulate.a = float(is_shown)


## The same chain three times without a stop, from three places.
func _blows() -> void:
	for index in 1 if _arguments.has("--short") else CHAIN_FROM.size():
		_follows = CHAIN_FROM[index]

		if _follows.is_empty():
			_see_as_player()

		await _clear()
		_start_over()
		_say(CHAIN_TAGS[index])
		_rival()

		await _wait(0.45)
		await _chain()
		await _wait(2.3)

	_follows = []


func _chain() -> void:
	for blow in EclipseBlows.CHAIN:
		await _tap(CUT)
		_creatures[0].set_physics_process(true)
		await _wait(EclipseBlows.TIMES[blow].y - TAP_SECONDS + 0.1)
		print("rival has left ", _creatures[0].vitals.value(Vitals.Pool.HEALTH))


## Who takes the whole chain: he moves and burns, and does not strike back.
func _rival() -> void:
	_targets(Creature.Species.BANDIT_CHIEF, 1, 2.05)
	_creatures[0]._cooldown = 99.0
	_creatures[0].vitals.set_base_maximum(Vitals.Pool.HEALTH, RIVAL_HEALTH)
	_creatures[0].vitals.refill()


func _start_over() -> void:
	_player.global_position = _home
	_player.velocity = Vector3.ZERO
	(_player.get_node("Vitals") as Vitals).refill()


## The last drop goes with him facing the lens: the sword is seen and heard coming apart, and the
## theme dies away with it.
func _run_dry() -> void:
	var vitals: Vitals = _player.get_node("Vitals")

	await _clear()
	_say("Sem mana, a espada se desfaz")
	_view(0.55, 3.7, 1.4, 0.0, 40.0)
	await _wait(1.3)
	vitals.spend(Vitals.Pool.MANA, vitals.value(Vitals.Pool.MANA))
	await _wait(2.6)
	await _go_dark(1.6)


func _let_go() -> void:
	_say("Tecla 1    ·    A espada se desfaz")
	_view(0.45, 3.4, 1.35, 0.0, 38)
	await _wait(0.7)
	await _tap(WeaponHands.TOGGLE_ACTION)
	await _wait(1.65)


## Standing, seen all round, and then walking towards the eye, running and away from it: fire is
## judged in motion.
func _stroll() -> void:
	const TURN: int = 260
	const WALK: int = 130
	const RUN: int = 80
	const SPRINT: int = 55

	_say("Eclipse    ·    Parado")

	for frame in TURN:
		_view(0.7 - frame * 0.012, 3.3, 1.25, 0.0, 40.0, 0.95)
		await get_tree().physics_frame

	_say("Eclipse    ·    Andando e correndo")
	_send_action(&"walk", true)
	_send_action(&"move_forward", true)

	for frame in WALK + RUN + SPRINT:
		if frame == WALK:
			_send_action(&"walk", false)
		elif frame == WALK + RUN:
			_send_action(&"sprint", true)

		var round_him: float = smoothstep(WALK - 25.0, WALK + 45.0, frame)

		_view(lerpf(0.45, PI - 0.45, round_him), 3.7, 1.35, 0.0, 42.0, 0.95)
		await get_tree().physics_frame

	_send_action(&"move_forward", false)
	_send_action(&"sprint", false)
	await _wait(0.6)


func _charged(level: int) -> void:
	_say(TAGS[level])
	_targets(Creature.Species.BANDIT, 3 if level == 2 else 1, 3.4 if level == 2 else 3.0)

	if level == 1:
		_view(-1.75, 4.9, 1.5, 1.5, 34, 1.1)
	elif level == 2:
		_view(-2.35, 6.2, 2.5, 1.7, 38, 1.0)
	elif level == 3:
		_view(-1.85, 5.9, 1.7, 1.5, 38, 1.5)

	await _wait(0.43)
	await _hold_attack(level)

	if level == 1:
		await _wait(EclipseBlows.TIMES[EclipseBlows.CHARGED[1]].x + 0.16)
		_through_him(3.0)
		await _wait(2.3)
	else:
		await _wait(1.0 if level == 3 else 0.72)

		# What was cut.
		_view(-1.95, 6.4 if level == 2 else 5.4, 1.75, 2.2, 40, 0.85)
		await _wait(1.9)

	print("Eclipse stroke ", level, " actual table entry ", _sword.level, " at ", _seconds)


## The same blow on a body that lives through it: it opens and the fire closes it.
func _on_another(level: int, other: Array) -> void:
	var creature: Creature

	_say("%s    ·    %s" % [TAGS[level], other[2]])

	if other[0] is StringName:
		var boss: Boss = Boss.new(other[0])

		boss.ground = _height_at
		boss.prey = _player
		boss.position = _player.global_position + _ahead * (other[1] as float)
		boss.position.y = _height_at(boss.position.x, boss.position.z)
		_creatures.append(boss)
		add_child(boss)
		boss.set_physics_process(false)
		boss.look_at(_player.global_position, Vector3.UP, true)
		boss._body.rest(&"Idle")
		# Awake: who sits waiting takes nothing.
		boss._state = Boss.State.OPEN
		creature = boss
	else:
		_targets(other[0], 1, other[1])
		creature = _creatures[0]
		creature.vitals.set_base_maximum(Vitals.Pool.HEALTH, 4000.0)
		creature.vitals.refill()

	_view(-1.0 if level == 1 else -2.2, 5.6, 1.7, 2.2, 38, 1.0)
	await _wait(0.35)
	await _hold_attack(level)
	await _wait(EclipseBlows.TIMES[EclipseBlows.CHARGED[level]].x + 0.1)

	if level == 1:
		_through_him(other[1])
	else:
		_view(-2.2, 6.0, 1.7, (other[1] as float) * 0.7, 40, 1.35)

	await _wait(1.9)


## From behind who took the thrust: the hole goes from his chest to his back, and through it is
## seen who made it.
func _through_him(away: float) -> void:
	_view(0.5, 3.6, 1.35, away + 0.5, 40, 0.95)


## Picture and sound go together, and nothing is cut short.
func _go_dark(seconds: float) -> void:
	var dark: ColorRect = ColorRect.new()
	var canvas: CanvasLayer = CanvasLayer.new()
	var fall: AudioEffectAmplify = AudioEffectAmplify.new()
	var fade: Tween = create_tween().set_parallel()

	canvas.layer = 120
	dark.color = Color(0, 0, 0, 0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(dark)
	add_child(canvas)
	AudioServer.add_bus_effect(0, fall)
	fade.tween_property(dark, ^"color:a", 1.0, seconds)
	fade.tween_property(fall, ^"volume_db", -50.0, seconds).set_ease(Tween.EASE_IN)
	await fade.finished


func _hold_attack(level: int) -> void:
	_send_action(CUT, true)
	await _wait(HOLD[level])
	_send_action(CUT, false)


func _targets(kind: Creature.Species, count: int, away: float) -> void:
	_send(kind, count, away, false)

	for creature in _creatures:
		creature.set_physics_process(false)
		creature.look_at(_player.global_position, Vector3.UP, true)
