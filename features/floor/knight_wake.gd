class_name KnightWake
extends Node3D
## What the forsworn knight's speed leaves behind (owner, 2026-12-28: he is not dynamic and lacks
## effects that catch the eye): the dust of his soles while he runs, where he leaves the ground and
## where he comes down; in the slam of the rush the two cuts burn crossed on the floor, sparks of
## his power leap out of them and their light flares on what is around. The four blows of the
## daggers that leave the ground have each their own mark (KnightMark). Read off the clip he plays,
## so a stop of the blow stops it too. Drawing only. Numbers of Claude, the owner chose none.

## A foot came down on the run.
signal trod
## He throws himself off the ground.
signal leapt

const RUSH: StringName = &"forsworn_rush"
const RUN: StringName = &"Run"
## Seconds of the rush: he leaves the ground, lands into the sweep, leaps, slams.
const LEAVES: float = 6.0 / 30.0
const LANDS: float = 16.0 / 30.0
const LEAPS: float = 29.5 / 30.0
const SLAMS: float = 41.0 / 30.0
## The dust of each, in metres (KnightDust), and which way it is thrown: 1 before him, -1 behind.
const PUFFS: Dictionary[float, Vector2] = {
	LEAVES: Vector2(1.2, -1.0), LANDS: Vector2(1.1, 1.0), LEAPS: Vector2(1.4, -1.0)
}
const SLAM_PUFF: float = 2.0
## The blows of the daggers in which he leaves the ground, by the seconds of the clip: the dust of
## each moment, when he throws himself, when the points draw a line, and when each mark is left.
const LEAPS_BY_BLOW: Dictionary[StringName, Dictionary] = {
	&"falling_scissors":
	{
		"puffs": {0.5: Vector2(1.4, -1.0)},
		"leaps": 0.5,
		"line": Vector2(0.52, 1.0),
		"slam": [1.0],
	},
	&"whirling_fangs":
	{
		"puffs": {0.65: Vector2(1.2, -1.0), 1.28: Vector2(1.3, 1.0)},
		"leaps": 0.65,
		"line": Vector2(0.65, 1.3),
		"ring": [0.85, 1.15],
	},
	&"parting_cut":
	{
		"puffs": {0.78: Vector2(1.4, 1.0), 1.1: Vector2(1.5, 1.0)},
		"leaps": 0.78,
		"line": Vector2(0.78, 1.1),
		"cross": [0.7],
	},
	&"viper_lunge":
	{
		"puffs": {0.55: Vector2(1.5, -1.0), 0.8: Vector2(1.0, 1.0)},
		"leaps": 0.55,
		"line": Vector2(0.45, 0.8),
		"lance": [0.8],
	},
}
const MARK_SECONDS: float = 0.5
## Cuts, wave and how open the cross is, of each mark (KnightMark).
const SLAM_PARTS: Vector3 = Vector3(1.0, 1.0, 0.62)
const WAVE: Vector3 = Vector3(0.0, 1.6, 0.0)
const THREAD: Vector3 = Vector3(0.8, 0.0, 0.0)
const RING_SIZE: float = 6.4
const CROSS_SIZE: float = 3.4
## The thread of the lunge, wide and long, and how far before him its middle is.
const LANCE_SIZE: Vector2 = Vector2(1.5, 5.4)
const LANCE_AHEAD: float = 2.3
const CHEST: float = 1.15
## A foot comes down at these shares of the run.
const FOOTFALLS: Array[float] = [0.03, 0.53]
const STEP_PUFF: float = 0.62
const SCAR_SIZE: float = 5.2
const SCAR_SECONDS: float = 0.75
## In front of him, where the blades cross, and above the folds of the carpet of his hall.
const SCAR_AHEAD: float = 1.25
const SCAR_HEIGHT: float = 0.13
const LIGHT_COLOR: Color = Color(0.3, 0.6, 1.0)
const LIGHT_ENERGY: float = 7.0
const LIGHT_SECONDS: float = 0.35
const SHARDS: int = 46
const SHARD_SECONDS: float = 0.6
const SHAKE: float = 200.0

