class_name EclipseSlash
extends MeshInstance3D
## What a blow of the sword of black fire opens in the air: a great crescent of it, far longer than
## the blade, along the very way the point goes (EclipseBlows), white at its edge, with the fire
## bursting out of that edge (CROWN in the shader). It is there as
## soon as the blade passes, stands still while the blow is stopped on who it hit, thins to its edge
## and is gone.

const LOOK: Shader = preload("res://art/shaders/eclipse_slash.gdshader")
## From where to where on the blade, in lengths of it.
const FROM: float = 0.2
const TO: float = 1.95
const PIECES: int = 44
## How long it takes to be gone (s).
const FADE: float = 0.46
## From the hips to the middle of the shoulders (m), and from the ground to the hips.
const TRUNK: Vector3 = Vector3(0.0, 0.5, -0.03)
const HIPS: float = 0.93

static var _paint: ShaderMaterial

var _blow: EclipseBlows.Blow
var _count: int = 0
var _fading: float = 0.0
## How much of the way of the point is behind it at each piece (0 to 1).
var _gone_by: PackedFloat32Array = []


func _init(of_blow: EclipseBlows.Blow, count: int = 0) -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = LOOK
		_paint.render_priority = 1
		_paint.set_shader_parameter(&"noise", BlackFire.NOISE)
		_paint.set_shader_parameter(&"fire", BlackFire.FIRE)

	_blow = of_blow
	_count = count
	mesh = _open(of_blow, _gone_by)
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.0


## It is the one of the blow of now.
func is_of(pose: EclipsePose) -> bool:
	return _count == pose.count


## clock: that of the blow (s from the strike). False: nothing is left of it.
func follow(clock: float, delta: float) -> bool:
	var cut: Vector2 = EclipseBlows.CUTS[_blow]

	var piece: float = clampf(inverse_lerp(cut.x, cut.y, clock), 0.0, 1.0) * PIECES
	var last: int = mini(int(piece), PIECES - 1)

	# To where the blade is, and not to where it would be at an even pace.
	set_instance_shader_parameter(&"head", lerpf(_gone_by[last], _gone_by[last + 1], piece - last))

	if clock >= cut.y:
		# It stays in the air where it was cut.
		if not top_level:
			var there: Transform3D = global_transform

			top_level = true
			global_transform = there

		_fading += delta
		set_instance_shader_parameter(&"gone", clampf(_fading / FADE, 0.0, 1.0))

	return _fading < FADE


## UV: along the way of the point (0 to 1) and from the hand (0) out (1). UV2: how long that way is
## and how wide the crescent (m).
static func _open(blow: EclipseBlows.Blow, gone_by: PackedFloat32Array) -> ArrayMesh:
	var cut: Vector2 = EclipseBlows.CUTS[blow]
	var strip: SurfaceTool = SurfaceTool.new()
	var inner: PackedVector3Array = []
	var outer: PackedVector3Array = []
	var ways: PackedFloat32Array = [0.0]

	for index in PIECES + 1:
		var now: EclipseBlows.Moment = EclipseBlows.now(
			blow, lerpf(cut.x, cut.y, float(index) / PIECES)
		)
		var chest: Basis = now.chest()
		var trunk: Basis = (
			Basis(Vector3.UP, now.yaw)
			* Basis(Vector3.BACK, -now.side)
			* Basis(Vector3.RIGHT, now.lean * 0.8)
		)
		var hand: Vector3 = Vector3.UP * HIPS + now.hips + trunk * TRUNK + chest * now.grip
		var edge: Vector3 = (chest * now.edge).normalized() * EclipseBlade.TIP

		inner.append(hand + edge * FROM)
		outer.append(hand + edge * TO)

		if index > 0:
			ways.append(ways[-1] + outer[index].distance_to(outer[index - 1]))

	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for index in PIECES + 1:
		var along: float = ways[index] / maxf(ways[-1], 0.01)

		gone_by.append(along)
		strip.set_uv2(Vector2(ways[-1], inner[index].distance_to(outer[index])))
		strip.set_uv(Vector2(along, 0.0))
		strip.add_vertex(inner[index])
		strip.set_uv(Vector2(along, 1.0))
		strip.add_vertex(outer[index])

	return strip.commit()
