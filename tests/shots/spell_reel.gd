class_name SpellReel
extends Node3D
## The starter spells and the levels of the fireball filmed in the game itself: the real hero in the
## open world, played through the same input events as the player's, against creatures that fight
## back, with a caption on what is being shown. Chapters: wheel, darts, gust, frost, chain,
## dart_levels, gust_levels, frost_levels, levels (the fireball's).
## Arguments after --: [--only=<chapter>,...] [--flat] (a bare floor instead of the world: quick, to
## look at the effects) [--start=x,z] [--heading=<degrees>] (0 = north) [--time-of-day=0.25]
## [--stills=<folder>] (a picture every --step seconds, 0.1 by default).
## Record with --write-movie and --fixed-fps 60. Closes by itself at the end.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const CHAPTERS: String = "wheel,darts,gust,frost,chain,dart_levels,gust_levels,frost_levels,levels"
## The chapters of the charge levels: which spell, against whom and how far (m),
## farther the longer the charge, so that it is ready when they come.
const CHARGES: Dictionary[StringName, Array] = {
	&"dart_levels": [0, RAGGED, 12.0],
	&"gust_levels": [1, GOBLIN, 10.0],
	&"frost_levels": [2, WOLF, 13.0],
}
const CHARGE_ROOM: float = 6.0
const LEVEL_TEXTS: Array[Array] = [
	[
		"3 dardos",
		"5 dardos que estouram mais largo",
		"7 dardos que saltam para outro inimigo",
		"9 dardos e um cometa que estoura no grupo"
	],
	[
		"uma onda à frente",
		"duas ondas, mais longe",
		"em volta do herói, e atordoa",
		"em volta, e um redemoinho que puxa e corta"
	],
	[
		"uma linha",
		"dentes maiores, mais longe",
		"três linhas",
		"três linhas e uma coroa que congela"
	],
]
const PROBE_HEIGHT: float = 400.0
const SETTLE_LIMIT_MSEC: int = 90000
const STEPS_PER_SECOND: float = 60.0
const AIM_HEIGHT: float = 1.0
## How fast the camera turns to who it looks at (share a second).
const LOOK_PACE: float = 6.0
const HERO_HEALTH: float = 900.0
const TAP_SECONDS: float = 0.05
const CUT: StringName = &"attack_punch"
const GOBLIN: Creature.Species = Creature.Species.GOBLIN
const RAGGED: Creature.Species = Creature.Species.GOBLIN_RAGGED
const SLIME: Creature.Species = Creature.Species.SLIME
const WOLF: Creature.Species = Creature.Species.WOLF

var _arguments: Dictionary[String, String] = {}
var _player: PlayerController
var _hub: Hub
var _creatures: Array[Creature] = []
var _heading: float = 0.0
var _home: Vector3
## Where the camera looks when nobody is there.
var _far_point: Vector3
var _is_looking: bool = false
var _caption: Label = Label.new()
var _chapter: StringName = &""
var _still_wait: float = 0.0
var _seconds: float = 0.0


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	_heading = deg_to_rad(_arguments.get("--heading", "90").to_float())
	_run.call_deferred()


func _process(delta: float) -> void:
	if not _is_looking:
		return

	_look(delta)
	_seconds += delta
	_still_wait -= delta

	if _arguments.has("--stills") and _still_wait <= 0.0:
		_still_wait = _arguments.get("--step", "0.1").to_float()
		get_viewport().get_texture().get_image().save_jpg(
			"%s/%s_%06.2f.jpg" % [_arguments["--stills"], _chapter, _seconds], 0.9
		)


func _run() -> void:
	var wanted: PackedStringArray = _arguments.get("--only", CHAPTERS).split(",")

	if _arguments.has("--flat"):
		_build_floor()
	else:
		await _open_world()

	_get_ready()
	await _wait(1.5)

	for chapter: StringName in CHAPTERS.split(","):
		if chapter in wanted:
			_chapter = chapter
			print("REEL %s at %.2f s" % [chapter, _seconds])

			if CHARGES.has(chapter):
				await _show_charges.callv(CHARGES[chapter])
			else:
				await call(&"_show_" + chapter)

			await _clear()

	get_tree().quit()


