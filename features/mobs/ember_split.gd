class_name EmberSplit
extends RefCounted
## Who dies of a held blow of the black sword is cut in two along the plane of the blow: the pose is
## held, the halves part, each falls as a piece the way the blow went and lies there burning until
## it is ash. Cut level, the top flies off and the legs give way after it; cut from above, he opens
## to both sides. The halves share the Skin and the geometry: nothing is baked for a victim, it is
## the shader that moves them (ember_split.gdshader).

## What is power and not skin is dark in who is dead.
const SPENT: Color = Color(0.03, 0.03, 0.045)
const SHADER: Shader = preload("res://art/shaders/ember_split.gdshader")
const DURATION: float = 3.3
## The halves hold this long with only the black line between them, a hand apart (s, m).
const HELD: float = 0.16
const GAP: float = 0.05
const GRAVITY: float = 9.8
## How far the top flies off with the blow (m), and how much later the legs give way (s).
const THROW: float = 0.85
const LEGS_WAIT: float = 0.42
## How far a half that falls sideways turns (rad) and how long it takes.
const LYING: float = 1.42
const TOPPLE_SECONDS: float = 0.62
## The fire on each half, and when it dies (s).
const FIRE_UNTIL: float = 2.6


## What the halves of one victim need to know of him.
class Fall:
	var plane: Plane
	var middle: Vector3
	## Half his thickness and his height (m).
	var size: Vector2
	## Where the blow went, flat.
	var way: Vector3
	var fires: Array[BlackFire] = []

	func is_level() -> bool:
		return absf(plane.normal.y) > 0.5

	## The place of one half (sign 1 is the side of the normal) at that time: turn and move about
	## the middle of the body.
	func at(seconds: float, sign_of_side: float) -> Transform3D:
		var out: Vector3 = plane.normal * sign_of_side
		var parted: Vector3 = out * GAP * smoothstep(0.0, HELD * 0.6, seconds)
		var time: float = maxf(seconds - HELD, 0.0)

		if not is_level():
			return _topple(out.slide(Vector3.UP).normalized(), time, parted)

		if out.y > 0.0:
			return _thrown(time, parted)

		return _topple(-way, maxf(time - LEGS_WAIT, 0.0), Vector3.ZERO)

	## Falls to one side about its feet, faster and faster, and rocks once.
	func _topple(side: Vector3, time: float, parted: Vector3) -> Transform3D:
		var share: float = time / TOPPLE_SECONDS
		var angle: float = LYING * minf(share * share, 1.0)
		var foot: Vector3 = Vector3(0.0, -size.y * 0.5, 0.0) + side * size.x * 0.5
		var turn: Basis

		if share > 1.0:
			angle -= 0.13 * absf(sin((share - 1.0) * 7.0)) * exp(-(share - 1.0) * 4.0)

		turn = Basis(Vector3.UP.cross(side).normalized(), angle)

		return Transform3D(turn, foot - turn * foot + parted + side * 0.22 * minf(share, 1.0))

	## The top goes off with the blow, turning, and lands on its back.
	func _thrown(time: float, parted: Vector3) -> Transform3D:
		var from: float = _half_middle()
		var drop: float = maxf(from + size.y * 0.5 - size.x * 0.8, 0.05)
		var lands: float = sqrt(2.0 * (drop + 0.12) / GRAVITY) + 0.12
		var share: float = minf(time / lands, 1.0)
		var high: float = minf(1.4 * time, 0.16) - 0.5 * GRAVITY * pow(maxf(time - 0.08, 0.0), 2.0)
		var turn: Basis = Basis(Vector3.UP.cross(way).normalized(), LYING * share)
		var own: Vector3 = Vector3.UP * from
		var slide: float = THROW * (share + 0.18 * (1.0 - exp(-4.0 * maxf(time - lands, 0.0))))

		return Transform3D(
			turn, own - turn * own + parted + way * slide + Vector3.UP * maxf(high, -drop)
		)

	## Where the fire of a half burns: in the middle of what is left of him there.
	func heart(seconds: float, sign_of_side: float) -> Vector3:
		var own: Vector3 = Vector3.UP * (size.y * 0.24 * sign_of_side * signf(plane.normal.y))

		if not is_level():
			own = plane.normal * (sign_of_side * size.x * 0.4)

		return middle + at(seconds, sign_of_side) * own - Vector3.UP * size.x * 0.5

	## How high over the middle of the body the middle of the top is.
	func _half_middle() -> float:
		var cut: float = clampf(plane.distance_to(middle) * -signf(plane.normal.y), -0.4, 0.4)

		return (cut + size.y * 0.5) * 0.5


