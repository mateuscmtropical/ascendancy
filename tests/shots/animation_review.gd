extends Node3D
## Body and feet against a ruled floor. Record at --fixed-fps 60 with
## -- --out=/tmp/frames --takes=daggers:Run:80,sword:wide_spin:32,king:shield_bash:15
## Each take follows the actor. Positive angles look from its left. --cycles repeats the gaits.

const CHIEFS: Dictionary[String, StringName] = {
	"king": &"floor_boss",
	"alpha": &"mini_north",
	"foreman": &"mini_south",
	"sword": &"boss_2",
	"daggers": &"boss_2"
}
const WOLVES: Dictionary[String, PackedScene] = {
	"wolf": preload("res://art/creatures/wolf/wolf.glb"),
	"grey": preload("res://art/creatures/wolf_grey/wolf_grey.glb")
}
const MOBS: Dictionary[String, Creature.Species] = {
	"archer": Creature.Species.GOBLIN,
	"raider": Creature.Species.GOBLIN,
	"slime": Creature.Species.SLIME_BRUTE,
	"bell": Creature.Species.BRINEBELL,
	"cap": Creature.Species.MURKCAP,
	"skull": Creature.Species.HOARSKULL,
	"worm": Creature.Species.DELVEMAW,
	"bow": Creature.Species.LIVING_ARMOR,
	"staff": Creature.Species.LIVING_ARMOR,
	"bandit": Creature.Species.BANDIT,
	"hound": Creature.Species.WOLF
}
const STEP: float = 1.0 / 60.0
var _lens: Camera3D = Camera3D.new()
var _actor: Node3D
var _player: AnimationPlayer
var _prey: Node3D
var _out: String
var _focus: Vector3
var _offset: Vector3
var _stride: float
var _every: int = 1
var _cycles: int = 1
var _steps: BossSteps = BossSteps.new()


func _ready() -> void:
	var takes: PackedStringArray
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--takes="):
			takes = argument.trim_prefix("--takes=").split(",")
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		if argument.begins_with("--cycles="):
			_cycles = maxi(1, argument.trim_prefix("--cycles=").to_int())
		if argument.begins_with("--every="):
			_every = maxi(1, argument.trim_prefix("--every=").to_int())

	_studio()
	seed(5283)
	await get_tree().process_frame
	for take in takes:
		await _record(take)
	get_tree().quit()


func _record(take: String) -> void:
	var parts: PackedStringArray = take.split(":")
	var role: String = parts[0]
	var clip: StringName = parts[1]
	var folder: String = _out.path_join(take.replace(":", "_"))
	var count: int
	var height: float
	var angle: float = deg_to_rad(float(parts[2]))
	var distance: float
	var focus: float
	var is_mob: bool = role in MOBS

	DirAccess.make_dir_recursive_absolute(folder)
	_stride = 0.0
	_steps.restart()
	height = _spawn(role)
	for crystal: Node3D in _actor.find_children("*", "KarmaCrystal", true, false):
		crystal.visible = false
	distance = float(parts[3]) if parts.size() > 3 else height * 2.09
	focus = float(parts[4]) if parts.size() > 4 else height * 0.49
	_focus = Vector3.UP * focus
	_offset = Vector3(sin(angle) * distance, 1.6, cos(angle) * distance)
	_point()
	# Simulate cape and plume before the first photographed stride.
	for frame in 72 if role in ["daggers", "sword"] else 24:
		RenderingServer.render_loop_enabled = frame >= 60
		await get_tree().process_frame

	count = _start_move(clip) if is_mob else _play(clip, role)
	# Start from the actual guard. Give the spring bones a full gait cycle
	# to settle before the first photo instead of snapping from Idle.
	if role in ["daggers", "sword"]:
		for frame in range(-count if _stride > 0.0 else -36, 0):
			_player.seek(
				(count + frame) * STEP * _player.speed_scale if _stride > 0.0 else 0.0, true
			)
			_actor.position.z = _stride * frame * STEP
			_point()
			await get_tree().process_frame

	print("Take ", take, " frames ", count)
	for frame in count * (_cycles if _stride > 0.0 else 1):
		if is_mob:
			var creature: Creature = _actor as Creature
			if creature._artist.current() != clip:
				break
			creature._artist.act(STEP)
		else:
			_player.seek((frame % count) * STEP * _player.speed_scale, true)
			_advance(clip, frame * STEP)
		_point()
		RenderingServer.render_loop_enabled = frame % _every == 0
		if RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
			var picture: Image = get_viewport().get_texture().get_image()
			picture.save_jpg(folder.path_join("%04d.jpg" % frame), 0.96)
		await get_tree().process_frame

	RenderingServer.render_loop_enabled = true
	_actor.queue_free()
	if is_instance_valid(_prey):
		_prey.queue_free()
	await get_tree().process_frame


