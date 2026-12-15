extends Node3D
## Full-charge fireball burst on flat ground, for recording with the movie writer: the player
## charges a full fireball and throws it at a point TARGET_DISTANCE ahead; a ground ring and four
## striped posts mark the 9 m diameter the owner asked for (RULER_RADIUS), with a few crates and
## one creature for scale. Prints "BURST frame=N" on impact so a frame sheet can be cut around it.
## Arguments (after --): [--view=player|side] (player: the game's follow camera behind the
## player; side: a fixed camera looking across the throw line) [--after=seconds] (how long to keep
## recording after the burst) [--distance=metres] (target distance, default TARGET_DISTANCE: a close
## burst shows the fire fading near the camera) [--charge=seconds] (how long the charge is held,
## default a full charge) [--prey=species:count] (creatures standing at the target instead of the
## scale boar, e.g. boar:3; the throw aims at the first one, wherever it walks) [--tough=factor]
## (multiplies the prey's health so the real damage shows instead of stopping at a kill; test only).
## Prints "HIT <species> #<n> at=<m> damage=<hp> left=<hp>" for every blow on a prey, "DIED" when one
## dies and "NO_BURST" if the ball never explodes. [--camera-distance=metres] (side camera this far
## from the target, level with the ball's middle; 3 puts it inside a full-charge ball)
## [--bench=frames] (measures the viewport's GPU and CPU render time for that many frames from the
## throw, prints "BENCH gpu_ms ... cpu_ms ..." and quits; run without the movie writer).
## [--ruler] (the 9 m ground ring and striped posts; off by default so the beauty shots show only
## the game) [--scale-bar] (a 9 m bar of 1 m red and white bands across the target at ground level,
## drawn over everything, for proving the ball's size).
## [--spell=fireball|explosion|cleave] (which of the player's spells is cast; default the fireball.
## The explosion lands where the game puts it, FULL_CAST_DISTANCE ahead at full charge, and the prey
## follow its aim while it charges; the cleave cuts straight ahead at chest height, so use a tall
## prey like goblin). Prints "BURST" when the explosion blasts or the cleave slashes too.
## Record: --write-movie out.avi --fixed-fps 60 --audio-driver Dummy --resolution 1280x720

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TARGET_DISTANCE: float = 12.0
const SPELL_NODES: Dictionary[String, String] = {
	"fireball": "FireballSpell", "explosion": "ExplosionSpell", "cleave": "CleaveSpell"
}
const SPELL_SIGNALS: Dictionary[String, StringName] = {
	"fireball": &"exploded", "explosion": &"blasted", "cleave": &"slashed"
}
const SPELL_FULL_SECONDS: Dictionary[String, float] = {
	"fireball": FireballSpell.FULL_CHARGE_SECONDS,
	"explosion": ExplosionSpell.FULL_CHARGE_SECONDS,
	"cleave": CleaveSpell.FULL_CHARGE_SECONDS,
}
## Owner's request: the full-charge ball is 9 m across.
const RULER_RADIUS: float = 4.5
const RULER_BAND_METERS: float = 1.0
const RULER_POST_HEIGHT: float = 9.0
const SETTLE_SECONDS: float = 0.6
const EXTRA_CHARGE_SECONDS: float = 0.2
const DEFAULT_AFTER_SECONDS: float = 4.5
const CAMERA_PITCH_DEGREES: float = -8.0
const SIDE_CAMERA_POSITION: Vector3 = Vector3(20.0, 4.0, -7.0)
const SIDE_CAMERA_LOOK: Vector3 = Vector3(0.0, 3.0, -8.0)
const SIDE_CAMERA_FOV: float = 60.0
## Height of the --camera-distance camera and of the point it looks at: the full ball's middle.
const BENCH_CAMERA_HEIGHT: float = 2.5
## Outside the 8 m damage radius, so it stays standing for scale.
const CREATURE_POSITION: Vector3 = Vector3(9.0, 0.0, -19.0)
const PREY_SPACING: float = 1.6
const PREY_AIM_HEIGHT: float = 0.6
## Ends the recording if the ball never bursts.
const NO_BURST_SECONDS: float = 8.0
const CRATE_POSITIONS: Array[Vector3] = [
	Vector3(-3.0, 0.5, -6.0), Vector3(-6.5, 0.5, -13.0), Vector3(3.5, 0.5, -18.0)
]

var _arguments: Dictionary[String, String] = {}
var _player: PlayerController
var _spell: Node3D
var _target: Vector3 = Vector3(0.0, 0.0, -TARGET_DISTANCE)
var _prey: Array[Creature] = []
var _last_health_by_prey: Dictionary[int, float] = {}
var _bench_frames_left: int = 0
var _gpu_milliseconds: PackedFloat32Array = []
var _cpu_milliseconds: PackedFloat32Array = []


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	_target = Vector3(0.0, 0.0, -_arguments.get("--distance", str(TARGET_DISTANCE)).to_float())
	_build_world()

	if _arguments.has("--ruler"):
		_build_ruler()

	if _arguments.has("--scale-bar"):
		_build_scale_bar()
	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	_spell = _player.get_node(SPELL_NODES[_arguments.get("--spell", "fireball")])
	# Runs after the player, which re-aims the spells at the screen centre every physics frame.
	process_physics_priority = 100
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	if _spell is ExplosionSpell:
		_follow_explosion_aim()
	elif _spell != null:
		_spell.aim_at(_aim_point())


