class_name LevelUpGlow
extends Node3D
## The moment of a level up on the hero's own body: gold sparks and rings that rise from the feet
## past the head, with a soft warm light; all fades and frees
## itself in SECONDS. Only a picture: nothing waits on it. LevelUpNotice puts one on the hero.

const GOLD: Color = Color(1.0, 0.9, 0.68)
const SECONDS: float = 1.6
const LIGHT_IN_SECONDS: float = 0.25
const SPARK_COUNT: int = 48
const SPARK_SIZE: float = 0.07
const SPARK_SPEED: float = 2.0
const SPARK_SECONDS: float = 1.1
const RING_COUNT: int = 3
const RING_RADIUS: float = 0.62
const RING_THICKNESS: float = 0.03
## Each ring leaves this long after the one before and rises to RING_TOP in RING_RISE_SECONDS.
const RING_GAP_SECONDS: float = 0.22
const RING_RISE_SECONDS: float = 0.9
const RING_TOP: float = 2.3
const RING_PEAK_ALPHA: float = 0.7
const LIGHT_ENERGY: float = 0.8
const LIGHT_RANGE: float = 4.5
const LIGHT_HEIGHT: float = 1.0


func _ready() -> void:
	var fade: Tween = create_tween()

	_add_sparks()
	_add_light()

	for index in RING_COUNT:
		_add_ring(index * RING_GAP_SECONDS)

	fade.tween_interval(SECONDS)
	fade.tween_callback(queue_free)


## Puts a glow on body (at its feet) and returns it.
static func play_on(body: Node3D) -> LevelUpGlow:
	var glow: LevelUpGlow = LevelUpGlow.new()

	body.add_child(glow)

	return glow


## Small gold sparks rising around the body from the feet, in place of a solid column (a column
## read as a glass tube).
func _add_sparks() -> void:
	var sparks: GPUParticles3D = GPUParticles3D.new()
	var motion: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var quad: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = _glow_material(null)
	var fade: Gradient = Gradient.new()
	var fade_texture: GradientTexture1D = GradientTexture1D.new()

	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade_texture.gradient = fade
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_radius = RING_RADIUS
	motion.emission_ring_inner_radius = RING_RADIUS * 0.6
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


func _add_ring(delay: float) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	var material: StandardMaterial3D = _glow_material(null)
	var rise: Tween = create_tween().set_parallel()

	torus.inner_radius = RING_RADIUS - RING_THICKNESS
	torus.outer_radius = RING_RADIUS
	ring.mesh = torus
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.albedo_color.a = 0.0
	add_child(ring)
	rise.tween_property(ring, "position:y", RING_TOP, RING_RISE_SECONDS).set_delay(delay).set_ease(
		Tween.EASE_OUT
	).set_trans(Tween.TRANS_CUBIC)
	rise.tween_property(material, "albedo_color:a", RING_PEAK_ALPHA, 0.1).set_delay(delay)
	rise.tween_property(material, "albedo_color:a", 0.0, RING_RISE_SECONDS * 0.6).set_delay(
		delay + RING_RISE_SECONDS * 0.4
	)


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
