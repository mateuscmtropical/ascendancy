extends GutTest
## Varredura a 60 Hz dos golpes corpo a corpo dos bichos de corpo procedural: altura mínima de cada
## malha (nada atravessa o chão), velocidade máxima do corpo sem salto nas emendas (then/chain),
## alternância de lado e altura ao repetir o mesmo golpe, pernas sem patinar e rastros em arco.

const STEP: float = 1.0 / 60.0
const FLOOR_LIMIT: float = -0.015
const MAX_BODY_SPEED: float = 16.0
const MAX_SEAM_POS: float = 0.09
const MAX_SEAM_ROT: float = 0.38

var _prey: Node3D
var _verts_by_mesh: Dictionary = {}


func before_each() -> void:
	_prey = Node3D.new()
	_prey.position = Vector3(0.0, 0.0, 2.2)
	add_child_autofree(_prey)


func test_lockjaw_every_move_clears_floor_and_moves_whole_body() -> void:
	var creature: Creature = _spawn_awake_lockjaw()
	var model: LockjawModel = creature._body._model as LockjawModel
	var lowest_all: float = INF
	var peak_speed_all: float = 0.0

	for move: StringName in JawArts.LOCKJAW["moves"]:
		var stats: Dictionary = _sweep_move(creature, model, model._body, move)

		lowest_all = minf(lowest_all, stats["lowest_y"])
		peak_speed_all = maxf(peak_speed_all, stats["max_speed"])
		assert_gte(
			stats["lowest_y"], FLOOR_LIMIT, "lockjaw %s floor (%s)" % [move, stats["lowest_part"]]
		)
		assert_lt(stats["max_speed"], MAX_BODY_SPEED, "lockjaw %s body speed" % move)
		assert_gt(stats["rot_span"] + stats["pos_span"], 0.25, "lockjaw %s moves body" % move)

	gut.p("Lockjaw moves: lowest_y=%.4f peak_speed=%.2f m/s" % [lowest_all, peak_speed_all])


func test_lockjaw_chains_blend_without_frame_jump() -> void:
	var creature: Creature = _spawn_awake_lockjaw()
	var model: LockjawModel = creature._body._model as LockjawModel
	var worst_pos: float = 0.0
	var worst_rot: float = 0.0
	var lowest: float = INF

	for first: StringName in JawArts.LOCKJAW["moves"]:
		for next: StringName in JawArts.LOCKJAW["moves"][first].get("then", []):
			var seam: Dictionary = _sweep_chain(creature, model, model._body, first, next)

			worst_pos = maxf(worst_pos, seam["seam_pos"])
			worst_rot = maxf(worst_rot, seam["seam_rot"])
			lowest = minf(lowest, seam["lowest_y"])
			assert_lt(seam["seam_pos"], MAX_SEAM_POS, "lockjaw %s->%s pos" % [first, next])
			assert_lt(seam["seam_rot"], MAX_SEAM_ROT, "lockjaw %s->%s rot" % [first, next])
			assert_gte(seam["lowest_y"], FLOOR_LIMIT, "lockjaw %s->%s floor" % [first, next])

	gut.p(
		(
			"Lockjaw chains: worst_pos=%.4f m worst_rot=%.3f rad lowest_y=%.4f"
			% [worst_pos, worst_rot, lowest]
		)
	)


func test_lockjaw_alternates_side_and_height_keeps_feet_planted_and_draws_ribbon() -> void:
	var creature: Creature = _spawn_awake_lockjaw()
	var model: LockjawModel = creature._body._model as LockjawModel
	var first_pose: Vector3 = _sample_at_strike(creature, model, model._body, &"chomp")
	var second_pose: Vector3 = _sample_at_strike(creature, model, model._body, &"chomp")

	assert_lt(first_pose.x * second_pose.x, 0.0, "lockjaw chomp alternates lateral side")
	assert_ne(
		signf(model._base_height), signf(-model._base_height), "lockjaw tracks alternating height"
	)

	var max_slip: float = _measure_foot_slip(creature, model, model._thighs, model._shins, 6)

	assert_lt(max_slip, 0.015, "lockjaw planted feet do not slide")

	creature._artist._begin(&"tongue_twice")
	creature._artist._pace = 1.0
	var saw_ribbon: bool = false

	for _tick in 75:
		creature._artist.act(STEP)
		model.pose(STEP)
		if not model._ribbons.is_empty() and model._ribbons[0].is_cutting_now():
			saw_ribbon = true

	assert_true(saw_ribbon, "lockjaw tongue lash draws arc ribbon")
	gut.p("Lockjaw slip=%.4f m ribbon=%s" % [max_slip, saw_ribbon])