var _player: AnimationPlayer
var _clip: StringName = &""
var _seconds: float = 0.0
var _light: OmniLight3D = OmniLight3D.new()
var _shards: CPUParticles3D = CPUParticles3D.new()
var _fading: Tween


func _init(player: AnimationPlayer) -> void:
	name = "KnightWake"
	_player = player


func _ready() -> void:
	_light.light_color = LIGHT_COLOR
	_light.light_energy = 0.0
	_light.omni_range = 7.0
	_light.shadow_enabled = false
	_light.top_level = true
	_light.visible = false
	add_child(_light)
	_add_shards()


## After the clip moved: what happened between the last frame and this one.
func _process(_delta: float) -> void:
	var clip: StringName = _player.current_animation
	var seconds: float = _player.current_animation_position if clip != &"" else 0.0
	var before: float = _seconds if clip == _clip else 0.0

	_clip = clip
	_seconds = seconds

	if clip == RUN:
		_tread(
			before / _player.current_animation_length, seconds / _player.current_animation_length
		)
	elif clip == RUSH:
		_rush(before, seconds)
	elif LEAPS_BY_BLOW.has(clip):
		_leap(LEAPS_BY_BLOW[clip], before, seconds)


## The blades leave a thin line in the air: he runs, or flies at the prey.
func is_streaming() -> bool:
	var line: Vector2 = LEAPS_BY_BLOW.get(_clip, {}).get("line", Vector2.ZERO)

	if _clip == RUSH:
		line = Vector2(LEAVES * 0.7, LANDS)

	return _clip == RUN or (_seconds > line.x and _seconds < line.y)


func _tread(before: float, now: float) -> void:
	for footfall in FOOTFALLS:
		if passes(footfall, before, now):
			KnightDust.raise(self, global_position - _ahead() * 0.2, STEP_PUFF, -_ahead())
			trod.emit()


func _rush(before: float, now: float) -> void:
	for moment in PUFFS:
		if passes(moment, before, now):
			KnightDust.raise(self, global_position, PUFFS[moment].x, _ahead() * PUFFS[moment].y)

	if passes(LEAVES * 0.5, before, now) or passes(LEAPS, before, now):
		leapt.emit()

	if passes(SLAMS, before, now):
		_burn(global_position + _ahead() * SCAR_AHEAD)


func _leap(blow: Dictionary, before: float, now: float) -> void:
	for moment: float in blow["puffs"]:
		if passes(moment, before, now):
			var puff: Vector2 = blow["puffs"][moment]

			KnightDust.raise(self, global_position, puff.x, _ahead() * puff.y)

	if passes(blow["leaps"], before, now):
		leapt.emit()

	for mark: String in ["slam", "ring", "cross", "lance"]:
		for moment: float in blow.get(mark, []):
			if passes(moment, before, now):
				_leave(mark)


func _leave(mark: String) -> void:
	var facing: Basis = Basis(Vector3.UP, global_rotation.y)
	var chest: Vector3 = global_position + Vector3.UP * CHEST
	var upright: Basis = facing * Basis(Vector3.RIGHT, PI * 0.5)
	var ahead: Vector3 = _ahead()

	match mark:
		"slam":
			_burn(global_position + ahead * SCAR_AHEAD)
		"ring":
			var under: Vector3 = global_position + Vector3.UP * SCAR_HEIGHT

			KnightMark.leave(
				self, Transform3D(facing, under), Vector2.ONE * RING_SIZE, MARK_SECONDS, WAVE
			)
			_flare(chest)
		"cross":
			var at: Vector3 = chest + ahead * SCAR_AHEAD

			KnightMark.leave(
				self,
				Transform3D(upright, at),
				Vector2.ONE * CROSS_SIZE,
				SCAR_SECONDS,
				Vector3(1.0, 0.0, 0.8)
			)
			_scatter(at)
		"lance":
			var through: Vector3 = chest + ahead * LANCE_AHEAD

			for turn: float in [0.0, PI * 0.5]:
				var laid: Basis = facing * Basis(Vector3.BACK, turn)

				KnightMark.leave(self, Transform3D(laid, through), LANCE_SIZE, MARK_SECONDS, THREAD)

			KnightMark.leave(
				self,
				Transform3D(upright, through),
				Vector2.ONE * CROSS_SIZE * 0.7,
				MARK_SECONDS,
				WAVE
			)
			_scatter(through)


