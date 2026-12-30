extends Node3D
## What the three held blows of the sword of black fire open in every body of the game, one still of
## each: alive with it open, and dying of it. Record headed, at --fixed-fps 30, with
## -- --out=/tmp/wounds [--who=BANDIT,WOLF,boss_3] [--burns] [--taps]

const BOSSES: Array[StringName] = [
	&"floor_boss",
	&"boss_2",
	&"boss_3",
	&"mini_island",
	&"mini_east",
	&"mini_north",
	&"mini_southwest",
	&"mini_south"
]
const BLOWS: Array[BlackFireHit.Stroke] = [
	BlackFireHit.Stroke.THRUST, BlackFireHit.Stroke.CRESCENT, BlackFireHit.Stroke.SUNDER
]
## Seconds after the blow of the still of who lives and of who dies.
const LIVING: float = 0.5
const DYING: Array[float] = [0.8, 0.85, 0.8]

const DRAWN: int = 9

var _lens: Camera3D = Camera3D.new()
var _args: Dictionary[String, String] = {}
var _source: Node3D = Node3D.new()
## Where he is looked at, from his feet, and from how far.
var _aim: Vector3
var _far: float


func _ready() -> void:
	var who: PackedStringArray = []

	for text in OS.get_cmdline_user_args():
		_args[text.get_slice("=", 0)] = text.get_slice("=", 1)

	who.append_array(Creature.Species.keys())
	who.append_array(PackedStringArray(BOSSES))

	if _args.has("--who"):
		who = _args["--who"].split(",")

	add_child(_source)
	_studio()
	DirAccess.make_dir_recursive_absolute(_args["--out"])
	seed(77)

	for name_of in who:
		await _snap(await _spawn(name_of), "%s_0_inteiro" % name_of, 0.0)

		for index in BLOWS.size():
			await _strike(name_of, index, false)
			await _strike(name_of, index, true)

		if _args.has("--taps"):
			for index in EclipseBlows.CHAIN.size():
				await _tap(name_of, index)

	get_tree().quit()


func _strike(called: String, index: int, is_fatal: bool) -> void:
	var creature: Creature = await _spawn(called)
	var hit: BlackFireHit = _hit(creature, BLOWS[index])

	if is_fatal:
		if creature is Boss:
			(creature.vitals as BossVitals).lowest = 0.0

		creature.vitals.recall(Vitals.Pool.HEALTH, 1.0)
		creature._blows.wound(creature, 999999.0, hit, _source, false)
	else:
		creature._body.show_hit()
		BlackWound.open(creature, hit, EclipseBlows.CHARGED[index + 1])

		if _args.has("--burns"):
			BlackBurn.kindle(creature, _source, hit.stroke)

	await _snap(
		creature,
		"%s_%d_%s" % [called, index + 1, "morre" if is_fatal else "vive"],
		DYING[index] if is_fatal else LIVING
	)


func _tap(called: String, index: int) -> void:
	var creature: Creature = await _spawn(called)

	BlackWound.open(creature, _hit(creature, BlackFireHit.Stroke.SWING), EclipseBlows.CHAIN[index])
	await _snap(creature, "%s_toque_%d" % [called, index + 1], 0.25)


func _snap(creature: Creature, called: String, seconds: float) -> void:
	var frames: int = int(seconds * 30.0)

	# Only the last of it is drawn: the fire needs that long to be there.
	RenderingServer.render_loop_enabled = frames == 0

	for frame in frames:
		if frame == frames - DRAWN and is_instance_valid(creature) and creature.vitals.is_dead():
			_look_at(creature, 0.68)

		RenderingServer.render_loop_enabled = frame >= frames - DRAWN
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(
		_args["--out"].path_join(called + ".jpg"), 0.92
	)
	print("CASE ", called)

	if is_instance_valid(creature):
		creature.queue_free()

	await get_tree().process_frame


