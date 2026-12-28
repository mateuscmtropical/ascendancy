class_name BowSparks
extends MeshInstance3D
## The living light of the spirit bow (SpiritBow), all of it one mesh of threads drawn again a few
## times a second: little bolts that jump from one place of the limbs to another and streaks that
## rush to the point of the arrow while it is drawn. The grains that fall off it all the time are a
## CPUParticles3D beside it. Look only, numbers of Claude.

const SHADER: Shader = preload("res://art/shaders/bow_bolt.gdshader")
## The bolts jump this many times a second.
const JUMPS: float = 16.0
const BOLTS: Vector2i = Vector2i(3, 9)
const BOLT_POINTS: int = 7
const BOLT_WIDE: float = 0.014
const BOLT_STRAY: float = 0.075
## Streaks that rush in, how far from (m), and how long one takes (s).
const STREAKS: Vector2i = Vector2i(26, 70)
const STREAK_FROM: Vector2 = Vector2(0.7, 1.5)
const STREAK_SECONDS: float = 0.42
const STREAK_WIDE: float = 0.011

static var _look: ShaderMaterial

## 0 to 1: how lively the bolts are, and how much rushes to the point.
var life: float = 0.0
var gathering: float = 0.0
## The point of the arrow, in here.
var point: Vector3 = Vector3.FORWARD
var stretch: float = 1.0

var _seconds: float = 0.0
var _jump: int = -1
var _bolts: Array[PackedVector3Array] = []
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = SHADER

	mesh = ImmediateMesh.new()
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drawn anew every frame inside this box: the engine need not measure it.
	custom_aabb = AABB(Vector3.ONE * -2.6, Vector3.ONE * 5.2)


func advance(delta: float) -> void:
	var lines: ImmediateMesh = mesh as ImmediateMesh
	var jump: int

	_seconds += delta
	jump = floori(_seconds * JUMPS)
	lines.clear_surfaces()
	visible = life > 0.01 or gathering > 0.01

	if not visible:
		return

	if jump != _jump:
		_jump = jump
		_strike_bolts()

	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in _bolts.size():
		var light: float = 1.0 - fposmod(_seconds * JUMPS, 1.0) * 0.6

		_draw_line(lines, _bolts[index], BOLT_WIDE, light)

	_draw_streaks(lines)
	# A surface with nothing in it is an error.
	_draw_line(lines, PackedVector3Array([Vector3.ZERO, Vector3.UP * 0.001]), 0.001, 0.0)
	lines.surface_end()


## From one place of a limb to another further on, off the line in between, now and then across to
## the string side.
func _strike_bolts() -> void:
	_bolts.clear()

	for index in roundi(lerpf(BOLTS.x, BOLTS.y, life)) if life > 0.01 else 0:
		var side: float = 1.0 if _random.randf() < 0.5 else -1.0
		var from: float = _random.randf_range(0.0, 0.7)
		var to: float = from + _random.randf_range(0.18, 0.3)
		var bolt: PackedVector3Array = []
		var lean: Vector3 = Vector3(
			_random.randf_range(-1.0, 1.0), 0.0, _random.randf_range(-1.0, 0.6)
		)

		for spot in BOLT_POINTS:
			var share: float = float(spot) / (BOLT_POINTS - 1)
			var bow: float = sin(share * PI)

			bolt.append(
				(
					(BowShape.spine(lerpf(from, to, share), side) * Vector3(1.0, stretch, 1.0))
					+ lean * bow * 0.16
					+ (
						Vector3(
							_random.randf_range(-1.0, 1.0),
							_random.randf_range(-1.0, 1.0),
							_random.randf_range(-1.0, 1.0)
						)
						* BOLT_STRAY
						* bow
					)
				)
			)

		_bolts.append(bolt)


## Each streak has its own place and moment, always the same ones: no list to keep.
func _draw_streaks(lines: ImmediateMesh) -> void:
	if gathering <= 0.01:
		return

	for index in roundi(lerpf(STREAKS.x, STREAKS.y, gathering)):
		var life_share: float = fposmod(_seconds / STREAK_SECONDS + index * 0.618, 1.0)
		var turn: float = index * 2.399963
		var tilt: float = 1.0 - 2.0 * fposmod(index * 0.754877, 1.0)
		var flat: float = sqrt(1.0 - tilt * tilt)
		var way: Vector3 = Vector3(cos(turn) * flat, sin(turn) * flat, tilt)
		var reach: float = lerpf(STREAK_FROM.x, STREAK_FROM.y, gathering)
		var away: float = reach * pow(1.0 - life_share, 1.6) + 0.04
		var swirl: Vector3 = way.rotated(Vector3.BACK, (1.0 - life_share) * 1.1)

		_draw_line(
			lines,
			PackedVector3Array([point + swirl * (away + 0.08 + away * 0.4), point + swirl * away]),
			STREAK_WIDE * lerpf(0.7, 1.4, gathering),
			sin(life_share * PI) * lerpf(0.6, 1.0, gathering),
			0.0
		)


## A thread turned to the camera. joined: 1, its pieces follow one another; 0, it is a single one
## that ends in a point at both sides.
func _draw_line(
	lines: ImmediateMesh, spots: PackedVector3Array, wide: float, light: float, joined: float = 1.0
) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = Vector3.BACK * 5.0

	if camera != null:
		eye = global_transform.affine_inverse() * camera.global_position

	lines.surface_set_color(Color(joined, 1.0, 1.0, light))

	for index in spots.size() - 1:
		var way: Vector3 = spots[index + 1] - spots[index]
		var aside: Vector3 = way.cross(eye - spots[index]).normalized() * wide

		for corner: Vector2 in [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
		]:
			lines.surface_set_uv(corner)
			lines.surface_add_vertex(spots[index] + way * corner.y + aside * (corner.x - 0.5) * 2.0)
