extends GutTest
## The black sword never goes through who holds it: in every coil and every blow, one after the
## other as they are played, the whole blade is kept off head, trunk, arms and legs.

const MODEL: PackedScene = preload("res://features/player/character_model.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const STEP: float = 1.0 / 60.0
## Where the blade leaves the fists (m from the grip) and how thick it is round its middle (m).
const FISTS: float = 0.16
const BLADE: float = 0.02
## Bones each part of him lies between, and how thick it is (m). The arm of the sword holds it.
const BODY: Dictionary[StringName, Array] = {
	&"neck": [&"neck_01", &"Head", 0.07],
	&"belly": [&"pelvis", &"spine_01", 0.15],
	&"chest": [&"spine_01", &"spine_03", 0.15],
	&"collar": [&"spine_03", &"neck_01", 0.15],
	&"shoulders": [&"upperarm_l", &"upperarm_r", 0.085],
	&"right arm": [&"upperarm_r", &"lowerarm_r", 0.06],
	&"left arm": [&"upperarm_l", &"lowerarm_l", 0.06],
	&"left forearm": [&"lowerarm_l", &"hand_l", 0.05],
	&"left thigh": [&"thigh_l", &"calf_l", 0.09],
	&"right thigh": [&"thigh_r", &"calf_r", 0.09],
	&"left shin": [&"calf_l", &"foot_l", 0.06],
	&"right shin": [&"calf_r", &"foot_r", 0.06],
}
const HEAD: Vector2 = Vector2(0.12, 0.125)

var _rig: Skeleton3D
var _pose: EclipsePose


func before_each() -> void:
	var model: CharacterModel = MODEL.instantiate()

	model.body_scene = BODY_SCENE
	add_child_autofree(model)
	await wait_physics_frames(2)
	_rig = model.skeleton()
	EclipseBlows.prepare(_rig)
	_pose = EclipsePose.new()
	_pose.age = EclipsePose.DRAW_TIME + 1.0
	_pose.grown = 1.0
	_rig.add_child(_pose)
	await _rig.skeleton_updated


func test_no_tap_goes_through_him() -> void:
	for blow in EclipseBlows.CHAIN:
		await _strike(blow)


func test_no_coil_and_no_charged_blow_goes_through_him() -> void:
	for level in EclipseBlows.COILS.size():
		_pose.strike_up(EclipseBlows.COILS[level], 0.0)
		await _follow(EclipseBlows.COILS[level], EclipseBlows.TIGHT)
		await _strike(EclipseBlows.CHARGED[level + 1])


func _strike(blow: EclipseBlows.Blow) -> void:
	_pose.strike_up(blow, EclipseBlows.TIMES[blow].x)
	await _follow(blow, _pose.whole_seconds())


func _follow(blow: EclipseBlows.Blow, until: float) -> void:
	var closest: float = INF
	var where: String = ""

	while _pose.is_striking and _pose.clock < until:
		_pose.clock += STEP
		await _rig.skeleton_updated
		var blade: Transform3D = _pose.blade_transform()
		var from: Vector3 = blade * (Vector3.UP * FISTS)
		var to: Vector3 = blade * (Vector3.UP * EclipseBlade.TIP)
		var head: Transform3D = _bone(&"Head")

		for part: StringName in BODY:
			var gap: float = _gap(
				from, to, _bone(BODY[part][0]).origin, _bone(BODY[part][1]).origin
			)

			if gap - BODY[part][2] < closest:
				closest = gap - BODY[part][2]
				where = "%s at %.2f s" % [part, _pose.clock]

		var skull: Vector3 = head * (Vector3.UP * HEAD.x)

		if _gap(from, to, skull, skull + Vector3.UP * 0.01) - HEAD.y < closest:
			closest = _gap(from, to, skull, skull + Vector3.UP * 0.01) - HEAD.y
			where = "head at %.2f s" % _pose.clock

	assert_true(is_finite(closest), "%s was played" % EclipseBlows.Blow.find_key(blow))
	assert_gt(closest, BLADE, "%s: %s" % [EclipseBlows.Blow.find_key(blow), where])


func _bone(name: StringName) -> Transform3D:
	return _rig.global_transform * _rig.get_bone_global_pose(_rig.find_bone(name))


func _gap(from: Vector3, to: Vector3, start: Vector3, end: Vector3) -> float:
	var ends: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		from, to, start, end
	)

	return ends[0].distance_to(ends[1])
