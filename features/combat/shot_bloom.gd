class_name ShotBloom
extends Node3D
## What opens where a shot lands, on the hero, on his shield or on a wall (ShotContact,
## CreatureArrow, ArmorSpells, BogGlob). The owner found the first version too shy: a star of two
## frames and nothing after it. In order: a flare wider than the hero, a wave across the way of the
## shot, streaks thrown back at the shooter and others that come out on the far side of the body
## (the camera is behind him), a breath of coloured light, and embers that stay in the air when all
## the rest is over. The orb adds threads of lightning. Drawing only; numbers by Claude.

## HARD: an arrow or ice, its embers fall. MAGIC: they rise and lightning leaps out. WET: slime, no
## wave in the air, the drops and the stain are GlobSplash's and SlimeSplat's. ARCANE: the orb, as
## MAGIC but with no flat waves, that ArcaneBurst opens its own.
enum Kind { HARD, MAGIC, WET, ARCANE }

const LIFE_SECONDS: float = 1.7
## Widths (m) at size 1 and how long each layer lasts (s).
const FLARE_METRES: float = 2.5
const FLARE_SECONDS: float = 0.24
const WAVE_METRES: float = 2.6
const WAVE_SECONDS: float = 0.34
const SECOND_WAVE_AFTER: float = 0.08
const SECOND_WAVE_SHARE: float = 0.62
const ARCS: int = 7
const ARC_METRES: Vector2 = Vector2(0.55, 1.25)
const ARC_WIDTH: float = 0.34
const ARC_SECONDS: Vector2 = Vector2(0.16, 0.38)
## Streaks back to the shooter and out of the far side: how many, how fast (m/s) and how open (°).
const BACK_COUNT: int = 38
const BACK_SPEED: Vector2 = Vector2(3.5, 11.0)
const BACK_SPREAD: float = 52.0
const BACK_SECONDS: float = 0.5
const THROUGH_COUNT: int = 22
const THROUGH_SPEED: Vector2 = Vector2(5.0, 13.0)
const THROUGH_SPREAD: float = 26.0
const THROUGH_SECONDS: float = 0.36
const EMBER_COUNT: int = 46
const EMBER_METRES: float = 0.13
const EMBER_SPEED: Vector2 = Vector2(0.7, 3.4)
const EMBER_SECONDS: float = 1.45
const BREATH_COUNT: int = 6
const BREATH_METRES: float = 1.1
const BREATH_SECONDS: float = 0.5
const EMBER_GLOW: float = 2.3
const STREAK_GLOW: float = 2.4
const BREATH_GLOW: float = 0.22
## How much of white is left in a spark, and how far its colour goes down to its own (tint is pale).
const HEAT: float = 0.08
const DEPTH: float = 1.9
## The rays of the wet one are only a gleam.
const WET_RAYS: float = 0.2
const WET_SHARE: float = 0.62

static var _materials: Dictionary[String, Material] = {}
static var _square: QuadMesh
static var _spot: GradientTexture2D
static var _shine: Curve

## The way the shot flew, its colour, how big it opens and of what it was made.
var way: Vector3 = Vector3.FORWARD
var tint: Color = Color.WHITE
var size: float = 1.0
var kind: Kind = Kind.HARD


static func burst(
	world: Node,
	at: Vector3,
	along: Vector3,
	color: Color,
	how_big: float = 1.0,
	of_kind: Kind = Kind.HARD
) -> ShotBloom:
	var bloom: ShotBloom = ShotBloom.new()

	bloom.top_level = true
	bloom.position = at
	bloom.way = along.normalized()
	bloom.tint = color
	bloom.size = how_big
	bloom.kind = of_kind
	world.add_child(bloom)

	if bloom.is_inside_tree():
		bloom.get_tree().create_timer(LIFE_SECONDS).timeout.connect(bloom.queue_free)

	return bloom


## One with every layer, to be drawn while the level loads (EffectPrewarm).
static func sample() -> ShotBloom:
	var bloom: ShotBloom = ShotBloom.new()

	bloom.kind = Kind.MAGIC
	bloom.add_child(SlimeSplat.new())

	return bloom


## The flare as a mesh of its own, to go round something that flies (ArmorSpells).
static func flare(color: Color, metres: float, rays: float = 1.0) -> MeshInstance3D:
	var light: MeshInstance3D = _sheet(
		_shaded(&"flare", preload("res://art/shaders/shot_flare.gdshader"), color)
	)

	light.scale = Vector3.ONE * metres
	light.extra_cull_margin = 1.0
	light.set_instance_shader_parameter(&"turn", randf() * TAU)
	light.set_instance_shader_parameter(&"rays", rays)

	return light


