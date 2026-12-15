extends GutTest
## The sheathed sword swings out of a leg that comes into it (P2: in the kick chain the blade went 6 cm through
## the left thigh) and hangs at its rest again once the leg is gone.

const STEP_SECONDS: float = 1.0 / 60.0
const BLADE: Vector3 = Vector3(0.0, -0.9, 0.0)


func test_the_blade_swings_out_of_the_thigh_and_back() -> void:
	var holder: Node3D = Node3D.new()
	var weapon: Node3D = Node3D.new()
	var grip: Node3D = Node3D.new()
	var tip: Node3D = Node3D.new()
	var bones: Dictionary = {
		&"thigh_l": Node3D.new(), &"calf_l": Node3D.new(), &"foot_l": Node3D.new()
	}
	var swing: SheathSwing = SheathSwing.new()
	var anchor_of: Callable = func(bone: StringName) -> Node3D: return bones[bone]

	add_child_autofree(holder)
	holder.add_child(weapon)
	grip.name = WeaponHands.GRIP_MARKER
	tip.name = WeaponHands.BLADE_TIP_MARKER
	weapon.add_child(grip)
	weapon.add_child(tip)
	tip.position = BLADE
	bones.values().map(func(bone: Node3D) -> void: holder.add_child(bone))
	# the thigh runs across the blade 0.4 m down it, square to it
	bones[&"thigh_l"].position = Vector3(0.03, -0.4, -0.3)
	bones[&"calf_l"].position = Vector3(0.03, -0.4, 0.3)
	bones[&"foot_l"].position = Vector3(0.03, -0.4, 0.6)
	swing.follow(weapon)
	swing.advance(anchor_of, STEP_SECONDS)

	var tip_now: Vector3 = weapon.transform * BLADE
	var middle: Vector3 = weapon.transform * (BLADE * 0.4)
	var thigh: Vector3 = Geometry3D.get_closest_point_to_segment(
		middle, bones[&"thigh_l"].position, bones[&"calf_l"].position
	)
	var clear: float = middle.distance_to(thigh)

	assert_gt(clear, 0.09, "the blade left the thigh")
	assert_almost_eq(
		weapon.transform * Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.001, "it turned about the grip"
	)
	assert_gt(tip_now.distance_to(BLADE), 0.05, "the blade swung")

	bones[&"thigh_l"].position = Vector3(1.0, -0.4, -0.3)
	bones[&"calf_l"].position = Vector3(1.0, -0.4, 0.3)
	for step in 120:
		swing.advance(anchor_of, STEP_SECONDS)

	assert_almost_eq(weapon.transform * BLADE, BLADE, Vector3.ONE * 0.005, "back at its rest")
