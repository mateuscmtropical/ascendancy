class_name DashTrail
extends Node3D
## What the hero's dash leaves in the air: a low wave where he kicked off, three bodies of light in
## the poses he went through (the trick of Devil May Cry; not from behind, where they would hide
## him: in Genshin the stride itself is all there is to see), threads of cut air along the way and
## the dust of the kick and of the stop. Drawing only, everything made once and asleep out of the
## dash.

const AIR_SHADER: Shader = preload("res://art/shaders/dash_air.gdshader")
const BURST_SHADER: Shader = preload("res://art/shaders/dash_burst.gdshader")
## Seconds of the dash at which each body stays behind.
const ECHO_SECONDS: Array[float] = [0.105, 0.15, 0.21]
const THREADS: int = 40
## A thread every this many metres of the way.
const THREAD_EVERY: float = 0.17
const THREAD_LENGTH: Vector2 = Vector2(1.3, 3.0)
const THREAD_SECONDS: Vector2 = Vector2(0.2, 0.36)
const THREAD_WIDTH: Vector2 = Vector2(0.008, 0.022)
const THREAD_LIGHT: Vector2 = Vector2(0.18, 0.5)
## Around him: how far from the line of the dash (m), and how high its middle.
const THREAD_AROUND: Vector2 = Vector2(0.3, 0.78)
## Never nearer than this (m) to his sides: the back of the hero stays clean.
const THREAD_ASIDE: float = 0.42
const THREAD_HEIGHT: float = 0.85
const LEAST_HEIGHT: float = 0.06
const BURST_SECONDS: float = 0.26
const BURST_SIZE: float = 2.6
const BURST_HEIGHT: float = 0.07
const KICK_PUFFS: int = 16
const STOP_PUFFS: int = 12
## Pale, thin and wide: the dust of a fall glows brown by itself, and in a dark hall it was a ball.
const DUST_TINT: Color = Color(0.62, 0.66, 0.74)
const DUST_ALPHA: float = 0.28
const DUST_WIDE: Vector3 = Vector3(0.4, 0.04, 0.4)
const WAY_BOX: Vector3 = Vector3(20.0, 6.0, 20.0)

var _model: CharacterModel
var _way: Vector3 = Vector3.FORWARD
var _elapsed: float = INF
var _clock: float = 0.0
var _echoes: Array[DashEcho] = []
var _left: int = 0
var _air: MultiMesh = MultiMesh.new()
var _air_paint: ShaderMaterial = ShaderMaterial.new()
var _next_thread: int = 0
var _last_at: Vector3 = Vector3.ZERO
var _last_thread_ends: float = 0.0
var _burst: MeshInstance3D = MeshInstance3D.new()
var _burst_age: float = 1.0
var _kick: CPUParticles3D
var _stop: CPUParticles3D
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(model: CharacterModel) -> void:
	_model = model
	name = &"DashTrail"
	top_level = true


func _ready() -> void:
	for index in ECHO_SECONDS.size():
		_echoes.append(DashEcho.new())
		add_child(_echoes[index])

	_build_air()
	_build_burst()
	_kick = _dust(KICK_PUFFS)
	_stop = _dust(STOP_PUFFS)
	set_process(false)


## He threw himself way (flat, one metre long) from at.
func begin(way: Vector3, at: Vector3) -> void:
	_way = way
	_elapsed = 0.0
	_left = 0
	_last_at = at
	set_process(true)


## Each step of the dash; seconds since it began. A wall can send him aside: only what he goes along
## the way he threw himself is a length of threads, and they are laid where he is.
func follow(seconds: float, at: Vector3) -> void:
	var gone: float = minf((at - _last_at).dot(_way), THREAD_EVERY * THREADS)

	_elapsed = seconds

	if _left == 0 and seconds >= ECHO_SECONDS[0]:
		_kick_off(at)

	while _left < _echoes.size() and seconds >= ECHO_SECONDS[_left]:
		_echoes[_left].take(_model.skeleton(), _way)
		_left += 1

	while _left > 0 and gone >= THREAD_EVERY:
		gone -= THREAD_EVERY
		_last_at = at - _way * gone
		_draw_thread(_last_at)


## The foot that stops him scrapes the floor at at.
func brake(at: Vector3) -> void:
	_puff(_stop, at + _way * 0.4, _way + Vector3.UP * 0.5)