func _show_darts() -> void:
	_say("Star Darts: três toques seguidos (C ou toque no Q), e o terceiro é o grande")
	_send(RAGGED, 3, 14.0)
	await _wait(0.3)
	_pick(0)
	await _tap_chain(0.36)
	await _wait(0.75)
	Input.action_press(&"move_right")
	await _tap_chain(0.36)
	Input.action_release(&"move_right")
	await _wait(1.0)


func _show_gust() -> void:
	_say("Gust: empurra, varre para o lado e, no terceiro, joga longe; o corte liga depois")
	_pick(1)
	_send(GOBLIN, 3, 7.5)
	await _until_near(3.6)
	await _tap_chain(0.5)
	await _wait(0.45)
	Input.action_press(&"move_forward")
	await _until_near(2.4)
	await _tap(CUT)
	await _wait(0.3)
	await _tap(CUT)
	Input.action_release(&"move_forward")
	await _wait(0.35)
	await _tap(&"quick_cast")
	await _wait(1.1)


func _show_frost() -> void:
	_say("Frost Spikes: linha, serpente e o dente grande; quem é pego fica lento")
	_pick(2)
	_send(WOLF, 4, 11.0)
	await _until_near(8.0)
	await _tap_chain(0.58)
	await _wait(0.7)
	await _tap(CUT)
	await _wait(0.35)
	await _tap(CUT)
	await _wait(1.0)


func _tap_chain(gap: float) -> void:
	for cast in QuickSpell.CHAIN:
		await _tap(&"quick_cast")
		await _wait(gap)


## Each level of a starter spell, held as a player holds it: the key down, the marks filling under
## the crosshair, and up.
func _show_charges(index: int, kind: Creature.Species, away: float) -> void:
	var cast: QuickCast = _player.get_node("QuickCast")
	var numbers: QuickSpellNumbers = cast.spells[index].numbers
	var title: String = numbers.title

	for level in range(1, numbers.level_count() + 1):
		var points: int = numbers.at(level).intelligence
		var text: String = LEVEL_TEXTS[index][level - 1]

		_learn(points)
		_pick(index)
		_say("%s %s, Inteligência %d: %s" % [title, FireballLevels.NUMERALS[level], points, text])
		_send(kind, 4, away + numbers.at(level).charge_seconds * CHARGE_ROOM)
		await _wait(0.5)

		if index == 1 and level == 1:
			await _until_near(4.2)

		_send_action(&"quick_cast", true)
		await _wait(TAP_SECONDS if level == 1 else numbers.at(level).charge_seconds + 0.35)

		if index == 1 and level > 1:
			await _until_near(6.0)

		_send_action(&"quick_cast", false)
		await _wait(2.6 if level == numbers.level_count() else 1.7)
		await _clear()


func _show_wheel() -> void:
	_send(RAGGED, 3, 17.0)
	_say("Segurar Q abre a roda; o mouse aponta; o clique escolhe e lança")
	await _wait(0.5)
	await _click_slice(4)
	await _wait(1.0)
	_say("Depois, um toque no Q (ou C) lança de novo a escolhida")
	await _tap(&"spell_wheel")
	await _wait(0.45)
	await _tap(&"quick_cast")
	await _wait(0.9)
	_say("Outra na roda: Frost Spikes")
	await _click_slice(6)
	await _wait(1.6)


func _show_chain() -> void:
	_say("Encadeando com corte, esquiva, pulo e corrida")
	_send(RAGGED, 3, 14.0)
	_pick(0)
	Input.action_press(&"move_forward")
	await _wait(0.35)
	await _tap(&"quick_cast")
	await _wait(0.2)
	await _tap(&"dodge")
	await _wait(0.45)
	await _tap(CUT)
	await _wait(0.3)
	await _tap(CUT)
	Input.action_release(&"move_forward")
	await _wait(0.3)
	_pick(1)
	await _tap(&"quick_cast")
	await _wait(0.3)
	_pick(2)
	await _tap(&"quick_cast")
	await _wait(0.45)
	Input.action_press(&"move_back")
	await _tap(&"dodge")
	await _wait(0.5)
	Input.action_release(&"move_back")
	_pick(0)
	await _tap(&"jump")
	await _wait(0.2)
	await _tap(&"quick_cast")
	await _wait(0.32)
	await _tap(&"quick_cast")
	await _wait(0.6)
	await _tap_chain(0.36)
	await _wait(1.0)