## Grains of light of this colour; what they do is up to who asks.
static func motes(color: Color, amount: int, seconds: float, metres: float) -> CPUParticles3D:
	var grains: CPUParticles3D = HitSparks._emitter(
		amount, seconds, _glowing(&"mote", color, EMBER_GLOW, true)
	)

	grains.mesh = _quad()
	grains.scale_amount_min = metres * 0.35
	grains.scale_amount_max = metres
	grains.scale_amount_curve = _flicker()
	grains.color_ramp = HitSparks._thinning()

	return grains


func _ready() -> void:
	var is_wet: bool = kind == Kind.WET
	var opening: MeshInstance3D = flare(
		tint, FLARE_METRES * size * (WET_SHARE if is_wet else 1.0), WET_RAYS if is_wet else 1.0
	)

	add_child(opening)
	_age(opening, FLARE_SECONDS)
	add_child(_streaks(-way + Vector3.UP * 0.35, true))
	add_child(_streaks(way + Vector3.UP * 0.15, false))
	add_child(_breath())
	add_child(_embers())

	if is_wet:
		return

	if kind != Kind.ARCANE:
		_wave(WAVE_METRES * size, 0.0)

	if kind == Kind.MAGIC:
		_wave(WAVE_METRES * size * SECOND_WAVE_SHARE, SECOND_WAVE_AFTER)

	if _is_light():
		for index in ARCS:
			_arc(index)


## Made of light: lightning leaps out of it and its embers rise.
func _is_light() -> bool:
	return kind in [Kind.MAGIC, Kind.ARCANE]


func _wave(metres: float, after: float) -> void:
	var ring: MeshInstance3D = _sheet(
		_shaded(&"wave", preload("res://art/shaders/shot_wave.gdshader"), tint)
	)
	var side: Vector3 = Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT

	ring.basis = Basis.looking_at(way, side).scaled(Vector3.ONE * metres)
	ring.set_instance_shader_parameter(&"turn", randf() * TAU)
	add_child(ring)
	_age(ring, WAVE_SECONDS, after)


func _arc(index: int) -> void:
	var thread: MeshInstance3D = _sheet(
		_shaded(&"arc", preload("res://art/shaders/shot_arc.gdshader"), tint)
	)
	var round_way: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var out: Vector3 = round_way.normalized().rotated(way, TAU * (index + randf() * 0.7) / ARCS)
	var long: float = randf_range(ARC_METRES.x, ARC_METRES.y) * size

	out = (out + way * randf_range(-0.5, 0.35)).normalized()
	thread.position = out * long * 0.5
	thread.basis = Basis(Quaternion(Vector3.UP, out)).scaled_local(
		Vector3(ARC_WIDTH * size, long, 1.0)
	)
	thread.extra_cull_margin = 1.0
	thread.set_instance_shader_parameter(&"seed", randf())
	add_child(thread)
	_age(thread, randf_range(ARC_SECONDS.x, ARC_SECONDS.y))


## Takes a layer from open to gone; before its time it does not show.
func _age(layer: MeshInstance3D, seconds: float, after: float = 0.0) -> void:
	var run: Tween = layer.create_tween()

	layer.set_instance_shader_parameter(&"age", 0.0)

	if after > 0.0:
		layer.visible = false
		run.tween_interval(after)
		run.tween_callback(layer.show)

	run.tween_method(
		func(age: float) -> void: layer.set_instance_shader_parameter(&"age", age),
		0.0,
		1.0,
		seconds
	)
	run.tween_callback(layer.hide)


func _streaks(out: Vector3, is_back: bool) -> CPUParticles3D:
	var speed: Vector2 = BACK_SPEED if is_back else THROUGH_SPEED
	var streaks: CPUParticles3D = HitSparks._emitter(
		roundi((BACK_COUNT if is_back else THROUGH_COUNT) * size),
		BACK_SECONDS if is_back else THROUGH_SECONDS,
		_glowing(&"streak", tint, STREAK_GLOW, false)
	)

	streaks.mesh = HitSparks._streak()
	streaks.particle_flag_align_y = true
	streaks.direction = out.normalized()
	streaks.spread = BACK_SPREAD if is_back else THROUGH_SPREAD
	streaks.initial_velocity_min = speed.x * size
	streaks.initial_velocity_max = speed.y * size
	streaks.gravity = Vector3.DOWN * 7.0
	streaks.damping_min = 5.0
	streaks.damping_max = 12.0
	streaks.lifetime_randomness = 0.5
	streaks.scale_amount_min = 0.5
	streaks.scale_amount_max = 1.7
	streaks.scale_amount_curve = HitSparks._fading(1.0, 0.0)
	streaks.color_ramp = HitSparks._thinning()

	return streaks


