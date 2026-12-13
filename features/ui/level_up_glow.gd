class_name LevelUpGlow
extends Node3D
## The moment of a level up on the hero's own body: a column of gold light around him and rings
## that rise from the feet past the head, with a warm light on the ground; all fades and frees
## itself in SECONDS. Only a picture: nothing waits on it. LevelUpNotice puts one on the hero.

const GOLD: Color = Color(1.0, 0.88, 0.6)
const SECONDS: float = 1.6
const COLUMN_RADIUS: float = 0.6
const COLUMN_HEIGHT: float = 2.4
const COLUMN_PEAK_ALPHA: float = 0.22
const COLUMN_IN_SECONDS: float = 0.25
const RING_COUNT: int = 3
const RING_RADIUS: float = 0.62
const RING_THICKNESS: float = 0.03
## Each ring leaves this long after the one before and rises to RING_TOP in RING_RISE_SECONDS.
const RING_GAP_SECONDS: float = 0.22
const RING_RISE_SECONDS: float = 0.9
const RING_TOP: float = 2.3
const RING_PEAK_ALPHA: float = 0.7
const LIGHT_ENERGY: float = 1.4
const LIGHT_RANGE: float = 4.5
const LIGHT_HEIGHT: float = 1.0


func _ready() -> void:
	var fade: Tween = create_tween()

	_add_column()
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


func _add_column() -> void:
	var column: MeshInstance3D = MeshInstance3D.new()
	var tube: CylinderMesh = CylinderMesh.new()
	var material: StandardMaterial3D = _glow_material(_fading_up_texture())
	var pulse: Tween = create_tween()

	tube.top_radius = COLUMN_RADIUS
	tube.bottom_radius = COLUMN_RADIUS
	tube.height = COLUMN_HEIGHT
	tube.cap_top = false
	tube.cap_bottom = false
	column.mesh = tube
	column.material_override = material
	column.position.y = COLUMN_HEIGHT * 0.5
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(column)
	material.albedo_color.a = 0.0
	pulse.tween_property(material, "albedo_color:a", COLUMN_PEAK_ALPHA, COLUMN_IN_SECONDS)
	pulse.tween_property(material, "albedo_color:a", 0.0, SECONDS - COLUMN_IN_SECONDS)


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
	pulse.tween_property(light, "light_energy", LIGHT_ENERGY, COLUMN_IN_SECONDS)
	pulse.tween_property(light, "light_energy", 0.0, SECONDS - COLUMN_IN_SECONDS)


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


## Bright at the feet, gone at the top: the column has no hard upper edge.
static func _fading_up_texture() -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	texture.gradient = ramp
	# The cylinder's UV runs top (v = 0) to bottom (v = 1): fill bottom to top.
	texture.fill_from = Vector2(0.0, 1.0)
	texture.fill_to = Vector2(0.0, 0.0)
	texture.width = 4
	texture.height = 64

	return texture
