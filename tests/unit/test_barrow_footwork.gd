extends GutTest
## Footwork on the moving Old Barrow: standing still must not step on its own, and stopping from a
## run near the bell must not leave the legs stretched apart.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const DAY_SECONDS: float = 1440.0
const WALK_START: float = 0.18 * DAY_SECONDS + 300.0
const TICK: float = 1.0 / 60.0

var _clock: float = WALK_START
var _barrow: OldBarrow
var _player: PlayerController


func before_each() -> void:
	_clock = WALK_START
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_barrow = OldBarrow.new(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED), DAY_SECONDS)
	_barrow.clock = func() -> float: return _clock
	_barrow.ground = func(_x: float, _z: float) -> float: return 0.0
	_barrow.listener = _player
	add_child_autofree(_barrow)
	_barrow.settle()


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")


func test_standing_still_on_moving_barrow_does_not_step() -> void:
	var model: CharacterModel = _player.get_node("CharacterModel")
	var feet: Footwork = HeroFeet.of(model)
	var start_world: Vector3
	var step_frames: int = 0
	var max_span: float = 0.0

	await wait_physics_frames(2)
	_place_on_hull(Vector3(1.8, 17.15, 1.5))
	await _advance(120)
	start_world = _player.global_position

	for _tick in 180:
		await _advance(1)
		if feet.is_stepping(0) or feet.is_stepping(1):
			step_frames += 1
		max_span = maxf(max_span, _toe_span(model))

	assert_gt(
		_player.global_position.distance_to(start_world), 10.0, "Old Barrow walked > 10 m"
	)
	assert_eq(feet.ground, _barrow.body.hull, "feet anchored to Barrow hull")
	assert_true(feet.is_held(), "feet held while idle")
	assert_eq(step_frames, 0, "no autonomous stepping while standing still on moving Barrow")
	assert_lt(max_span, 0.72, "legs stay in normal idle stance width")


func test_stopping_from_a_run_near_the_bell_does_not_stretch_legs() -> void:
	var model: CharacterModel = _player.get_node("CharacterModel")
	var feet: Footwork = HeroFeet.of(model)
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var settled_span: float = 0.0
	var settled_steps: int = 0
	var max_sink: float = 0.0

	await wait_physics_frames(2)
	_place_on_hull(Vector3(0.0, 17.15, 5.0))
	await _advance(15)

	# Run forward toward the bell (down the front steps onto the keeper's perch).
	Input.action_press(&"move_forward")
	for _tick in 90:
		var bell: Vector3 = _barrow.body.hull.global_transform * Vector3(0.0, 16.6, 10.6)
		camera.look_toward(bell)
		await _advance(1)
		if _on_hull(_player.global_position).z > 8.8:
			break
	Input.action_release(&"move_forward")

	# Braking phase (first 0.8 s after releasing forward).
	await _advance(48)

	# Settled phase (next 2.0 s standing near the bell).
	for _tick in 120:
		await _advance(1)
		settled_span = maxf(settled_span, _toe_span(model))
		max_sink = maxf(max_sink, feet._sink)
		if feet.is_stepping(0) or feet.is_stepping(1):
			settled_steps += 1

	assert_gt(_on_hull(_player.global_position).z, 7.5, "reached near the bell")
	assert_eq(feet.ground, _barrow.body.hull, "feet stay anchored to Barrow hull near the bell")
	assert_lt(settled_span, 0.72, "legs settle into normal idle stance near the bell")
	assert_lt(max_sink, 0.05, "hips do not sink from stretched legs near the bell")
	assert_eq(settled_steps, 0, "no stepping once stopped near the bell")


func test_day_night_clock_drives_barrow_without_physics_jitter() -> void:
	var sky: DayNightCycle = DayNightCycle.new()
	var prev_hull: Vector3
	var prev_local: Vector3
	var max_local_jitter: float = 0.0
	var min_step: float = INF
	var max_step: float = 0.0

	sky.cycle_minutes = DAY_SECONDS / 60.0
	sky.start_time_of_day = 0.0
	sky.game_seconds = WALK_START
	add_child_autofree(sky)
	_barrow.clock = func() -> float: return sky.game_seconds
	_barrow.settle()
	await wait_physics_frames(2)
	_place_on_hull(Vector3(1.8, 17.15, 1.5))
	await wait_physics_frames(30)
	prev_hull = _barrow.body.hull.global_position
	prev_local = _on_hull(_player.global_position)

	for _tick in 90:
		await get_tree().physics_frame
		var cur_hull: Vector3 = _barrow.body.hull.global_position
		var cur_local: Vector3 = _on_hull(_player.global_position)
		var step_dist: float = cur_hull.distance_to(prev_hull)

		min_step = minf(min_step, step_dist)
		max_step = maxf(max_step, step_dist)
		max_local_jitter = maxf(max_local_jitter, cur_local.distance_to(prev_local))
		prev_hull = cur_hull
		prev_local = cur_local

	assert_lt(max_step - min_step, 0.015, "hull advances smoothly every physics tick")
	assert_lt(max_local_jitter, 0.01, "player does not jitter relative to moving Barrow hull")