func _process(delta: float) -> void:
	var is_seen: bool = false

	_clock += delta
	_air_paint.set_shader_parameter(&"now", _clock)
	_air_paint.set_shader_parameter(&"hero", _middle_of_him())

	for echo in _echoes:
		is_seen = echo.fade(delta) or is_seen

	if _burst.visible:
		_burst_age += delta / BURST_SECONDS
		_burst.visible = _burst_age < 1.0
		_burst.set_instance_shader_parameter(&"age", minf(_burst_age, 1.0))

	if not is_seen and _clock > _last_thread_ends and _left == _echoes.size():
		set_process(false)


## The hips in the world, now: an anchor on them is a frame late, 40 cm at the start of the dash.
func _middle_of_him() -> Vector3:
	var skeleton: Skeleton3D = _model.skeleton()

	return skeleton.to_global(
		skeleton.get_bone_global_pose(skeleton.find_bone(Footwork.HIPS[0])).origin
	)


func _kick_off(at: Vector3) -> void:
	_burst.global_transform = Transform3D(
		Basis.looking_at(_way), at + Vector3.UP * BURST_HEIGHT - _way * 0.3
	)
	_burst_age = 0.0
	_burst.visible = true
	_puff(_kick, at - _way * 0.5, Vector3.UP * 0.45 - _way)


func _puff(dust: CPUParticles3D, at: Vector3, way: Vector3) -> void:
	dust.global_position = at + Vector3.UP * 0.1
	dust.direction = way.normalized()
	dust.restart()


func _draw_thread(at: Vector3) -> void:
	var turn: float = _dice.randf() * TAU
	var around: float = lerpf(THREAD_AROUND.x, THREAD_AROUND.y, sqrt(_dice.randf()))
	var length: float = _dice.randf_range(THREAD_LENGTH.x, THREAD_LENGTH.y)
	var seconds: float = _dice.randf_range(THREAD_SECONDS.x, THREAD_SECONDS.y)
	var beside: float = cos(turn) * around * 0.8
	var side: Vector3 = (
		_way.cross(Vector3.UP) * (signf(beside) * THREAD_ASIDE + beside * (1.0 - THREAD_ASIDE))
	)
	var height: float = maxf(THREAD_HEIGHT + sin(turn) * around, LEAST_HEIGHT)
	var lies: Basis = Basis.looking_at(-_way) * Basis.from_scale(Vector3(1.0, 1.0, length))

	_air.set_instance_transform(
		_next_thread, Transform3D(lies, at + side + Vector3.UP * height - _way * length * 0.35)
	)
	_air.set_instance_custom_data(
		_next_thread,
		Color(
			_clock,
			seconds,
			_dice.randf_range(THREAD_WIDTH.x, THREAD_WIDTH.y),
			_dice.randf_range(THREAD_LIGHT.x, THREAD_LIGHT.y)
		)
	)
	_air.custom_aabb = AABB(at - WAY_BOX * 0.5, WAY_BOX)
	_next_thread = (_next_thread + 1) % THREADS
	_last_thread_ends = maxf(_last_thread_ends, _clock + seconds)


func _build_air() -> void:
	var strip: QuadMesh = QuadMesh.new()
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()

	strip.size = Vector2(2.0, 1.0)
	# lying along z; the shader opens it toward the camera
	strip.orientation = PlaneMesh.FACE_Y
	_air_paint.shader = AIR_SHADER
	strip.material = _air_paint
	_air.transform_format = MultiMesh.TRANSFORM_3D
	_air.use_custom_data = true
	_air.mesh = strip
	_air.instance_count = THREADS

	for index in THREADS:
		_air.set_instance_transform(index, Transform3D.IDENTITY)
		_air.set_instance_custom_data(index, Color(0.0, 0.0, 0.0, 0.0))

	shown.multimesh = _air
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


func _build_burst() -> void:
	var sheet: QuadMesh = QuadMesh.new()
	var paint: ShaderMaterial = ShaderMaterial.new()

	sheet.size = Vector2.ONE * BURST_SIZE
	sheet.orientation = PlaneMesh.FACE_Y
	paint.shader = BURST_SHADER
	sheet.material = paint
	_burst.mesh = sheet
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst.visible = false
	add_child(_burst)


func _dust(puffs: int) -> CPUParticles3D:
	var dust: CPUParticles3D = StepDust._burst()
	var look: StandardMaterial3D = FallDust.look().duplicate()

	dust.amount = puffs
	dust.spread = 48.0
	look.albedo_color = DUST_TINT
	look.emission_enabled = false
	dust.material_override = look
	dust.color = Color(1.0, 1.0, 1.0, DUST_ALPHA)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = DUST_WIDE
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.1
	dust.initial_velocity_min *= 1.4
	dust.initial_velocity_max *= 2.2
	add_child(dust)

	return dust