static func play(
	body: CreatureBody, plane: Plane, done: Callable, size: Vector2, way: Vector3
) -> void:
	var meshes: Array[GeometryInstance3D] = body._meshes.duplicate()
	var tween: Tween = body.create_tween()
	var fall: Fall = Fall.new()

	body._leave_fight()
	body._blow_mark.clear(body._lay_over)

	if body._model == null:
		meshes.append(body._capsule)
	else:
		_add_gear(body._model, meshes)

	if body._animation_player != null:
		body._animation_player.pause()

	if body._push_tween != null:
		body._push_tween.kill()

	if body._flinch_tween != null:
		body._flinch_tween.kill()

	fall.plane = plane
	fall.size = size
	fall.middle = body.global_position + Vector3.UP * size.y * 0.5
	fall.way = way.slide(Vector3.UP).normalized()

	if fall.way.is_zero_approx():
		fall.way = body.global_basis.z.slide(Vector3.UP).normalized()

	for part in meshes:
		_dress(part as MeshInstance3D, fall)

	for side in 2:
		var fire: BlackFire = BlackFire.new(BlackFire.Kind.GROUND)

		fire.top_level = true
		body.add_child(fire)
		fire.resize(clampf(size.y * 0.32, 0.3, 1.2))
		fall.fires.append(fire)

	tween.tween_method(_separate.bind(meshes, fall), 0.0, DURATION, DURATION)
	tween.tween_callback(done)


## What he holds and wears goes with the half it is on: weapons held by the bones and armour put on
## after the body was built, as the leader's helmet and cape.
static func _add_gear(model: Node3D, meshes: Array[GeometryInstance3D]) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part is PowerWisps or part.get_parent() is BlackMantle:
			part.visible = false
		elif part.is_visible_in_tree() and part not in meshes:
			meshes.append(part)


static func _dress(part: MeshInstance3D, fall: Fall) -> void:
	var plane: Plane = fall.plane

	if part == null or part.mesh == null:
		return

	var override: Material = part.material_override

	part.material_overlay = null
	part.material_override = null
	part.extra_cull_margin = 3.0
	part.set_instance_shader_parameter(&"cut", Vector4(plane.x, plane.y, plane.z, plane.d))
	part.set_instance_shader_parameter(&"middle", fall.middle)

	for surface in part.mesh.get_surface_count():
		var source: Material = override if override != null else part.get_active_material(surface)
		var skin: BaseMaterial3D = source as BaseMaterial3D

		# The jelly of the slime is a shader: the skin that came with the model is under it.
		if skin == null:
			skin = part.mesh.surface_get_material(surface) as BaseMaterial3D

		var front: ShaderMaterial = _side(skin, 1.0)

		front.next_pass = _side(skin, -1.0)
		part.set_surface_override_material(surface, front)


static func _side(source: BaseMaterial3D, sign_of_side: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	material.set_shader_parameter(&"half_sign", sign_of_side)

	if source != null:
		material.set_shader_parameter(&"paint", source.albedo_texture)
		material.set_shader_parameter(&"tint", source.albedo_color)
		material.set_shader_parameter(&"painted", source.vertex_color_use_as_albedo)
	else:
		material.set_shader_parameter(&"tint", SPENT)

	return material


static func _separate(seconds: float, meshes: Array[GeometryInstance3D], fall: Fall) -> void:
	var places: Array[Transform3D] = [fall.at(seconds, 1.0), fall.at(seconds, -1.0)]

	for part in meshes:
		if not is_instance_valid(part):
			continue

		part.set_instance_shader_parameter(&"elapsed", seconds)

		for side in 2:
			var turn: Quaternion = places[side].basis.get_rotation_quaternion()
			var called: String = ["upper", "lower"][side]

			part.set_instance_shader_parameter(
				called + "_turn", Vector4(turn.x, turn.y, turn.z, turn.w)
			)
			part.set_instance_shader_parameter(called + "_move", places[side].origin)

	for side in 2:
		var fire: BlackFire = fall.fires[side]

		if is_instance_valid(fire):
			fire.global_position = fall.heart(seconds, 1.0 - 2.0 * side)
			fire.stoke(smoothstep(FIRE_UNTIL, FIRE_UNTIL - 0.5, seconds))
