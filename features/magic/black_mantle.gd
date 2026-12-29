class_name BlackMantle
extends Node3D
## The black fire that comes out of the body of who holds the sword, alive: every limb burns, from
## the calves to over his head, each on a sheet of its own that stands just behind the limb, away
## from the eye (black_mantle.gdshader), so that the fire goes with every pose and never hides him.

const LOOK: Shader = preload("res://art/shaders/black_mantle.gdshader")
## Each piece goes from the first bone to the second.
const FROM: Array[StringName] = [
	&"upperarm_l",
	&"upperarm_l",
	&"upperarm_r",
	&"lowerarm_l",
	&"lowerarm_r",
	&"thigh_l",
	&"thigh_r",
	&"calf_l",
	&"calf_r",
	&"pelvis",
	&"neck_01",
]
const TO: Array[StringName] = [
	&"upperarm_r",
	&"lowerarm_l",
	&"lowerarm_r",
	&"hand_l",
	&"hand_r",
	&"calf_l",
	&"calf_r",
	&"foot_l",
	&"foot_r",
	&"neck_01",
	&"Head",
]
## Of each: half how thick it is and how high it burns (m).
const SHAPE: Array[Vector2] = [
	Vector2(0.08, 1.0),
	Vector2(0.065, 0.55),
	Vector2(0.065, 0.55),
	Vector2(0.055, 0.5),
	Vector2(0.055, 0.5),
	Vector2(0.095, 0.7),
	Vector2(0.095, 0.7),
	Vector2(0.07, 0.6),
	Vector2(0.07, 0.6),
	Vector2(0.17, 0.95),
	Vector2(0.11, 0.95),
]
## The pieces that also burn on the near side of him, thinner and lower.
const NEAR: Array[int] = [1, 2, 3, 4, 5, 6, 9]
const NEAR_SHARE: Vector2 = Vector2(0.3, 0.62)
## How far the way of the body blows the fire back (per m/s), and how fast it gives in to it.
const DRAG: float = 0.13
## Of that, on who is burnt by it: he is thrown about, and it holds on to him.
const HELD: float = 0.35
const GIVES: float = 7.0
## From the bone of the head to the middle of the face (m).
const FACE: float = 0.1

static var _sheet: PlaneMesh

var _limbs: Array[MeshInstance3D] = []
var _blown: Vector3 = Vector3.UP
var _was_at: Vector3 = Vector3.INF

## The one who holds the sword keeps his face clear of it; who is burnt by it does not, and burns
## at that size.
var _is_his: bool = true


func _init(is_his: bool = true, size: float = 1.0) -> void:
	_is_his = is_his

	if _sheet == null:
		_sheet = PlaneMesh.new()
		_sheet.orientation = PlaneMesh.FACE_Z
		_sheet.size = Vector2.ONE
		_sheet.material = ShaderMaterial.new()
		(_sheet.material as ShaderMaterial).shader = LOOK
		(_sheet.material as ShaderMaterial).set_shader_parameter(&"fire", BlackFire.FIRE)
		(_sheet.material as ShaderMaterial).set_shader_parameter(&"noise", BlackFire.NOISE)

	for index in SHAPE.size():
		_limbs.append(_piece(SHAPE[index] * size, index * 0.37, 0.0))

	if not is_his:
		return

	for index in NEAR:
		_limbs.append(_piece(SHAPE[index] * NEAR_SHARE, index * 0.53 + 0.2, 1.0))


func _piece(shape: Vector2, seed_of: float, near: float) -> MeshInstance3D:
	var limb: MeshInstance3D = MeshInstance3D.new()

	limb.mesh = _sheet
	# On who is burnt it hangs from his bones: he is dragged after the pose of the frame is done.
	limb.top_level = _is_his
	limb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader lays the sheet, whatever way the eye is; the limb gives its length to the Y.
	limb.custom_aabb = AABB(Vector3(-1.5, -5.0, -1.5), Vector3(3.0, 14.0, 3.0))
	limb.set_instance_shader_parameter(&"form", Vector3(shape.x, shape.y, seed_of))
	limb.set_instance_shader_parameter(&"near", near)
	add_child(limb)

	return limb


func _process(delta: float) -> void:
	var way: Vector3 = Vector3.ZERO
	var drag: float = DRAG if _is_his else DRAG * HELD

	if _was_at.is_finite() and delta > 0.0:
		way = (global_position - _was_at) / delta

	_was_at = global_position
	_blown = _blown.lerp((Vector3.UP - way * drag).limit_length(1.2), 1.0 - exp(-GIVES * delta))

	for limb in _limbs:
		limb.set_instance_shader_parameter(&"blown", _blown)


## Lays each piece on its limb. Call once the pose of the frame is done.
func follow(skeleton: Skeleton3D) -> void:
	if _is_his:
		var head: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(&"Head"))

		(_sheet.material as ShaderMaterial).set_shader_parameter(
			&"face", skeleton.global_transform * (head.origin + Vector3.UP * FACE)
		)

	for index in _limbs.size():
		var bone: int = index if index < FROM.size() else NEAR[index - FROM.size()]
		var from: int = skeleton.find_bone(FROM[bone])
		var to: int = skeleton.find_bone(TO[bone])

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


## 0 puts it out; over 1 it burns higher.
func stoke(heat: float) -> void:
	visible = heat > 0.01

	for limb in _limbs:
		limb.set_instance_shader_parameter(&"heat", clampf(heat, 0.0, 2.0))
