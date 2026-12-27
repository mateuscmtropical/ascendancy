extends GutTest
## Regression tests for item 9: cleave slash blade and blade trail must keep moving/fading cleanly
## without errors when their target or tracked nodes disappear mid-flight.

const CLEAVE_EFFECT_SCENE: PackedScene = preload("res://features/destruction/cleave_effect.tscn")


func test_curved_toward_ignores_freed_and_detached_targets() -> void:
	var freed: Node3D = Node3D.new()
	var detached: Node3D = Node3D.new()
	var forward: Vector3 = Vector3.FORWARD

	add_child(freed)
	freed.global_position = Vector3(5.0, 0.0, -5.0)
	freed.free()

	assert_eq(
		FireballPath.curved_toward(Vector3.ZERO, forward, freed, 0.016, 90.0),
		forward,
		"freed target leaves direction unchanged without type error"
	)
	assert_eq(
		FireballPath.curved_toward(Vector3.ZERO, forward, detached, 0.016, 90.0),
		forward,
		"detached target leaves direction unchanged"
	)
	detached.free()


func test_cleave_effect_continues_flying_when_homing_target_is_freed_mid_flight() -> void:
	var target: Node3D = Node3D.new()
	var effect: CleaveEffect = CLEAVE_EFFECT_SCENE.instantiate()
	var impact: Impact = Impact.new(Vector3(0.0, 1.4, 0.0), Vector3.FORWARD, 0.7, 600.0, 20.0)

	impact.half_width = 2.0
	add_child(target)
	target.global_position = Vector3(2.0, 1.4, -12.0)
	add_child_autofree(effect)
	effect.homing_target = target
	effect.play(impact)

	await wait_physics_frames(3)
	var before_free: float = effect._travelled
	assert_gt(before_free, 0.5, "blade started flying")

	target.free()
	await wait_physics_frames(30)

	assert_gt(effect._travelled, before_free + 5.0, "blade kept flying after target disappeared")
	assert_false(effect._slash.visible, "blade finished and hid cleanly instead of hanging in air")
	assert_null(effect.homing_target, "freed homing_target cleared")


func test_blade_trail_stops_cleanly_when_tracked_nodes_are_freed() -> void:
	var holder: Node3D = Node3D.new()
	var base: Node3D = Node3D.new()
	var tip: Node3D = Node3D.new()
	var trail: BladeTrail = BladeTrail.new()

	add_child(holder)
	holder.add_child(base)
	holder.add_child(tip)
	tip.position = Vector3(0.0, 1.0, 0.0)
	add_child_autofree(trail)
	trail.follow(base, tip)
	trail.start_cut()

	await wait_process_frames(2)
	holder.free()
	await wait_process_frames(3)

	assert_false(trail.is_cutting_now(), "trail stops cutting once tracked blade disappears")