func test_shelltick_every_move_and_swollen_sac_clear_floor() -> void:
	for blood in [0.0, 1.0]:
		var creature: Creature = _spawn_ground_shelltick(blood)
		var model: ShelltickModel = creature._body._model as ShelltickModel
		var lowest_all: float = INF
		var peak_speed_all: float = 0.0

		for move: StringName in ShellArts.SHELLTICK["moves"]:
			var stats: Dictionary = _sweep_move(creature, model, model._body, move)

			lowest_all = minf(lowest_all, stats["lowest_y"])
			peak_speed_all = maxf(peak_speed_all, stats["max_speed"])
			assert_gte(
				stats["lowest_y"],
				FLOOR_LIMIT,
				"shelltick b=%.0f %s floor (%s)" % [blood, move, stats["lowest_part"]]
			)
			assert_lt(
				stats["max_speed"], MAX_BODY_SPEED, "shelltick b=%.0f %s speed" % [blood, move]
			)
			assert_gt(
				stats["rot_span"] + stats["pos_span"],
				0.2,
				"shelltick b=%.0f %s moves body" % [blood, move]
			)

		gut.p(
			(
				"Shelltick blood=%.0f moves: lowest_y=%.4f peak_speed=%.2f m/s"
				% [blood, lowest_all, peak_speed_all]
			)
		)


func test_shelltick_chains_alternation_feet_and_claw_ribbons() -> void:
	var creature: Creature = _spawn_ground_shelltick(0.0)
	var model: ShelltickModel = creature._body._model as ShelltickModel
	var worst_pos: float = 0.0
	var worst_rot: float = 0.0
	var lowest: float = INF

	for first: StringName in ShellArts.SHELLTICK["moves"]:
		for next: StringName in ShellArts.SHELLTICK["moves"][first].get("then", []):
			var seam: Dictionary = _sweep_chain(creature, model, model._body, first, next)

			worst_pos = maxf(worst_pos, seam["seam_pos"])
			worst_rot = maxf(worst_rot, seam["seam_rot"])
			lowest = minf(lowest, seam["lowest_y"])
			assert_lt(seam["seam_pos"], MAX_SEAM_POS, "shelltick %s->%s pos" % [first, next])
			assert_lt(seam["seam_rot"], MAX_SEAM_ROT, "shelltick %s->%s rot" % [first, next])
			assert_gte(seam["lowest_y"], FLOOR_LIMIT, "shelltick %s->%s floor" % [first, next])

	var first_nip: Vector3 = _sample_at_strike(creature, model, model._body, &"nip")
	var second_nip: Vector3 = _sample_at_strike(creature, model, model._body, &"nip")

	assert_lt(first_nip.x * second_nip.x, 0.0, "shelltick nip alternates side")

	var max_slip: float = _measure_foot_slip(creature, model, model._thighs, model._shins, 8)

	assert_lt(max_slip, 0.015, "shelltick planted feet do not slide")

	creature._artist._begin(&"leg_rake")
	creature._artist._pace = 1.0
	var saw_right: bool = false
	var saw_left: bool = false

	for _tick in 70:
		creature._artist.act(STEP)
		model.pose(STEP)
		if model._ribbons.size() >= 1 and model._ribbons[0] != null:
			saw_right = saw_right or model._ribbons[0].is_cutting_now()
		if model._ribbons.size() >= 2 and model._ribbons[1] != null:
			saw_left = saw_left or model._ribbons[1].is_cutting_now()

	assert_true(saw_right and saw_left, "shelltick leg_rake draws both claw arc ribbons")
	gut.p(
		(
			"Shelltick chains: worst_pos=%.4f m worst_rot=%.3f rad lowest_y=%.4f slip=%.4f"
			% [worst_pos, worst_rot, lowest, max_slip]
		)
	)