func _show_levels() -> void:
	var levels: FireballLevels = FireballLevels.table()
	var spell: FireballSpell = _player.get_node("FireballSpell")

	for level in range(1, levels.count() + 1):
		var points: int = levels.intelligence[level - 1]

		_learn(points)
		_say("Bola de fogo %s  ·  Inteligência %d" % [FireballLevels.NUMERALS[level], points])
		_send(SLIME, 3, 17.0, false)
		await _wait(0.5)
		_send_action(&"spell_wheel", true)
		await _wait(SpellWheel.OPEN_HOLD_SECONDS + 0.15)
		_point_at(2)
		await _wait(0.2)
		_send_action(CUT, true)
		_send_action(&"spell_wheel", false)
		await _wait(spell.top_seconds() + 0.45)
		_send_action(CUT, false)
		await _wait(2.3)
		await _clear()


## The world, at the start asked for, once everything round it is there.
func _open_world() -> void:
	var start: PackedStringArray = _arguments.get("--start", "-119,-57").split(",")
	var spot: Vector2 = Vector2(start[0].to_float(), start[1].to_float())
	var began: int = Time.get_ticks_msec()

	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	_hub.start_playing(CharacterSelect.Choice.MALE)
	_set_hour()
	(_hub.get_node("FpsCounter") as CanvasLayer).hide()
	_player = _hub.get_node("Player")
	_player.set_physics_process(false)
	_player.global_position = Vector3(spot.x, PROBE_HEIGHT, spot.y)
	await _wait(1.0)

	while not _hub.is_settled() and Time.get_ticks_msec() - began < SETTLE_LIMIT_MSEC:
		await get_tree().process_frame

	_player.global_position = Vector3(spot.x, _height_at(spot.x, spot.y) + 0.3, spot.y)
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(true)


func _build_floor() -> void:
	var stage: Node3D = (load("res://tests/shots/creature_fight.tscn") as PackedScene).instantiate()
	var ground: MeshInstance3D = stage.get_node("Ground")
	var grass: StandardMaterial3D = StandardMaterial3D.new()

	stage.set_script(null)
	# The green of the fields: on the pale bench the light of the spells did not show.
	grass.albedo_color = Color(0.2, 0.33, 0.13)
	ground.material_override = grass
	ground.scale = Vector3.ONE * 4.0
	add_child(stage)
	_player = stage.get_node("Player")


func _get_ready() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	var vitals: Vitals = _player.get_node("Vitals")

	_player.make_camera_current()
	_home = _player.global_position
	_far_point = _home + Vector3.FORWARD.rotated(Vector3.UP, _heading) * 40.0
	vitals.set_base_maximum(Vitals.Pool.HEALTH, HERO_HEALTH)
	vitals.refill()
	_caption.add_theme_font_size_override(&"font_size", 26)
	_caption.add_theme_constant_override(&"outline_size", 8)
	_caption.add_theme_color_override(&"font_outline_color", Color(0.12, 0.09, 0.16))
	_caption.position = Vector2(40.0, get_viewport().get_visible_rect().size.y - 90.0)
	layer.layer = 20
	layer.add_child(_caption)
	add_child(layer)
	_player.get_node("CameraYaw").global_rotation.y = _heading
	_send_action(&"toggle_weapon", true)
	_send_action(&"toggle_weapon", false)
	_is_looking = true