func test_footsteps_do_not_shake_camera_while_aboard_but_do_beside_her() -> void:
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var max_aboard_shake: float = 0.0

	await wait_physics_frames(2)
	_place_on_hull(Vector3(1.8, 17.15, 1.5))
	camera._shake = 0.0

	for _tick in 90:
		await _advance(1)
		max_aboard_shake = maxf(max_aboard_shake, camera._shake)

	assert_eq(_barrow.step_shake_energy(1.0), 0.0, "step shake disabled while aboard")
	assert_eq(max_aboard_shake, 0.0, "no camera shake from footsteps while aboard")

	_player.set_physics_process(false)
	_player.global_position = _barrow.body.hull.global_transform * Vector3(18.0, 0.0, 0.0)
	_player.global_position.y = 0.0

	assert_almost_eq(
		_barrow.step_shake_energy(1.0),
		OldBarrow.STEP_SHAKE,
		0.001,
		"step shake stays active when standing on the ground beside her"
	)
	Screenless.forgive(get_errors())


func test_barrow_foliage_uses_fixed_local_seed_without_affecting_world_meshes() -> void:
	var greens: BarrowGreens = _barrow.body.hull.get_node("Greens") as BarrowGreens
	var pinned_tree_leaves: int = 0
	var pinned_greens_leaves: int = 0

	for part: MeshInstance3D in _barrow.body.hull.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue

		for surface in part.mesh.get_surface_count():
			var mat: ShaderMaterial = part.mesh.surface_get_material(surface) as ShaderMaterial

			if WildsFoliage.is_foliage_material(mat):
				assert_true(
					bool(mat.get_shader_parameter(&"use_fixed_seed")),
					"Barrow tree leaf surface uses fixed seed"
				)
				assert_eq(
					mat.get_shader_parameter(&"fixed_seed_xz"),
					Vector2(BarrowFair.TREE_AT.x, BarrowFair.TREE_AT.z),
					"Barrow tree leaf surface seeded by local tree position"
				)
				pinned_tree_leaves += 1

	for group: MultiMeshInstance3D in greens.find_children("*", "MultiMeshInstance3D", false, false):
		var mm: MultiMesh = group.multimesh

		assert_true(mm.use_custom_data, "BarrowGreens MultiMesh carries per-instance local seed")

		if mm.instance_count > 0:
			var first_pos: Vector3 = mm.get_instance_transform(0).origin
			var custom: Color = mm.get_instance_custom_data(0)

			assert_almost_eq(custom.r, first_pos.x, 0.001, "custom.r matches local x")
			assert_almost_eq(custom.g, first_pos.z, 0.001, "custom.g matches local z")

		for surface in mm.mesh.get_surface_count():
			var mat: ShaderMaterial = mm.mesh.surface_get_material(surface) as ShaderMaterial

			if WildsFoliage.is_foliage_material(mat):
				assert_true(
					bool(mat.get_shader_parameter(&"use_fixed_seed")),
					"BarrowGreens foliage surface uses fixed seed"
				)
				pinned_greens_leaves += 1

	for world_mesh: Mesh in WildsChunkContent.meshes_of(BarrowFair.TREE):
		for surface in world_mesh.get_surface_count():
			var mat: ShaderMaterial = world_mesh.surface_get_material(surface) as ShaderMaterial

			if WildsFoliage.is_foliage_material(mat):
				assert_ne(
					mat.get_shader_parameter(&"use_fixed_seed"),
					true,
					"shared world tree mesh keeps world-space seed"
				)

	assert_gt(pinned_tree_leaves, 0, "checked Barrow tree leaves")
	assert_gt(pinned_greens_leaves, 0, "checked BarrowGreens leaves")