func _aim_point() -> Vector3:
	var alive: Array = _prey.filter(is_instance_valid)

	if alive.is_empty() or alive[0].vitals.is_dead():
		return _target

	return alive[0].global_position + Vector3.UP * PREY_AIM_HEIGHT


func _run() -> void:
	var yaw_node: Node3D = _player.get_node("CameraYaw")

	yaw_node.rotation.y = 0.0
	_player.get_node("CharacterModel").rotation.y = PI
	_player.get_node("CameraYaw/CameraPitch").rotation.x = deg_to_rad(CAMERA_PITCH_DEGREES)
	_place_camera()
	await get_tree().create_timer(SETTLE_SECONDS).timeout

	_spell.connect(SPELL_SIGNALS[_arguments.get("--spell", "fireball")], _on_exploded, CONNECT_ONE_SHOT)
	_spell.begin_charge()
	await get_tree().create_timer(_charge_seconds()).timeout

	_spell.release()
	_bench_frames_left = _arguments.get("--bench", "0").to_int()
	await get_tree().create_timer(NO_BURST_SECONDS).timeout

	print("NO_BURST")
	get_tree().quit()


## While the explosion charges, the prey stand where it will land (it moves until the aim locks).
func _follow_explosion_aim() -> void:
	var landing: Vector3 = _spell.target_now()

	if not _spell.is_charging:
		return

	for index in _prey.size():
		var side: float = (index - (_prey.size() - 1) * 0.5) * PREY_SPACING

		_prey[index].global_position = landing + Vector3.RIGHT * side


func _charge_seconds() -> float:
	var full: float = SPELL_FULL_SECONDS[_arguments.get("--spell", "fireball")] + EXTRA_CHARGE_SECONDS

	return _arguments.get("--charge", str(full)).to_float()


func _process(_delta: float) -> void:
	var viewport: RID = get_viewport().get_viewport_rid()

	if _bench_frames_left <= 0:
		return

	_gpu_milliseconds.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	_cpu_milliseconds.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
	_bench_frames_left -= 1

	if _bench_frames_left == 0:
		print("BENCH gpu_ms ", _summary(_gpu_milliseconds), " cpu_ms ", _summary(_cpu_milliseconds))
		get_tree().quit()


## "mean=.. p50=.. p95=.. max=.." of the samples, in milliseconds.
static func _summary(samples: PackedFloat32Array) -> String:
	var sorted: PackedFloat32Array = samples.duplicate()
	var total: float = 0.0

	sorted.sort()

	for sample in sorted:
		total += sample

	return "mean=%.3f p50=%.3f p95=%.3f max=%.3f" % [
		total / sorted.size(), sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)],
		sorted[-1]
	]


func _on_exploded(impact: Impact) -> void:
	# Read from the script, not called: the bench also runs this scene on main's fireball.
	var sphere_share: float = (Fireball as Script).get_script_constant_map().get(
		"SPHERE_RADIUS_SHARE", 0.0
	)

	print(
		"BURST frame=", Engine.get_process_frames(), " at=", impact.origin,
		" damage_radius=", impact.radius, " sphere_diameter=", impact.radius * sphere_share * 2.0
	)

	if _arguments.has("--bench"):
		return

	await get_tree().create_timer(_arguments.get("--after", str(DEFAULT_AFTER_SECONDS)).to_float()).timeout

	get_tree().quit()


func _place_camera() -> void:
	var side: Camera3D

	if _arguments.get("--view", "player") == "player":
		_player.make_camera_current()

		return

	side = Camera3D.new()
	side.fov = SIDE_CAMERA_FOV
	add_child(side)

	if _arguments.has("--camera-distance"):
		side.look_at_from_position(
			_target + Vector3(_arguments["--camera-distance"].to_float(), BENCH_CAMERA_HEIGHT, 0.0),
			_target + Vector3.UP * BENCH_CAMERA_HEIGHT
		)
	else:
		side.look_at_from_position(SIDE_CAMERA_POSITION, SIDE_CAMERA_LOOK)

	side.make_current()


func _build_world() -> void:
	var environment: WorldEnvironment = WorldEnvironment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var ground: MeshInstance3D = MeshInstance3D.new()
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	var creature: Creature = Creature.new()

	environment.environment = _make_environment()
	add_child(environment)
	sun.rotation = Vector3(-0.698, 0.6, 0.0)
	sun.light_color = Color(1.0, 0.902, 0.769)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	ground_mesh.size = Vector2(480.0, 480.0)
	ground_mesh.material = _flat_material(Color(0.42, 0.5, 0.3), false)
	ground.mesh = ground_mesh
	add_child(ground)
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.collision_layer = Destruction.WORLD_LAYER
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	CRATE_POSITIONS.map(_add_crate)

	if _arguments.has("--prey"):
		_add_prey()

		return

	creature.species = Creature.Species.BOAR
	creature.position = CREATURE_POSITION
	add_child(creature)