## Some of a kind, side by side, that far ahead of the hero.
func _send(kind: Creature.Species, count: int, away: float, does_fight: bool = true) -> void:
	var ahead: Vector3 = (_far_point - _player.global_position) * Vector3(1.0, 0.0, 1.0)
	var group: Array[Creature] = []

	ahead = ahead.normalized()

	for index in count:
		var creature: Creature = Creature.new()
		var aside: float = (index - (count - 1) * 0.5) * 2.2
		var spot: Vector3 = _player.global_position + ahead * away

		spot += ahead.cross(Vector3.UP) * aside + ahead * absf(aside) * 0.4
		spot.y = _height_at(spot.x, spot.z)
		creature.species = kind
		creature.prey = _player
		creature.ground = _height_at
		creature.position = spot
		creature.seed_random(40 + _creatures.size())
		group.append(creature)
		add_child(creature)
		creature.look_at(_player.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * spot.y)

		if does_fight:
			creature.alert()

	for creature in group:
		creature.group = group

	_creatures.append_array(group)


## The same hour for every chapter: the day of the game goes by in minutes.
func _set_hour() -> void:
	if _hub != null:
		_hub.set_time_of_day(_arguments.get("--time-of-day", "0.25").to_float())


## Everybody goes, the hero walks back to the start with full bars.
func _clear() -> void:
	for creature in _creatures:
		if is_instance_valid(creature):
			creature.queue_free()

	_creatures.clear()
	_set_hour()
	(_player.get_node("Vitals") as Vitals).refill()

	if _player.global_position.distance_to(_home) > 6.0:
		_player.global_position = _home + Vector3.UP * 0.2

	await _wait(0.4)


func _learn(points: int) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var vitals: Vitals = _player.get_node("Vitals")

	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, points, vitals)
	vitals.refill()


func _pick(index: int) -> void:
	var cast: QuickCast = _player.get_node("QuickCast")

	cast.pick(cast.spells[index])


func _click_slice(index: int) -> void:
	_send_action(&"spell_wheel", true)
	await _wait(SpellWheel.OPEN_HOLD_SECONDS + 0.2)
	_point_at(index)
	await _wait(0.45)
	_send_action(CUT, true)
	await _wait(TAP_SECONDS)
	_send_action(CUT, false)
	_send_action(&"spell_wheel", false)


func _point_at(index: int) -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var way: Vector2 = Vector2.UP.rotated(TAU * index / wheel.spells.size())

	wheel.point(way * SpellWheel.AIM_REACH)


## The camera goes after the nearest one alive, as a player's would.
func _look(delta: float) -> void:
	var yaw: Node3D = _player.get_node("CameraYaw")
	var pitch: Node3D = yaw.get_node("CameraPitch")
	var target: Creature = _nearest_alive()
	var goal: Vector3 = _far_point if target == null else target.global_position
	var way: Vector3 = goal + Vector3.UP * AIM_HEIGHT - yaw.global_position
	var share: float = 1.0 - exp(-LOOK_PACE * delta)
	var flat: float = maxf(Vector2(way.x, way.z).length(), 4.0)

	if (_player.get_node("SpellWheel") as SpellWheel).is_open:
		return

	yaw.global_rotation.y = lerp_angle(yaw.global_rotation.y, atan2(-way.x, -way.z), share)
	pitch.rotation.x = lerp_angle(pitch.rotation.x, atan2(way.y, flat), share)


## Waits for the first of them to come that close.
func _until_near(metres: float) -> void:
	for step in 240:
		var nearest: Creature = _nearest_alive()

		if nearest == null or nearest.position.distance_to(_player.position) <= metres:
			return

		await get_tree().physics_frame


func _nearest_alive() -> Creature:
	var best: Creature = null
	var best_distance: float = INF

	for creature in _creatures:
		if not is_instance_valid(creature) or creature.vitals.is_dead():
			continue

		var distance: float = creature.global_position.distance_to(_player.global_position)

		if distance < best_distance:
			best = creature
			best_distance = distance

	return best


func _height_at(x: float, z: float) -> float:
	var from: Vector3 = Vector3(x, PROBE_HEIGHT, z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * PROBE_HEIGHT * 2.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	return hit.position.y if not hit.is_empty() else 0.0


func _say(text: String) -> void:
	_caption.text = text


func _tap(action: StringName) -> void:
	_send_action(action, true)
	await _wait(TAP_SECONDS)
	_send_action(action, false)


func _send_action(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	for step in roundi(seconds * STEPS_PER_SECOND):
		await get_tree().physics_frame
