class_name LevelUpGlow
extends Node3D
## The moment of a level up on the hero's own body: soft gold sparks rise from the feet past the
## head over a brief round flash on the ground, with a soft warm light; nothing has a hard edge
## (rings and a column read as a glass tube). All fades and frees itself in SECONDS. Only a
## picture: nothing waits on it. LevelUpNotice puts one on the hero.

const GOLD: Color = Color(1.0, 0.9, 0.68)
const SECONDS: float = 1.6
const PLAYING_NAME: String = "LevelUpGlow"
const LIGHT_IN_SECONDS: float = 0.25
const SPARK_COUNT: int = 70
const SPARK_SIZE: float = 0.16
const SPARK_SPEED: float = 2.0
const SPARK_SECONDS: float = 1.2
## The sparks leave from a ring this wide around the feet.
const SPARK_RADIUS: float = 0.55
const BURST_SIZE: float = 2.4
const BURST_LIFT: float = 0.03
const BURST_SECONDS: float = 0.7
const BURST_PEAK_ALPHA: float = 0.45
const LIGHT_ENERGY: float = 0.8
const LIGHT_RANGE: float = 4.5
const LIGHT_HEIGHT: float = 1.0

## Built only for its shaders (warm): it stays, hidden, instead of freeing itself.
var _is_spare: bool = false


func _ready() -> void:
	var fade: Tween

	_add_sparks()
	_add_burst()
	_add_light()

	if _is_spare:
		return

	fade = create_tween()
	fade.tween_interval(SECONDS)
	fade.tween_callback(queue_free)


## Puts a glow on body (at its feet) and returns it; one at a time, as the admin panel can give a
## hundred levels in one frame.
static func play_on(body: Node3D) -> LevelUpGlow:
	var glow: LevelUpGlow = body.get_node_or_null(PLAYING_NAME)

	if glow != null:
		return glow

	glow = LevelUpGlow.new()
	glow.name = PLAYING_NAME
	body.add_child(glow)

	return glow


## Compiles the glow's shaders while the world loads: the first level up comes from a kill, and it
## held that very frame for 24 ms.
static func warm(body: Node3D) -> void:
	var glow: LevelUpGlow = LevelUpGlow.new()

	glow._is_spare = true
	EffectPrewarm.keep(glow, body)


## Small gold sparks rising around the body from the feet, in place of a solid column (a column
## read as a glass tube).
func _add_sparks() -> void:
	var sparks: GPUParticles3D = GPUParticles3D.new()
	var motion: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var quad: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = _glow_material(_soft_dot())
	var fade: Gradient = Gradient.new()
	var fade_texture: GradientTexture1D = GradientTexture1D.new()

	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade_texture.gradient = fade
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_radius = SPARK_RADIUS
	motion.emission_ring_inner_radius = SPARK_RADIUS * 0.6
	motion.emission_ring_height = 0.1
	motion.direction = Vector3.UP
	motion.spread = 8.0
	motion.initial_velocity_min = SPARK_SPEED * 0.6
	motion.initial_velocity_max = SPARK_SPEED
	motion.gravity = Vector3.ZERO
	motion.color_ramp = fade_texture
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	quad.size = Vector2.ONE * SPARK_SIZE
	quad.material = material
	sparks.amount = SPARK_COUNT
	sparks.lifetime = SPARK_SECONDS
	sparks.one_shot = true
	sparks.explosiveness = 0.3
	sparks.process_material = motion
	sparks.draw_pass_1 = quad
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sparks.emitting = true


## A soft round flash flat on the ground under the feet, gone in BURST_SECONDS (no rim, no tint
## left on the grass).
func _add_burst() -> void:
	var burst: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var material: StandardMaterial3D = _glow_material(_soft_dot())
	var fade: Tween = create_tween().set_parallel()

	plane.size = Vector2.ONE * BURST_SIZE * 0.4
	burst.mesh = plane
	burst.material_override = material
	burst.position.y = BURST_LIFT
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.albedo_color.a = BURST_PEAK_ALPHA
	add_child(burst)
	fade.tween_property(burst, "scale", Vector3.ONE * 2.5, BURST_SECONDS).set_ease(Tween.EASE_OUT)
	fade.tween_property(material, "albedo_color:a", 0.0, BURST_SECONDS).set_ease(Tween.EASE_IN)


## White in the middle, clear at the edge: a dot with no hard line.
static func _soft_dot() -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64

	return texture


func _add_light() -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var pulse: Tween = create_tween()

	light.light_color = GOLD
	light.omni_range = LIGHT_RANGE
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.position.y = LIGHT_HEIGHT
	add_child(light)
	pulse.tween_property(light, "light_energy", LIGHT_ENERGY, LIGHT_IN_SECONDS)
	pulse.tween_property(light, "light_energy", 0.0, SECONDS - LIGHT_IN_SECONDS)


## Unlit, added on top of what is behind (light, not paint), seen from inside too.
static func _glow_material(texture: Texture2D) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = GOLD
	material.albedo_texture = texture

	return material
