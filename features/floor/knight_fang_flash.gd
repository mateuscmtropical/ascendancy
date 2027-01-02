class_name KnightFangFlash
extends Node3D
## The instant a dagger of the forsworn knight bites the air (owner, 2026-12-29: "o efeito dos
## golpes das adagas poderiam ser melhores"; studied on Rellana, Elden Ring): the light of the cut
## falls on him and on the floor, splinters of his power fly on the way of the blade, and where two
## blades cross a star of light opens. Lightning leaps off the point and finds the floor (owner,
## 2027-01-01: "raio nas adagas"), and in the last phase embers go with it. The crescent itself is
## the ribbon of KnightArms. Drawing only. Numbers of Claude, the owner chose none.

const LIGHT_ENERGY: float = 5.5
const LIGHT_SECONDS: float = 0.26
const LIGHT_RANGE: float = 5.0
const SPLINTERS: int = 16
const SPLINTER_SECONDS: float = 0.4
const SPLINTER_SIZE: Vector2 = Vector2(0.022, 0.26)
const STAR_SIZE: float = 0.8
const STAR_SECONDS: float = 0.16
const STAR_LIGHT: Color = Color(2.6, 3.0, 3.6)
## Two points this near one another at the instant of a cut are a cross (m).
const CROSSES_WITHIN: float = 0.95
## Bolts off the point of each dagger that cuts; the one that goes down to the floor, how wide (m)
## and for how long, and the roots it has there.
const BOLTS: int = 2
const DOWN_WIDTH: float = 0.035
const DOWN_SECONDS: float = 0.22
const DOWN_ASIDE: float = 0.5
const DOWN_ROOTS: Vector2 = Vector2(0.85, 0.6)
const EMBERS: int = 22

## By hand: the colour of its splinters.
var colors: Array[Color] = []

var _light: OmniLight3D = OmniLight3D.new()
var _star: MeshInstance3D = MeshInstance3D.new()
var _splinters: Array[CPUParticles3D] = []
## By hand, in the berserk.
var _embers: Array[KnightShards] = []
var _before: PackedVector3Array = []
var _fading: Tween


func _init(tints: Array[Color]) -> void:
	name = "KnightFangFlash"
	colors = tints


func _ready() -> void:
	top_level = true
	_light.light_energy = 0.0
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_star.mesh = star_mesh()
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.visible = false
	add_child(_star)

	for tint in colors:
		var burst: CPUParticles3D = _splinters_of(tint)

		_splinters.append(burst)
		add_child(burst)


## The berserk: other colours, by hand, and fire with them.
func rage(tints: Array[Color]) -> void:
	colors = tints

	for hand in _splinters.size():
		var embers: KnightShards = KnightShards.embers(EMBERS, 0.9, KnightPower.fire_of(1.0))

		_splinters[hand].color_ramp = _cooling(tints[hand])
		embers.in_a_burst()
		embers.thrown(Vector3.UP, 40.0, Vector2(1.0, 5.0), -0.6, 5.0)
		_embers.append(embers)
		add_child(embers)


## Where the points are, each frame: the way of each cut is read off it.
func watch(tips: PackedVector3Array) -> void:
	_before = tips


## The blades bite now: `tips` is where their points are, and `ground` how high the floor is.
func strike(tips: PackedVector3Array, ground: float) -> void:
	var fastest: int = 0
	var way: PackedVector3Array = []

	if tips.size() < 2 or _before.size() != tips.size():
		return

	for hand in tips.size():
		way.append(tips[hand] - _before[hand])

		if way[hand].length() > way[fastest].length():
			fastest = hand

	for hand in tips.size():
		if hand == fastest or way[hand].length() > way[fastest].length() * 0.6:
			_throw(_splinters[hand], tips[hand], way[hand])
			KnightBolt.leap(self, tips[hand], way[hand], colors[hand], BOLTS)
			_find_floor(tips[hand], ground, colors[hand])

			if not _embers.is_empty():
				_throw(_embers[hand], tips[hand], way[hand])

	_shine(tips[fastest], colors[fastest])

	if tips[0].distance_to(tips[1]) < CROSSES_WITHIN:
		_open_star((tips[0] + tips[1]) * 0.5)