func _embers() -> CPUParticles3D:
	var embers: CPUParticles3D = motes(
		tint, roundi(EMBER_COUNT * size), EMBER_SECONDS, EMBER_METRES
	)

	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.14 * size
	embers.direction = Vector3.UP
	embers.spread = 180.0
	embers.initial_velocity_min = EMBER_SPEED.x
	embers.initial_velocity_max = EMBER_SPEED.y * size
	embers.gravity = Vector3.UP * 0.9 if _is_light() else Vector3.DOWN * 2.6
	embers.damping_min = 1.6
	embers.damping_max = 4.0
	embers.lifetime_randomness = 0.6

	return embers


func _breath() -> CPUParticles3D:
	var breath: CPUParticles3D = HitSparks._emitter(
		BREATH_COUNT, BREATH_SECONDS, _glowing(&"breath", tint, BREATH_GLOW, true)
	)

	breath.mesh = _quad()
	breath.scale_amount_min = BREATH_METRES * size * 0.7
	breath.scale_amount_max = BREATH_METRES * size * 1.3
	breath.scale_amount_curve = HitSparks._fading(0.5, 1.5)
	breath.color_ramp = HitSparks._thinning()
	breath.direction = Vector3.UP
	breath.spread = 180.0
	breath.initial_velocity_min = 0.5
	breath.initial_velocity_max = 1.6
	breath.damping_min = 1.0
	breath.damping_max = 2.0
	breath.gravity = Vector3.UP * 0.4

	return breath


static func _sheet(look: Material) -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()

	sheet.mesh = _quad()
	sheet.material_override = look
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return sheet


static func _quad() -> QuadMesh:
	if _square == null:
		_square = QuadMesh.new()

	return _square


static func _shaded(called: StringName, shader: Shader, color: Color) -> ShaderMaterial:
	var key: String = "%s %s" % [called, color.to_html()]
	var look: ShaderMaterial = _materials.get(key) as ShaderMaterial

	if look == null:
		look = ShaderMaterial.new()
		look.shader = shader
		look.set_shader_parameter(&"tint", _deep(color))
		_materials[key] = look

	return look


## The colour as light: pale ones burnt out to white.
static func _deep(color: Color) -> Color:
	var most: float = maxf(maxf(color.r, color.g), maxf(color.b, 0.01))

	return Color(pow(color.r / most, DEPTH), pow(color.g / most, DEPTH), pow(color.b / most, DEPTH))


## Light of this colour: a soft round grain, or the shape of its mesh.
static func _glowing(
	called: StringName, color: Color, glow: float, is_round: bool
) -> StandardMaterial3D:
	var key: String = "%s %s" % [called, color.to_html()]
	var look: StandardMaterial3D = _materials.get(key) as StandardMaterial3D
	var hot: Color = _deep(color).lerp(Color.WHITE, HEAT)

	if look != null:
		return look

	look = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.disable_fog = true
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(hot.r * glow, hot.g * glow, hot.b * glow)

	if is_round:
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		look.billboard_keep_scale = true
		look.albedo_texture = _round_spot()

	_materials[key] = look

	return look


static func _round_spot() -> GradientTexture2D:
	if _spot == null:
		var fall: Gradient = Gradient.new()

		fall.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
		fall.colors = PackedColorArray(
			[Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)]
		)
		_spot = GradientTexture2D.new()
		_spot.gradient = fall
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(1.0, 0.5)

	return _spot


## A grain that twinkles on its way out.
static func _flicker() -> Curve:
	if _shine == null:
		_shine = Curve.new()

		for point: Vector2 in [
			Vector2(0.0, 0.6),
			Vector2(0.12, 1.0),
			Vector2(0.3, 0.55),
			Vector2(0.42, 0.95),
			Vector2(0.6, 0.4),
			Vector2(0.72, 0.7),
			Vector2(1.0, 0.0),
		]:
			_shine.add_point(point)

	return _shine
