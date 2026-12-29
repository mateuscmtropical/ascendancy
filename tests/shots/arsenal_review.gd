extends "res://tests/shots/animation_review.gd"

## Comparação em estúdio a 30 quadros por segundo. O relógio das poses e das
## entradas conta em sessenta avos. Cada foto é o quadro do jogo sem recorte.
## --old mostra a lança comum. --coalward escolhe o couro e o machado.
## --only-gear ou --only-capes limita o lote. --roll seleciona a cambalhota.
## --indices=2,3,4 limita as tomadas. --out=PASTA escolhe o destino das fotos.

const ROLL = [
	["male", "melee/Roll_Armed", 94, 0., 1.46, 2.4],
	["female", "melee/Roll_Armed", 113, 0., 1.46, 2.4],
]
const LEATHER = [&"capuz", &"sobretudo_couro", &"luvas_couro", &"botas_couro"]
const SETS = [
	["daggers", "Idle", 173, 0.0, 0.75, 2.16],
	["daggers", "Run", 119, 0.20, 1.05, 2.20],
	["daggers", "fang_flurry", 140, 0.35, 1.70, 2.28],
	["daggers", "falling_scissors", 112, 0.25, 1.45, 2.74],
	["male", "melee/Idle_Armed", 171, 0.0, 0.75, 2.06],
	["male", "melee/Run_Armed", 126, 0.0, 1.10, 2.22],
	["female", "melee/Great_Diagonal", 150, 0.0, 1.00, 2.18],
	["female", "combat/Jump_Air", 116, 0.0, 0.95, 2.34],
	["king", "Idle", 175, 0.0, 0.75, 2.1],
	["king", "Run", 130, 0.2, 1.05, 2.08],
	["king", "chain_haul", 179, 2.25, 1.40, 2.0],
	["king", "throne_leap", 126, 0.50, 1.25, 2.66],
	["daggers", "Idle", -11, 0.0, 0.3, 2.1],
	["daggers", "Run", 125, 0.2, 0.4, 4.2],
	["male", "melee/Idle_Armed", -9, 0.0, 0.3, 2.0],
	["male", "melee/Run_Armed", 134, 0.2, 0.4, 4.2],
	["king", "Idle", -11, 0.0, 0.3, 2.06],
	["king", "Run", 125, 0.2, 0.4, 4.2],
	["female", "melee/Idle_Armed", 160, 0., 0.3, 2.1],
	["female", "melee/Idle_Armed", -8, 0., 0.3, 2.1]
]
const IRON = [&"elmo_ferro", &"peitoral_ferro", &"grevas_ferro", &"manoplas_ferro"]
const SCENES = [
	["male", "plate", 90],
	["female", "turn", 90],
	["male", "thrust", 126],
	["female", "hold", 132],
	["male", "plunge", 114],
	["male", "steel", 60],
	["male", "gibao", 12],
	["male", "sobretudo_couro", 12],
	["female", "sobretudo_preto", 12],
	["female", "capuz", 12],
	["male", "front", 12],
	["female", "front", 12],
	["male", "back", 12],
	["female", "back", 12],
	["male", "head", 12],
	["male", "point", 12],
	["male", "combat", 12],
	["female", "combat", 12],
	["male", "armed_front", 12],
	["male", "armed_back", 12],
	["male", "target", 156],
]
var _hero: PlayerController
var _model: CharacterModel
var _hands: WeaponHands
var _fighter: UnarmedFighter
var _gear_set: Inventory
var _tick: int
var _take: int

var _film: int = 0