func _advance(clip: StringName, seconds: float) -> void:
	var boss: Boss = _actor as Boss
	if boss == null or clip not in boss._info["moves"]:
		_actor.position.z = _stride * seconds
		return

	var move: Dictionary = boss._info["moves"][clip]
	var body: BossBody = boss._boss_body()
	_steps.advance(boss, body, move, seconds, STEP, 10.0)
	if body._model is KnightModel:
		body.cut(BossStrike.is_cutting(move["strikes"], seconds, Boss.CUT_SPAN))


func _point() -> void:
	_lens.position = _actor.position + _offset
	_lens.look_at(_actor.position + _focus)


func _spawn(role: String) -> float:
	if role in MOBS:
		return _mob(role)
	if role in WOLVES:
		_actor = WOLVES[role].instantiate()
		add_child(_actor)
		_player = _actor.find_child("AnimationPlayer", true, false)
		return 1.59

	var boss: Boss = Boss.new(CHIEFS[role])
	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child(boss)
	boss.set_physics_process(false)
	_actor = boss
	_player = boss._boss_body()._animation_player
	if role in ["sword", "daggers"]:
		var knight: KnightModel = boss._boss_body()._model
		knight.arm(KnightArms.SWORD if role == "sword" else KnightArms.DAGGERS)
		return 2.95

	return 3.45


func _play(clip: StringName, role: String) -> int:
	var rate: float = 1.0
	var gait: bool = clip in [&"Walk", &"Run", &"Trot"]
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.active = true
	if not _player.has_animation(clip):
		push_error("Missing clip ", clip, " ", _player.get_animation_list())
		return 0
	if gait and role in ["daggers", "sword"]:
		var speeds: Vector2 = BossCatalog.of(&"boss_2")["speed"]
		_stride = speeds.x if clip == &"Walk" else speeds.y
		rate = CreatureStride.playback_speed("knight_model", clip, _stride, (_actor as Boss).size)
	if gait and role in WOLVES:
		_stride = {&"Walk": 1.4, &"Run": 7.5, &"Trot": 3.1}[clip]
	_player.speed_scale = rate
	_player.play(clip, 0.0)
	return ceili(_player.get_animation(clip).length / rate / STEP)


func _mob(role: String) -> float:
	var creature: Creature = Creature.new()
	_prey = Node3D.new()
	_prey.position = Vector3.BACK * (3.6 if role == "bandit" else 8.0)
	add_child(_prey)
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	creature.species = MOBS[role]
	creature.is_archer = role == "archer"
	if role == "bow" or role == "staff":
		creature.tactics = ArmorTactics.of_role("archer" if role == "bow" else "mage")
	_actor = creature
	add_child(creature)
	creature.set_physics_process(false)
	creature._mood = Creature.Mood.HUNT
	_player = creature._body._animation_player
	return maxf(creature._body.height(), 1.5)


func _start_move(clip: StringName) -> int:
	var artist: CreatureArtist = (_actor as Creature)._artist
	if not artist._moves.has(clip):
		push_error("Missing move ", clip, " ", artist._moves.keys())
		return 0
	(_actor as Creature)._random.seed = 5283
	artist.longest = 1
	artist._begin(clip)
	artist._hold_at = INF
	return ceili((artist._end() - artist._clock) / artist._pace / STEP)


func _studio() -> void:
	var environment: Environment = Environment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("9db8d1")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cfddff")
	environment.ambient_light_energy = 0.58
	_lens.environment = environment
	_lens.fov = 34.0
	add_child(_lens)
	sun.light_color = Color("ffedd9")
	sun.light_energy = 1.75
	sun.rotation_degrees = Vector3(-49, -38, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 22.0
	add_child(sun)
	rim.light_color = Color("b3daff")
	rim.light_energy = 1.45
	rim.rotation_degrees = Vector3(-19, 146, 0)
	add_child(rim)
	_tile(Vector3.BACK * 20.0, Vector2(90, 90), Color("697481"))
	for index in range(-24, 90):
		_tile(Vector3(0, 0.002, index * 0.5), Vector2(22, 0.013), Color("9ca8b8"))


func _tile(place: Vector3, size: Vector2, color: Color) -> void:
	var piece: MeshInstance3D = MeshInstance3D.new()
	var surface: PlaneMesh = PlaneMesh.new()
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = color
	surface.size = size
	surface.material = paint
	piece.mesh = surface
	piece.position = place
	add_child(piece)
