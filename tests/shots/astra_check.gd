extends Node3D
## Exercise the controller on level ground and a 20 degree ramp with the game camera.
## Pass --bench after -- for real frame intervals, without movie capture or fixed FPS.

const STAGE: PackedScene = preload("res://tests/shots/creature_fight.tscn")
const ARMOUR: Array[StringName] = [
	&"elmo_cavaleiro", &"peitoral_cavaleiro", &"manoplas_cavaleiro", &"grevas_cavaleiro"
]

var _player: PlayerController
var _model: CharacterModel
var _elapsed: float = 0.0
var _frames: Array[int] = []
var _gpu: Array[float] = []
var _last: int = 0
var _peak: int = 0


func _ready() -> void:
	DisplayServer.window_set_position(Vector2i(-20000, -20000))
	var stage: Node3D = STAGE.instantiate()
	stage.set_script(null)
	add_child(stage)
	_player = stage.get_node("Player")
	_model = _player.get_node("CharacterModel")
	_player.make_camera_current()
	var sun: DirectionalLight3D = stage.get_node("Sun")
	var world: WorldEnvironment = stage.get_node("WorldEnvironment")
	# Match the hub on the test floor.
	world.environment.ssao_radius = 1.2
	world.environment.ssao_intensity = 2.0
	world.environment.ssao_light_affect = 0.15
	sun.shadow_blur = 0.8
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_fade_start = 0.85
	var floor_mesh: MeshInstance3D = stage.get_node("Ground")
	var paving: StandardMaterial3D = preload("res://art/materials/haven_paving.tres").duplicate()
	paving.albedo_color = Color(0.29, 0.34, 0.41)
	floor_mesh.material_override = paving
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.12, 0.18, 0.26)
	world.environment.fog_light_color = Color(0.22, 0.31, 0.45)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.81, 0.88, 1.0)
	world.environment.ambient_light_energy = 0.53
	(_player.get_node("BlowFeel") as BlowFeel).blow_felt.connect(_contact)
	_run.call_deferred(stage)


func _process(delta: float) -> void:
	_elapsed += delta


func _run(stage: Node3D) -> void:
	_bones("base")
	await _wait(0.55)
	var inventory: Inventory = _player.get_node("Inventory")
	for item in ARMOUR:
		inventory.add_item(item, 1)
		inventory.equip(item, ItemCatalog.slot_of(item))
	await _wait(0.5)
	_bones("armour")
	if OS.get_cmdline_user_args().has("--bench"):
		for frame in 90:
			await RenderingServer.frame_post_draw
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		RenderingServer.frame_post_draw.connect(_measure)
	_elapsed = 0.0
	_note("walk")
	Input.action_press(&"walk")
	Input.action_press(&"move_forward")
	await _wait(1.0)
	Input.action_release(&"walk")
	await _wait(1.0)
	_note("run")
	Input.action_press(&"sprint")
	await _wait(0.8)
	Input.action_press(&"move_right")
	await _wait(0.45)
	_note("turn")
	Input.action_release(&"move_right")
	Input.action_release(&"sprint")
	_tap(&"jump")
	await _wait(0.72)
	Input.action_release(&"move_forward")
	await _wait(0.55)
	_note("land")
	var origin: Vector3 = _player.global_position
	var yaw: Node3D = _player.get_node("CameraYaw")
	yaw.rotation.y = deg_to_rad(65)
	for path in [^"Floor", ^"Ground"]:
		var surface: Node3D = stage.get_node(path)
		surface.position = Vector3(origin.x, 0, origin.z)
		surface.rotation.x = deg_to_rad(20.0)
	await _wait(0.85)
	_note("slope")
	for path in [^"Floor", ^"Ground"]:
		(stage.get_node(path) as Node3D).rotation.x = 0
	await _wait(0.3)
	yaw.rotation.y = deg_to_rad(32)
	_tap(&"toggle_weapon")
	await _wait(0.85)
	_note("draw")
	for species in [Creature.Species.SLIME, Creature.Species.GOBLIN]:
		var foe: Creature = Creature.new()
		foe.species = species
		foe.prey = _player
		foe.group = [foe]
		foe.ground = func(_x: float, _z: float) -> float: return 0.0
		foe.position = _player.global_position + Vector3(0.42, 0.0, -1.75)
		add_child(foe)
		await _wait(0.12)
		for i in 4:
			_tap(&"attack_punch")
			await _wait(0.34)
		if is_instance_valid(foe):
			foe.queue_free()
		await _wait(0.45)
	_tap(&"dodge")
	await _wait(0.8)
	yaw.rotation.y = 0
	_note("rain")
	var rain: RainFall = RainFall.new()
	add_child(rain)
	rain.fall(1.0)
	await _wait(1.1)
	rain.fall(0.0)
	_note("rocks")
	var debris: BlastDebris = BlastDebris.new()
	add_child(debris)
	debris.global_position = _player.global_position + Vector3(0.0, 0.0, -8.0)
	debris.play(6.0, 1.0)
	await _wait(1.8)
	_finish()


func _tap(action: StringName) -> void:
	for down in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _contact(seconds: float, metres: float) -> void:
	print("ASTRA contact ", _elapsed, " hold ", seconds, " camera ", metres)


func _note(label: String) -> void:
	var lean: RunLean = _model.skeleton().get_node("RunLean")
	print("ASTRA ", label, " ", _elapsed, " position ", _player.position, " lean ", lean.lean)


func _bones(label: String) -> void:
	var skeleton: Skeleton3D = _model.skeleton()
	var names: PackedStringArray = []
	for i in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(i))
	print("BONES ", label, " ", ", ".join(names))


func _measure() -> void:
	var now: int = Time.get_ticks_usec()
	if _last > 0:
		_frames.append(now - _last)
		_gpu.append(
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		)
	_last = now
	_peak = maxi(
		_peak, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	)


func _finish() -> void:
	if not _frames.is_empty():
		RenderingServer.frame_post_draw.disconnect(_measure)
		_frames.sort()
		_gpu.sort()
		var count: int = _frames.size()
		print(
			"ASTRA frames ",
			count,
			" fps ",
			1e6 * count / _frames.reduce(func(a: int, b: int) -> int: return a + b)
		)
		print(
			"ASTRA p99 ms ",
			_frames[ceili(count * 0.99) - 1] / 1000.0,
			" worst ms ",
			_frames.back() / 1000.0,
			" GPU median ",
			_gpu[count >> 1],
			" peak MiB ",
			_peak >> 20
		)
	get_tree().quit()