var _leather: bool
var _old: bool
var _roll: bool
var _indices: PackedStringArray


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_leather = "--coalward" in args
	_old = "--old" in args
	_roll = "--roll" in args
	_out = "/tmp/astra_stills"
	for arg in args:
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--indices="):
			_indices = arg.trim_prefix("--indices=").split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	seed(2648)
	_studio()
	_lens.environment.background_color = Color("708497")
	_lens.environment.ambient_light_energy = 0.78
	_lens.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_lens.environment.tonemap_exposure = 1.12
	_lens.environment.glow_enabled = true
	_lens.environment.glow_intensity = 0.56
	_lens.make_current()
	await get_tree().process_frame
	if "--only-gear" not in args:
		var poses: Array = ROLL if _roll else SETS
		for idx in poses.size():
			if _indices.is_empty() or str(idx) in _indices:
				await _cloth_take(idx, poses[idx])
	if not _roll and "--only-capes" not in args:
		var ground = StaticBody3D.new()
		var floor_shape = CollisionShape3D.new()
		floor_shape.shape = WorldBoundaryShape3D.new()
		ground.add_child(floor_shape)
		add_child(ground)
		await get_tree().process_frame
		for idx in SCENES.size():
			if _indices.is_empty() or str(idx) in _indices:
				await _shoot(idx)
	print("PROOF_END ", Engine.get_process_frames())
	get_tree().quit()


func _photo(key: String) -> void:
	await RenderingServer.frame_post_draw
	var pic: Image = get_viewport().get_texture().get_image()
	var result: Error = pic.save_jpg(_out.path_join(key + ".jpg"), 0.985)
	print("STILL ", key, " ", pic.get_size(), " rc=", result)


func _cloth_take(i: int, take: Array) -> void:
	var role: String = take[0]
	var clip: StringName = take[1]
	var hero: bool = role in ["male", "female"]
	var height = 1.95
	_stride = 0.0
	_steps.restart()
	if hero:
		var model: CharacterModel = (
			preload("res://features/player/character_model.tscn").instantiate()
		)
		model.body_scene = load("res://art/characters/adventurer_%s.gltf" % role)
		add_child(model)
		_actor = model
		var gear: Inventory = Inventory.new()
		for piece in BossPrizes.KNIGHT_SET:
			gear.add_item(piece, 1)
			gear.equip(piece)
		var worn: Dictionary[StringName,Node3D] = {}
		PlayerOutfit.dress(model, gear, worn)
		gear.free()
		_player = model.get_node("AnimationPlayer")
	else:
		height = _spawn(role)
		for crystal: Node3D in _actor.find_children("*", "KarmaCrystal", true, false):
			crystal.visible = false
		for gizmo: Sprite3D in _actor.find_children("*", "Sprite3D", true, false):
			gizmo.visible = false
		for label: Label3D in _actor.find_children("*", "Label3D", true, false):
			label.visible = false
	_actor.position = Vector3.ZERO
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.active = true
	_player.play("melee/Idle_Armed" if hero else "Idle", 0.0)
	for step in 9:
		_player.advance(STEP * 2.0)
		await get_tree().process_frame
	var count = _play(clip, role)
	if role == "king" and clip == "Run":
		_stride = BossCatalog.of(&"floor_boss")["speed"].y
	if hero and clip in [&"melee/Run_Armed", &"melee/Roll_Armed"]:
		_stride = 5.0
	var angle = deg_to_rad(take[2])
	var ease = take[5] * height
	var dist = Vector3(sin(angle), 0.09, cos(angle)) * ease
	var begin = roundi(take[3] * 60)
	var end = begin + roundi(take[4] * 60)
	print(
		"TAKE ",
		i,
		" ",
		role,
		" ",
		clip,
		" height ",
		height,
		" frames ",
		count,
		" from ",
		Engine.get_process_frames(),
		" position ",
		_actor.global_position
	)
	var start_frame: int = -24 if _stride > 0.0 and not _roll else 0
	for frame in range(start_frame, end, 2):
		if frame == begin - begin % 2:
			_film = Engine.get_process_frames()
		var time = frame * STEP
		if hero and clip == "combat/Jump_Air":
			_actor.position.y = sin(PI * clampf(time / 0.75, 0., 1.)) * 0.86
			_actor.position.z = time * 3.
			if frame == 46:
				_player.play("ual1/Jump_Land", 0.05)
			_player.advance(STEP * 2.0)
		else:
			_player.seek(
				(
					fposmod(time * _player.speed_scale, _player.current_animation_length)
					if _stride > 0.0
					else minf(time * _player.speed_scale, _player.current_animation_length)
				),
				true
			)
			_advance(clip, time)
			if not hero and _stride == 0.0:
				_advance(clip, time + STEP)
		var target = _actor.position + Vector3.UP * height * (0.365 if _roll else 0.49)
		if hero:
			target.y -= _actor.position.y * 0.3
		else:
			target.y += (
				(_actor as Boss)._boss_body()._lift.position.y
				* (_actor as Boss)._boss_body().global_basis.y.length()
				* 0.78
			)
		_lens.position = target + dist
		_lens.look_at(target)
		if _roll:
			if frame in [4, 20, 30, 34, 36, 38, 40, 42, 44, 46, 48, 50, 56, 70, 82]:
				await _photo("roll_%02d_%03d" % [i, frame])
		elif frame >= begin and frame % 10 == 4:
			await _photo("cape_%02d_%03d" % [i, frame])
		await get_tree().process_frame
	var group: String = "roll" if _roll else "cape"
	print("RANGE %s_%02d %d %d" % [group, i, _film, Engine.get_process_frames()])
	_actor.queue_free()
	await get_tree().process_frame