func _hit(creature: Creature, stroke: BlackFireHit.Stroke) -> BlackFireHit:
	var hit: BlackFireHit = BlackFireHit.new(
		Vector3(0.0, BlackFireHit.HEIGHT[stroke], 2.0 + creature.body_size().y * 0.5),
		Vector3.FORWARD,
		0.5,
		100.0,
		12.0
	)

	hit.stroke = stroke
	hit.is_spell = true
	hit.half_width = BlackFireHit.WIDTH[stroke]
	hit.roll = BlackFireHit.ROLL[stroke]

	return hit


func _spawn(called: String) -> Creature:
	var creature: Creature

	if StringName(called) in BOSSES:
		creature = Boss.new(StringName(called))
	else:
		creature = Creature.new()
		creature.species = Creature.Species.keys().find(called) as Creature.Species

	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child(creature)
	creature.set_physics_process(false)

	if creature is Boss:
		creature.rotation.y = 0.0

	for crystal: Node3D in creature.find_children("*", "KarmaCrystal", true, false):
		crystal.visible = false

	RenderingServer.render_loop_enabled = false

	# Who burrows comes out of the ground when he is hit.
	creature._stun = 9.0

	for frame in 14:
		creature._body.follow(1.0 / 30.0, 1.0, 0.0, 1.0)
		await get_tree().process_frame

	_stand(creature)
	await get_tree().process_frame
	_frame(creature)

	return creature


## As he is in a fight: off his seat.
func _stand(creature: Creature) -> void:
	var player: AnimationPlayer = creature._body._animation_player

	if creature is Boss and player != null and player.has_animation(&"Idle"):
		player.play(&"Idle")
		player.advance(0.42)


## All of him in the picture: his capsule and what is seen of him near it.
func _frame(creature: Creature) -> void:
	var size: Vector2 = creature.body_size()
	var tall: float = maxf(size.y, size.x * 2.0)
	var middle: Vector3 = BlackFireHit._middle(creature)
	var room: AABB = AABB(middle, Vector3.ZERO).grow(tall * 0.8)
	var seen: AABB = AABB(middle, Vector3.ZERO).grow(tall * 0.42)

	for part: MeshInstance3D in creature._body.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree() and part.mesh != null and part != creature._body._bar:
			if not (part is PowerWisps or part is BladeTrail):
				var box: AABB = part.global_transform * part.get_aabb()

				if room.intersects(box):
					seen = seen.merge(room.intersection(box))

	_far = clampf(seen.size.length() * 1.3, 2.2, 40.0)
	_aim = seen.get_center() - creature._body.global_position
	_look_at(creature)


func _look_at(creature: Creature, share: float = 1.0) -> void:
	var middle: Vector3 = (
		creature._body.global_position + _aim * Vector3(1, minf(share * share, 1), 1)
	)

	_lens.position = middle + Vector3(sin(0.5), 0.24, cos(0.5)).normalized() * _far / share
	_lens.look_at(middle)


func _studio() -> void:
	var environment: Environment = Environment.new()

	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("aebccb")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dbe4ff")
	environment.ambient_light_energy = 0.6
	environment.glow_enabled = true
	_lens.environment = environment
	_lens.fov = 30.0
	add_child(_lens)
	_lens.make_current()

	for lamp: Array in [[Vector3(-46, 42, 0), 1.7], [Vector3(-20, 215, 0), 1.1]]:
		var sun: DirectionalLight3D = DirectionalLight3D.new()

		sun.rotation_degrees = lamp[0]
		sun.light_energy = lamp[1]
		sun.shadow_enabled = lamp[1] > 1.5
		sun.directional_shadow_max_distance = 24.0
		add_child(sun)

	var piece: MeshInstance3D = MeshInstance3D.new()
	var surface: PlaneMesh = PlaneMesh.new()
	var paint: StandardMaterial3D = StandardMaterial3D.new()

	paint.albedo_color = Color("6f7a86")
	surface.size = Vector2(90, 90)
	surface.material = paint
	piece.mesh = surface
	add_child(piece)