func _throw(burst: CPUParticles3D, from: Vector3, way: Vector3) -> void:
	burst.global_position = from
	burst.direction = way.normalized()
	burst.restart()


## A bolt from the point down to the floor, more or less under it, and its roots there.
func _find_floor(from: Vector3, ground: float, color: Color) -> void:
	var aside: Vector3 = Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 2.0 * DOWN_ASIDE
	var under: Vector3 = Vector3(from.x, ground, from.z) + aside

	KnightBolt.strike(self, from, under, DOWN_WIDTH, DOWN_SECONDS, color)
	KnightRoots.spread(self, under, DOWN_ROOTS.x, color, DOWN_ROOTS.y)


func _shine(at: Vector3, color: Color) -> void:
	_light.global_position = at
	_light.light_color = color
	_light.light_energy = LIGHT_ENERGY
	_light.visible = true

	if _fading != null:
		_fading.kill()

	_fading = create_tween()
	(
		_fading
		. tween_property(_light, ^"light_energy", 0.0, LIGHT_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	_fading.tween_callback(_light.hide)


func _open_star(at: Vector3) -> void:
	var opening: Tween = create_tween()

	_star.global_position = at
	_star.scale = Vector3.ONE * 0.35
	_star.visible = true
	opening.tween_property(_star, ^"scale", Vector3.ONE, STAR_SECONDS * 0.35).set_ease(
		Tween.EASE_OUT
	)
	opening.tween_property(_star, ^"scale", Vector3(0.12, 0.02, 0.12), STAR_SECONDS * 0.65)
	opening.tween_callback(_star.hide)


## Four long thin rays, turned to who looks. light: what its white is.
static func star_mesh(light: Color = STAR_LIGHT) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var look: StandardMaterial3D = _bright()

	look.albedo_color = light
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ray in 4:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, TAU * ray / 4.0 + 0.5)
		var side: Vector3 = way.rotated(Vector3.BACK, PI * 0.5) * 0.055 * STAR_SIZE

		for corner: Array in [
			[side, Color(1.0, 1.0, 1.0)],
			[-side, Color(1.0, 1.0, 1.0)],
			[way * STAR_SIZE, Color.BLACK]
		]:
			tool.set_color(corner[1])
			tool.add_vertex(corner[0])

	tool.set_material(look)

	return tool.commit()


static func _bright() -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()

	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true

	return look


static func _splinters_of(tint: Color) -> CPUParticles3D:
	var burst: CPUParticles3D = CPUParticles3D.new()
	var streak: QuadMesh = QuadMesh.new()
	var look: StandardMaterial3D = _bright()
	var thins: Curve = Curve.new()

	streak.size = SPLINTER_SIZE
	look.albedo_color = Color(2.2, 2.4, 2.8)
	look.albedo_texture = HitSparks.round_spot()
	streak.material = look
	thins.add_point(Vector2(0.0, 1.0))
	thins.add_point(Vector2(1.0, 0.1))
	burst.mesh = streak
	burst.amount = SPLINTERS
	burst.lifetime = SPLINTER_SECONDS
	burst.lifetime_randomness = 0.5
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.emitting = false
	burst.local_coords = false
	burst.particle_flag_align_y = true
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.12
	burst.spread = 24.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 9.0
	burst.damping_min = 6.0
	burst.damping_max = 12.0
	burst.gravity = Vector3.DOWN * 6.0
	burst.scale_amount_min = 0.5
	burst.scale_amount_max = 1.3
	burst.scale_amount_curve = thins
	burst.color_ramp = _cooling(tint)

	return burst


static func _cooling(tint: Color) -> Gradient:
	var cools: Gradient = Gradient.new()

	cools.set_color(0, tint.lightened(0.6))
	cools.set_color(1, Color(tint, 0.0))

	return cools
