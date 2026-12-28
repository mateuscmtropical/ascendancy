extends GutTest
## The buckler slung on the back rests there in every pose. Regression seen in the side recording of
## 20/12: hung from the upper chest bone, which leans more than the back, it floated with its lower
## half 13 cm away and the grip in the air. It leaves room only for the cape, which hangs under it.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## Where the board starts behind the grip (m), and how far from its centre it is looked at.
const BOARD_BEHIND_GRIP: float = 0.059
const BOARD_RADIUS: float = 0.17
## Clothes to board (m): the cape fits, nothing floats.
const LEAST_GAP: float = 0.03
const MOST_GAP: float = 0.07

var _player: PlayerController
var _model: CharacterModel


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	# The last shield measurement returns from inside Skeleton3D.skeleton_updated.
	add_child_autoqfree(_player)
	_model = _player.get_node("CharacterModel")
	await wait_physics_frames(5)
	await wait_seconds(0.5)


func after_each() -> void:
	Input.action_release(&"move_forward")


func test_the_shield_rests_on_the_back_with_bare_fists_and_running() -> void:
	await _assert_rests("bare fists")

	Input.action_press(&"move_forward")
	await wait_seconds(1.0)

	await _assert_rests("running")


func test_the_shield_rests_on_the_back_with_the_sword_in_both_hands() -> void:
	_player.get_node("WeaponHands").toggle_drawn()
	await wait_seconds(1.6)
	_player.get_node("WeaponHands").call("_set_grip", true, false)
	await wait_seconds(1.5)

	await _assert_rests("both hands")


## The gap of the upper and of the lower half of the board, so a tilted shield fails too.
## Body and shield are read together, with every layer of the skeleton on them: outside the update
## the bones say only what the clip asks.
func _assert_rests(pose: String) -> void:
	await _model.skeleton().skeleton_updated

	var body: PackedVector3Array = _body_points()
	var to_shield: Transform3D = _shield().global_transform.affine_inverse()
	var deepest: Array[float] = [-INF, -INF]

	for point in body:
		var spot: Vector3 = to_shield * point
		var half: int = int(spot.y < 0.0)

		if Vector2(spot.x, spot.y).length() < BOARD_RADIUS and spot.z > -0.25:
			deepest[half] = maxf(deepest[half], spot.z)

	for half in deepest.size():
		assert_between(
			BOARD_BEHIND_GRIP - deepest[half],
			LEAST_GAP,
			MOST_GAP,
			"%s, %s half" % [pose, ["upper", "lower"][half]]
		)


func _shield() -> Node3D:
	for attachment: BoneAttachment3D in _model.skeleton().find_children(
		"*", "BoneAttachment3D", false, false
	):
		if attachment.bone_name == WeaponMounts.BACK_BONE and attachment.get_child_count() > 0:
			return WeaponMounts.weapon_of(attachment)

	fail_test("no shield on the back")

	return null


## Every vertex of the body and the clothes in the pose of now (world).
func _body_points() -> PackedVector3Array:
	var points: PackedVector3Array = []

	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and mesh.mesh is ArrayMesh:
			points.append_array(_posed(mesh))

	return points


func _posed(mesh: MeshInstance3D) -> PackedVector3Array:
	var skeleton: Skeleton3D = _model.skeleton()
	var binds: Array[Transform3D] = []
	var points: PackedVector3Array = []

	for index in mesh.skin.get_bind_count():
		var bone_name: StringName = mesh.skin.get_bind_name(index)
		var bone: int = (
			mesh.skin.get_bind_bone(index) if bone_name == &"" else skeleton.find_bone(bone_name)
		)

		binds.append(
			(
				skeleton.global_transform
				* skeleton.get_bone_global_pose(bone)
				* mesh.skin.get_bind_pose(index)
			)
		)

	for surface in mesh.mesh.get_surface_count():
		points.append_array(_posed_surface(mesh.mesh.surface_get_arrays(surface), binds))

	return points


## Each vertex by its heaviest bone only: enough for centimetres on the back.
func _posed_surface(arrays: Array, binds: Array[Transform3D]) -> PackedVector3Array:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex: int = bones.size() / rest.size()
	var posed: PackedVector3Array = []

	for index in rest.size():
		var own: PackedFloat32Array = weights.slice(index * per_vertex, (index + 1) * per_vertex)
		var heaviest: int = Array(own).find(Array(own).max())

		posed.append(binds[bones[index * per_vertex + heaviest]] * rest[index])

	return posed