func _spawn_awake_lockjaw() -> Creature:
	var creature: Creature = _spawn(Creature.Species.LOCKJAW, LockjawTactics.new())
	var tactics: LockjawTactics = creature.tactics as LockjawTactics
	var model: LockjawModel = creature._body._model as LockjawModel

	tactics.is_asleep = false
	for _tick in 25:
		model.pose(STEP)

	return creature


func _spawn_ground_shelltick(blood: float) -> Creature:
	var tactics: ShelltickTactics = ShelltickTactics.new()

	tactics.perch = 0.0
	tactics.step = ShelltickTactics.Step.WALK
	tactics.blood = blood

	var creature: Creature = _spawn(Creature.Species.SHELLTICK, tactics)
	var model: ShelltickModel = creature._body._model as ShelltickModel

	for _tick in 20:
		model.pose(STEP)

	return creature


func _spawn(species: Creature.Species, tactics: ArmorTactics = null) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.tactics = tactics
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	creature.seed_random(13)
	add_child_autofree(creature)
	creature.set_physics_process(false)
	creature._mood = Creature.Mood.HUNT

	return creature


func _sweep_move(
	creature: Creature, model: ArtModel, body_node: Node3D, move: StringName
) -> Dictionary:
	creature.global_position = Vector3.ZERO
	creature.global_rotation = Vector3.ZERO
	creature._artist.drop()
	creature._body._lift.transform = Transform3D.IDENTITY

	for _idle in 12:
		model.pose(STEP)

	creature._artist._chain = 0
	creature._artist._begin(move)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true

	var lowest_y: float = INF
	var lowest_part: String = ""
	var max_speed: float = 0.0
	var prev_pos: Vector3 = _body_in_creature(creature, body_node).origin
	var min_p: Vector3 = prev_pos
	var max_p: Vector3 = prev_pos
	var rest_q: Quaternion = (
		_body_in_creature(creature, body_node).basis.orthonormalized().get_rotation_quaternion()
	)
	var max_rot: float = 0.0

	for _tick in 220:
		if not creature._artist.is_busy():
			break

		creature._artist.act(STEP)
		model.pose(STEP)

		var xform: Transform3D = _body_in_creature(creature, body_node)
		var speed: float = xform.origin.distance_to(prev_pos) / STEP

		prev_pos = xform.origin
		max_speed = maxf(max_speed, speed)
		min_p = min_p.min(xform.origin)
		max_p = max_p.max(xform.origin)
		max_rot = maxf(
			max_rot, rest_q.angle_to(xform.basis.orthonormalized().get_rotation_quaternion())
		)

		var low: Array = _lowest_mesh_info(creature, model)

		if low[0] < lowest_y:
			lowest_y = low[0]
			lowest_part = low[1]

	return {
		"lowest_y": lowest_y,
		"lowest_part": lowest_part,
		"max_speed": max_speed,
		"pos_span": (max_p - min_p).length(),
		"rot_span": max_rot,
	}


func _sweep_chain(
	creature: Creature, model: ArtModel, body_node: Node3D, first: StringName, next: StringName
) -> Dictionary:
	creature.global_position = Vector3.ZERO
	creature.global_rotation = Vector3.ZERO
	creature._artist.drop()
	creature._body._lift.transform = Transform3D.IDENTITY

	for _idle in 10:
		model.pose(STEP)

	creature._artist._chain = 0
	creature._artist._begin(first)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true

	var info: Dictionary = creature._artist._moves[first]
	var link_at: float = (
		(info["strikes"][-1].x if not info["strikes"].is_empty() else info["recover"])
		+ info.get("carry", CreatureArtist.CARRY)
	)
	var lowest_y: float = INF

	for _tick in 220:
		if not creature._artist.is_busy() or creature._artist._clock >= link_at:
			break

		creature._artist.act(STEP)
		model.pose(STEP)
		lowest_y = minf(lowest_y, _lowest_mesh_y(creature, model))

	var before: Transform3D = _body_in_creature(creature, body_node)
	var before_q: Quaternion = before.basis.orthonormalized().get_rotation_quaternion()

	creature._artist._begin(next)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true
	creature._artist.act(STEP)
	model.pose(STEP)

	var after: Transform3D = _body_in_creature(creature, body_node)
	var seam_pos: float = before.origin.distance_to(after.origin)
	var seam_rot: float = before_q.angle_to(after.basis.orthonormalized().get_rotation_quaternion())

	lowest_y = minf(lowest_y, _lowest_mesh_y(creature, model))

	for _tick in 25:
		if not creature._artist.is_busy():
			break

		creature._artist.act(STEP)
		model.pose(STEP)
		lowest_y = minf(lowest_y, _lowest_mesh_y(creature, model))

	return {"seam_pos": seam_pos, "seam_rot": seam_rot, "lowest_y": lowest_y}