## moment lies between before and now; a clip that came round again starts from zero.
static func passes(moment: float, before: float, now: float) -> bool:
	return before < moment and moment <= now if now >= before else moment > before or moment <= now


func _burn(spot: Vector3) -> void:
	var on_floor: Transform3D = Transform3D(
		Basis(Vector3.UP, global_rotation.y), spot + Vector3.UP * SCAR_HEIGHT
	)

	KnightMark.leave(self, on_floor, Vector2.ONE * SCAR_SIZE, SCAR_SECONDS, SLAM_PARTS)
	_scatter(spot + Vector3.UP * 0.15)
	KnightDust.raise(self, spot, SLAM_PUFF)
	Destruction.shake_cameras(spot, SHAKE, self)


## Splinters of his power out of `spot`, and its light on what is around.
func _scatter(spot: Vector3) -> void:
	_shards.global_position = spot
	_shards.restart()
	_flare(spot + Vector3.UP * 0.75)


func _flare(at: Vector3) -> void:
	_light.global_position = at
	_light.visible = true
	_light.light_energy = LIGHT_ENERGY

	if _fading != null:
		_fading.kill()

	_fading = create_tween()
	_fading.tween_property(_light, ^"light_energy", 0.0, LIGHT_SECONDS).set_ease(Tween.EASE_OUT)
	_fading.tween_callback(_light.hide)


func _ahead() -> Vector3:
	return global_basis.z.normalized()


## Splinters of his power, up and out of the cuts, each a streak along its flight.
func _add_shards() -> void:
	var streak: QuadMesh = QuadMesh.new()
	var look: StandardMaterial3D = StandardMaterial3D.new()
	var thins: Gradient = Gradient.new()
	var shrinks: Curve = Curve.new()

	streak.size = Vector2(0.03, 0.34)
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(LIGHT_COLOR.r * 3.0, LIGHT_COLOR.g * 3.0, LIGHT_COLOR.b * 3.0)
	look.albedo_texture = HitSparks.round_spot()
	thins.set_color(0, Color.WHITE)
	thins.set_color(1, Color(0.4, 0.5, 1.0, 0.0))
	shrinks.add_point(Vector2(0.0, 1.0))
	shrinks.add_point(Vector2(1.0, 0.15))
	streak.material = look
	_shards.mesh = streak
	_shards.amount = SHARDS
	_shards.lifetime = SHARD_SECONDS
	_shards.lifetime_randomness = 0.5
	_shards.one_shot = true
	_shards.explosiveness = 0.95
	_shards.emitting = false
	_shards.top_level = true
	_shards.local_coords = false
	_shards.particle_flag_align_y = true
	_shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_shards.emission_sphere_radius = 0.7
	_shards.direction = Vector3.UP
	_shards.spread = 68.0
	_shards.initial_velocity_min = 2.5
	_shards.initial_velocity_max = 8.5
	_shards.gravity = Vector3.DOWN * 13.0
	_shards.damping_min = 1.0
	_shards.damping_max = 3.0
	_shards.scale_amount_min = 0.5
	_shards.scale_amount_max = 1.25
	_shards.scale_amount_curve = shrinks
	_shards.color_ramp = thins
	add_child(_shards)