func test_barrow_canopy_and_bunting_clear_the_camera() -> void:
	var cloth_min_y: float = INF
	var leaf_min_y: float = INF
	var trunk_min_y: float = INF
	var bunting_mat: BaseMaterial3D = null
	var deck_root: Node = _barrow.body.hull.get_child(2)

	for part: MeshInstance3D in deck_root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue

		for surface in part.mesh.get_surface_count():
			var mat: Material = part.mesh.surface_get_material(surface)

			if mat != null and mat.resource_name == "M_barrow_cloth":
				bunting_mat = mat as BaseMaterial3D
				var verts: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]

				for v in verts:
					cloth_min_y = minf(cloth_min_y, v.y)

	for part: MeshInstance3D in _barrow.body.hull.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue

		for surface in part.mesh.get_surface_count():
			var mat: Material = part.mesh.surface_get_material(surface)
			var verts: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]

			if WildsFoliage.is_foliage_material(mat):
				assert_gt(
					float((mat as ShaderMaterial).get_shader_parameter(&"camera_fade_distance")),
					0.0,
					"Barrow foliage fades smoothly near camera lens"
				)
				for v in verts:
					var local_y: float = (part.get_parent() as Node3D).position.y + v.y * part.scale.y

					leaf_min_y = minf(leaf_min_y, local_y)
			elif part.get_parent().position == BarrowFair.TREE_AT:
				for v in verts:
					var local_y: float = (part.get_parent() as Node3D).position.y + v.y * part.scale.y

					trunk_min_y = minf(trunk_min_y, local_y)

	assert_gt(leaf_min_y, BarrowHull.DECK_Y + 3.8, "tree canopy clears third-person camera")
	assert_lt(trunk_min_y, BarrowHull.DECK_Y - 0.1, "tree trunk remains rooted in deck")
	assert_gt(cloth_min_y, BarrowHull.DECK_Y + 3.8, "bunting flags clear third-person camera")
	assert_not_null(bunting_mat, "found deck bunting material")
	assert_eq(
		bunting_mat.distance_fade_mode,
		BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER,
		"bunting material dithers near camera lens"
	)


func test_shell_does_not_poke_through_stairs_or_landing() -> void:
	var shell_root: Node = _barrow.body.hull.get_child(0)
	var max_stair_poke: float = -INF
	var max_landing_poke: float = -INF
	var space: PhysicsDirectSpaceState3D
	var hull: Transform3D

	for part: MeshInstance3D in shell_root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue

		for surface in part.mesh.get_surface_count():
			var verts: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]

			for v in verts:
				if absf(v.x) <= 1.15 and v.z >= -12.0 and v.z <= -6.7:
					var share: float = clampf((v.z - (-6.75)) / (-11.9 - (-6.75)), 0.0, 1.0)
					var stair_y: float = lerpf(BarrowHull.DECK_Y - 0.1, BarrowHull.LANDING_Y, share)

					max_stair_poke = maxf(max_stair_poke, v.y - stair_y)
				if v.x >= -3.0 and v.x <= 6.6 and v.z >= -14.0 and v.z <= -12.0:
					max_landing_poke = maxf(max_landing_poke, v.y - BarrowHull.LANDING_Y)

	assert_lt(max_stair_poke, -0.15, "shell mesh stays cleanly below upper back stairs")
	assert_lt(max_landing_poke, -0.15, "shell mesh stays cleanly below landing floor")

	await wait_physics_frames(2)
	space = _barrow.get_world_3d().direct_space_state
	hull = _barrow.body.hull.global_transform

	for spot in [
		Vector3(0.0, BarrowHull.LANDING_Y, -12.5),
		Vector3(0.0, BarrowHull.LANDING_Y, -12.05),
		Vector3(0.0, BarrowHull.walk_height(-11.5), -11.5),
		Vector3(0.0, BarrowHull.walk_height(-10.0), -10.0),
	]:
		var hit: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(
				hull * (spot + Vector3.UP * 3.0), hull * (spot + Vector3.DOWN * 3.0)
			)
		)
		var hit_local: Vector3 = hull.affine_inverse() * hit["position"]

		assert_almost_eq(hit_local.y, spot.y, 0.12, "physics floor matches stairs/landing at %s" % spot)


func _place_on_hull(local_spot: Vector3) -> void:
	_player.global_position = _barrow.body.hull.global_transform * local_spot
	_player.velocity = Vector3.ZERO


func _on_hull(world_spot: Vector3) -> Vector3:
	return _barrow.body.hull.global_transform.affine_inverse() * world_spot


func _advance(ticks: int) -> void:
	for _tick in ticks:
		_clock += TICK
		await get_tree().physics_frame


static func _toe_span(model: CharacterModel) -> float:
	var skeleton: Skeleton3D = model.skeleton()
	var left: Vector3 = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"ball_l")).origin
	)
	var right: Vector3 = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"ball_r")).origin
	)

	return Vector2(left.x - right.x, left.z - right.z).length()