func _sample_at_strike(
	creature: Creature, model: ArtModel, body_node: Node3D, move: StringName
) -> Vector3:
	creature._artist.drop()
	creature._body._lift.transform = Transform3D.IDENTITY

	for _idle in 8:
		model.pose(STEP)

	creature._artist._chain = 0
	creature._artist._begin(move)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true

	var hit_at: float = creature._artist._strikes()[0].x

	for _tick in 120:
		creature._artist.act(STEP)
		model.pose(STEP)

		if creature._artist._clock >= hit_at - STEP * 0.5:
			var xform: Transform3D = _body_in_creature(creature, body_node)

			return Vector3(xform.basis.get_euler().y, xform.origin.y, xform.origin.z)

	return Vector3.ZERO


func _measure_foot_slip(
	creature: Creature, model: ArtModel, thighs: Array[Node3D], shins: Array[Node3D], count: int
) -> float:
	creature.global_position = Vector3.ZERO
	creature.global_rotation = Vector3.ZERO
	creature._artist.drop()
	creature._body._lift.transform = Transform3D.IDENTITY

	for _idle in 10:
		model.pose(STEP)

	var prev: PackedVector3Array = PackedVector3Array()

	prev.resize(count)

	for i in count:
		prev[i] = _tip_world(shins[i])

	var max_slip: float = 0.0

	for _tick in 36:
		creature.global_position.z += 2.2 * STEP
		model.pose(STEP)

		for i in count:
			if not thighs[i].visible:
				continue

			var now: Vector3 = _tip_world(shins[i])

			if now.y < 0.024 and prev[i].y < 0.024:
				max_slip = maxf(max_slip, Vector2(now.x - prev[i].x, now.z - prev[i].z).length())

			prev[i] = now

	return max_slip


func _tip_world(shin: Node3D) -> Vector3:
	var piece: MeshInstance3D = shin.get_child(0) as MeshInstance3D
	var verts: PackedVector3Array = _mesh_verts(piece.mesh)
	var low_y: float = INF
	var tip: Vector3 = Vector3.ZERO

	for v in verts:
		var w: Vector3 = piece.global_transform * v

		if w.y < low_y:
			low_y = w.y
			tip = w

	return tip


func _body_in_creature(creature: Creature, body_node: Node3D) -> Transform3D:
	return creature._body.global_transform.affine_inverse() * body_node.global_transform


func _lowest_mesh_y(creature: Creature, model: Node3D) -> float:
	return _lowest_mesh_info(creature, model)[0]


func _lowest_mesh_info(creature: Creature, model: Node3D) -> Array:
	var body_inv: Transform3D = creature._body.global_transform.affine_inverse()
	var lowest: float = INF
	var part: String = ""

	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D

		if mi == null or mi is BladeTrail or not mi.is_visible_in_tree() or mi.mesh == null:
			continue

		var to_body: Transform3D = body_inv * mi.global_transform

		for v in _mesh_verts(mi.mesh):
			var y: float = (to_body * v).y

			if y < lowest:
				lowest = y
				part = mi.mesh.resource_name if not mi.mesh.resource_name.is_empty() else mi.name

	return [lowest, part]


func _mesh_verts(mesh: Mesh) -> PackedVector3Array:
	if not _verts_by_mesh.has(mesh):
		var pts: PackedVector3Array = PackedVector3Array()

		for s in mesh.get_surface_count():
			pts.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])

		_verts_by_mesh[mesh] = pts

	return _verts_by_mesh[mesh]
