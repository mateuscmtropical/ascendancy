class_name KnightWake
extends Node3D
## What the forsworn knight's speed leaves behind (owner, 2026-12-28: he is not dynamic and lacks
## effects that catch the eye): the dust of his soles while he runs, where he leaves the ground and
## where he comes down; in the slam of the rush the two cuts burn crossed on the floor, sparks of
## his power leap out of them and their light flares on what is around. Read off the clip he plays,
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
## A foot comes down at these shares of the run.
const FOOTFALLS: Array[float] = [0.03, 0.53]
const STEP_PUFF: float = 0.62
const SCAR: Shader = preload("res://features/floor/knight_wake.gdshader")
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
var _scar: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _shards: CPUParticles3D = CPUParticles3D.new()
var _fading: Tween


func _init(player: AnimationPlayer) -> void:
	name = "KnightWake"
	_player = player


func _ready() -> void:
	var floor_quad: PlaneMesh = PlaneMesh.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	floor_quad.size = Vector2.ONE * SCAR_SIZE
	look.shader = SCAR
	_scar.mesh = floor_quad
	_scar.material_override = look
	_scar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scar.top_level = true
	_scar.visible = false
	add_child(_scar)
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


## The blades leave a thin line in the air: he runs, or flies at the prey.
func is_streaming() -> bool:
	return _clip == RUN or (_clip == RUSH and _seconds > LEAVES * 0.7 and _seconds < LANDS)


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


## moment lies between before and now; a clip that came round again starts from zero.
static func passes(moment: float, before: float, now: float) -> bool:
	return before < moment and moment <= now if now >= before else moment > before or moment <= now


func _burn(spot: Vector3) -> void:
	_scar.global_transform = Transform3D(
		Basis(Vector3.UP, global_rotation.y), spot + Vector3.UP * SCAR_HEIGHT
	)
	_scar.visible = true
	_light.global_position = spot + Vector3.UP * 0.9
	_light.visible = true
	_light.light_energy = LIGHT_ENERGY
	_shards.global_position = spot + Vector3.UP * 0.15
	_shards.restart()
	KnightDust.raise(self, spot, SLAM_PUFF)
	Destruction.shake_cameras(spot, SHAKE, self)

	if _fading != null:
		_fading.kill()

	_fading = create_tween().set_parallel()
	_fading.tween_method(_show_scar, 0.0, 1.0, SCAR_SECONDS)
	_fading.tween_property(_light, ^"light_energy", 0.0, LIGHT_SECONDS).set_ease(Tween.EASE_OUT)
	_fading.chain().tween_callback(_put_out)


func _show_scar(progress: float) -> void:
	_scar.set_instance_shader_parameter(&"progress", progress)


func _put_out() -> void:
	_scar.visible = false
	_light.visible = false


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