func _add_prey() -> void:
	var parts: PackedStringArray = _arguments["--prey"].split(":")
	var species: Creature.Species = Creature.Species[parts[0].to_upper()]
	var count: int = parts[1].to_int() if parts.size() > 1 else 1

	for index in count:
		var creature: Creature = Creature.new()
		var side: float = (index - (count - 1) * 0.5) * PREY_SPACING

		creature.species = species
		creature.position = _target + Vector3.RIGHT * side
		add_child(creature)
		creature.vitals.scale_maximums(_arguments.get("--tough", "1").to_float())
		creature.vitals.refill()
		_last_health_by_prey[index] = creature.vitals.value(Vitals.Pool.HEALTH)
		creature.vitals.changed.connect(_on_prey_changed.bind(creature, index))
		creature.died.connect(_on_prey_died.bind(index))
		_prey.append(creature)


func _on_prey_changed(creature: Creature, index: int) -> void:
	var left: float = creature.vitals.value(Vitals.Pool.HEALTH)
	var damage: float = _last_health_by_prey.get(index, left) - left

	_last_health_by_prey[index] = left

	if damage <= 0.0:
		return

	print(
		"HIT ", Creature.Species.keys()[creature.species].to_lower(), " #", index,
		" at=", snappedf(creature.global_position.distance_to(_player.global_position), 0.1),
		" damage=", snappedf(damage, 0.1), " left=", snappedf(left, 0.1),
		" frame=", Engine.get_process_frames()
	)


func _on_prey_died(creature: Creature, index: int) -> void:
	print("DIED #", index, " frame=", Engine.get_process_frames(), " at=", creature.global_position)


func _make_environment() -> Environment:
	var environment: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()

	sky_material.sky_top_color = Color(0.361, 0.561, 0.82)
	sky_material.sky_horizon_color = Color(0.843, 0.933, 0.961)
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Tone map and glow as in the game's world (features/wilds/wilds.tscn).
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.95
	environment.tonemap_white = 1.4
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.05
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_hdr_threshold = 1.0
	environment.fog_enabled = true
	environment.fog_density = 0.002

	return environment


func _add_crate(at: Vector3) -> Vector3:
	var crate: MeshInstance3D = MeshInstance3D.new()

	crate.mesh = BoxMesh.new()
	crate.material_override = _flat_material(Color(0.55, 0.38, 0.22), false)
	crate.position = at
	add_child(crate)

	return at


## A flat yellow ring of RULER_RADIUS on the ground around the target and four striped posts on it
## (1 m bands): from any camera two posts sit at the ball's left and right edges.
func _build_ruler() -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()

	torus.inner_radius = RULER_RADIUS - 0.08
	torus.outer_radius = RULER_RADIUS + 0.08
	torus.rings = 96
	ring.mesh = torus
	ring.material_override = _flat_material(Color(1.0, 0.9, 0.1), true)
	ring.position = _target + Vector3.UP * 0.03
	ring.scale = Vector3(1.0, 0.2, 1.0)
	add_child(ring)

	for angle: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		_add_post(_target + Vector3(cos(angle), 0.0, sin(angle)) * RULER_RADIUS)


## RULER_RADIUS * 2 m of 1 m bands along the side camera's horizontal (z), through the target.
func _build_scale_bar() -> void:
	var bands: int = int(RULER_RADIUS * 2.0 / RULER_BAND_METERS)

	for band in bands:
		var segment: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		var material: StandardMaterial3D = _flat_material(
			Color(1.0, 0.1, 0.1) if band % 2 == 0 else Color.WHITE, true
		)

		material.no_depth_test = true
		material.render_priority = 10
		box.size = Vector3(0.15, 0.15, RULER_BAND_METERS)
		segment.mesh = box
		segment.material_override = material
		segment.position = _target + Vector3(
			0.0, 0.1, -RULER_RADIUS + (band + 0.5) * RULER_BAND_METERS
		)
		add_child(segment)


func _add_post(at: Vector3) -> void:
	var bands: int = int(RULER_POST_HEIGHT / RULER_BAND_METERS)

	for band in bands:
		var segment: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		var color: Color = Color.WHITE if band % 2 == 0 else Color(0.1, 0.1, 0.1)

		box.size = Vector3(0.12, RULER_BAND_METERS, 0.12)
		segment.mesh = box
		segment.material_override = _flat_material(color, true)
		segment.position = at + Vector3.UP * (band + 0.5) * RULER_BAND_METERS
		add_child(segment)


func _flat_material(color: Color, is_unshaded: bool) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.albedo_color = color
	material.roughness = 1.0

	if is_unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	return material
