class_name BlackMantle
extends Node3D
## The black fire that comes out of who holds the sword: it burns along his shoulders and arms and
## from his feet up his back, each piece on a sheet of its own that stands just behind the limb,
## away from the eye (black_mantle.gdshader), so that it goes with every pose and never hides him.

const LOOK: Shader = preload("res://art/shaders/black_mantle.gdshader")
## Each piece goes from the first bone to the second; one more goes from his feet up his back.
const FROM: Array[StringName] = [
	&"upperarm_l", &"upperarm_l", &"upperarm_r", &"lowerarm_l", &"lowerarm_r"
]
const TO: Array[StringName] = [&"upperarm_r", &"lowerarm_l", &"lowerarm_r", &"hand_l", &"hand_r"]
## Of each: half how thick it is and how high it burns (m).
const SHAPE: Array[Vector2] = [
	Vector2(0.07, 0.8),
	Vector2(0.06, 0.42),
	Vector2(0.06, 0.42),
	Vector2(0.05, 0.42),
	Vector2(0.05, 0.42),
	Vector2(0.24, 0.85),
]
## How far the way of the body blows the fire back (per m/s), and how fast it gives in to it.
const DRAG: float = 0.2
const GIVES: float = 7.0

static var _sheet: PlaneMesh

var _limbs: Array[MeshInstance3D] = []
var _blown: Vector3 = Vector3.UP
var _was_at: Vector3 = Vector3.INF


func _init() -> void:
	if _sheet == null:
		_sheet = PlaneMesh.new()
		_sheet.orientation = PlaneMesh.FACE_Z
		_sheet.size = Vector2.ONE
		_sheet.material = ShaderMaterial.new()
		(_sheet.material as ShaderMaterial).shader = LOOK
		(_sheet.material as ShaderMaterial).set_shader_parameter(&"fire", BlackFire.FIRE)

	for index in SHAPE.size():
		var limb: MeshInstance3D = MeshInstance3D.new()

		limb.mesh = _sheet
		limb.top_level = true
		limb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The shader lays the sheet, whatever way the eye is; the limb gives its length to the Y.
		limb.custom_aabb = AABB(Vector3(-1.5, -5.0, -1.5), Vector3(3.0, 14.0, 3.0))
		limb.set_instance_shader_parameter(
			&"form", Vector3(SHAPE[index].x, SHAPE[index].y, index * 0.37)
		)
		_limbs.append(limb)
		add_child(limb)


func _process(delta: float) -> void:
	var way: Vector3 = Vector3.ZERO

	if _was_at.is_finite() and delta > 0.0:
		way = (global_position - _was_at) / delta

	_was_at = global_position
	_blown = _blown.lerp((Vector3.UP - way * DRAG).limit_length(1.2), 1.0 - exp(-GIVES * delta))

	for limb in _limbs:
		limb.set_instance_shader_parameter(&"blown", _blown)


## Lays each piece on its limb. Call once the pose of the frame is done.
func follow(skeleton: Skeleton3D) -> void:
	for index in FROM.size():
		var from: int = skeleton.find_bone(FROM[index])
		var to: int = skeleton.find_bone(TO[index])

		_limbs[index].visible = visible and from >= 0 and to >= 0

		if not _limbs[index].visible:
			continue

		var start: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(from).origin
		var limb: Vector3 = (
			skeleton.global_transform * skeleton.get_bone_global_pose(to).origin - start
		)
		var side: Vector3 = limb.cross(Vector3(0.31, 0.2, 0.93)).normalized()

		_limbs[index].global_transform = Transform3D(
			Basis(side, limb, side.cross(limb).normalized()), start
		)

	var neck: Vector3 = (
		(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"neck_01")))
		. origin
	)

	# Up his back: from the ground under him to the neck, wherever he leans.
	_limbs[-1].global_transform = Transform3D(
		Basis.from_scale(Vector3(1.0, maxf(neck.y - global_position.y, 1.01), 1.0)),
		Vector3(neck.x, global_position.y, neck.z).lerp(global_position, 0.3)
	)


## 0 puts it out; over 1 it burns higher.
func stoke(heat: float) -> void:
	visible = heat > 0.01

	for limb in _limbs:
		limb.set_instance_shader_parameter(&"heat", clampf(heat, 0.0, 2.0))