func _cue(move: FighterMoves.Move, key: String) -> void:
	print("CUE ", _take, " ", _tick, " ", key, " ", FighterMoves.Move.keys()[move])


func _wear(kind: StringName) -> void:
	_gear_set.add_item(kind, 1)
	_gear_set.equip(kind)


func _shoot(i: int) -> void:
	_take = i
	_tick = -1
	var sex: String = SCENES[i][0]
	var scene: String = SCENES[i][1]
	var length: int = SCENES[i][2]
	var weapon_kind: StringName = &"machado" if _leather else (&"lanca" if _old else &"tidewake")
	if _leather and scene in ["thrust", "hold"]:
		length = 198 if scene == "thrust" else 168
	var has_weapon: bool = (
		scene
		in ["thrust", "hold", "plunge", "turn", "combat", "target", "armed_front", "armed_back"]
	)
	var closeup: bool = scene in ["steel", "point"]
	var figure: Node3D
	var foe: Creature
	var taps: int = 0
	var linked: int = -1
	var release: int = -10
	if closeup:
		figure = load("res://art/weapons/%s.glb" % weapon_kind).instantiate()
		add_child(figure)
		figure.position.y = 1.0
		figure.rotation.z = -0.31
	else:
		_hero = preload("res://features/player/player.tscn").instantiate()
		add_child(_hero)
		_hero.set_appearance(load("res://art/characters/adventurer_%s.gltf" % sex), Color("573931"))
		_model = _hero.get_node("CharacterModel")
		_hands = _hero.get_node("WeaponHands")
		_fighter = _hero.get_node("UnarmedFighter")
		_gear_set = _hero.get_node("Inventory")
		_fighter.move_started.connect(_cue.bind("start"))
		_fighter.strike_reached.connect(_cue.bind("strike"))
		for ui: CanvasLayer in _hero.find_children("*", "CanvasLayer", true, false):
			ui.hide()
		for ui: Control in _hero.find_children("*", "Control", true, false):
			ui.hide()
		_gear_set.unequip(&"broquel")
		_gear_set.unequip(&"espada_curta")
		if i in [6, 7, 8, 9]:
			_wear(StringName(scene))
			if i in [6, 7, 8]:
				_wear(&"botas_couro")
				_wear(&"luvas_couro")
		else:
			for part in LEATHER if _leather else IRON:
				_wear(part)
		if has_weapon:
			_wear(weapon_kind)
			_hands.set_armed(true)
			if i == 3:
				_hands.call("_set_grip", true, false)
		_model.global_basis = Basis.IDENTITY
		_hero.lock_facing = Vector3.BACK
		figure = _hero
		if scene == "target":
			foe = Creature.new()
			foe.species = Creature.Species.GOBLIN
			foe.home = Vector3.BACK * 1.58
			foe.position = foe.home
			foe.group = [foe]
			foe.seed_random(574)
			foe.ground = func(_x: float, _z: float) -> float: return 0.0
			add_child(foe)
			foe.look_at(_hero.global_position, Vector3.UP, true)
			for crystal: Node3D in foe.find_children("*", "KarmaCrystal", true, false):
				crystal.visible = false
	_lens.make_current()
	for lead in 19:
		await get_tree().process_frame
	print("TAKE ", i, " ", sex, " ", scene, " ", figure.global_position)
	_film = Engine.get_process_frames()
	for k in range(0, length, 2):
		_tick = k
		var t = float(k) / maxf(1., length - 1.)
		if scene == "thrust":
			var tap: bool = k == 6
			if _fighter.is_attacking() and taps < (4 if _leather else 3):
				var move: FighterMoves.Move = _fighter.current_move()
				var cue: float = FighterMoves.STRIKE_SECONDS_BY_MOVE[move]
				if _fighter.move_seconds() >= cue and linked != move:
					tap = true
					linked = move
			if tap:
				_press(true)
				release = k + 2
				taps += 1
			if k == release:
				_press(false)
		if scene in ["hold", "target"]:
			if k == 6:
				_press(true)
			if k == 36:
				_press(false)
		if scene == "plunge":
			if k == 4:
				Input.parse_input_event(_jump(true))
			if k == 8:
				Input.parse_input_event(_jump(false))
			if k == 26:
				_hands.take_input(_event(true), false, true)
			if k == 30:
				_press(false)
		var high = figure.global_position.y
		var center = figure.global_position + Vector3.UP * 0.965
		var angle = -13.0
		var dist = 3.76
		var tilt = 0.035
		match scene:
			"plate":
				angle = lerpf(-58., 47., smoothstep(0., 1., t))
				dist = lerpf(3.92, 2.24, t)
				center.y += 0.39 * t
			"turn":
				angle = lerpf(171., 309., t)
				dist = 4.58
			"thrust", "hold", "plunge", "target":
				center.z += 0.7
				center.y -= high * 0.6
				angle = -65. if scene == "thrust" else -48. - 38. * t
				dist = 5.28 if _leather and scene != "plunge" else 6.2
				tilt = 0.25 if scene == "plunge" else 0.16
			"steel", "point":
				figure.rotation.y = lerpf(-0.48, 0.74, t)
				var h: float = 0.45 if _leather else 1.025
				dist = 0.77 if _leather else 1.5
				if scene == "steel":
					h = lerpf(0.19 if _leather else 0.38, h, t)
					dist = lerpf(1.68 if _leather else 4.0, dist, t)
				center = figure.to_global(Vector3.UP * h + Vector3.RIGHT * 0.033)
				angle = 0.
			"head":
				center.y += 0.56
				dist = 1.46
				angle = -24.
			"back":
				angle = 161.
			"combat":
				angle = -120.
				dist = 8.1
				tilt = 0.22
			"armed_front":
				angle = -22.
				dist = 4.8
			"armed_back":
				angle = 161.
				dist = 4.8
		_lens.position = (
			center + Vector3(sin(deg_to_rad(angle)), tilt, cos(deg_to_rad(angle))) * dist
		)
		_lens.look_at(center)
		if k == 6 or (length > 12 and k % 6 == 0 and k > 0):
			await _photo("gear_%02d_%03d" % [i, k])
		await get_tree().process_frame
	print("RANGE gear_%02d %d %d" % [i, _film, Engine.get_process_frames()])
	if is_instance_valid(foe):
		foe.queue_free()
	figure.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _jump(pressed: bool) -> InputEventAction:
	var command = InputEventAction.new()
	command.action = &"jump"
	command.pressed = pressed
	return command


func _event(pressed: bool) -> InputEventAction:
	var input = InputEventAction.new()
	input.action = &"attack_punch"
	input.pressed = pressed
	return input


func _press(pressed: bool) -> void:
	_hands.take_input(_event(pressed), true)
