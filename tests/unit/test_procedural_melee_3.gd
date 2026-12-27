extends GutTest
## Varredura a 60 Hz dos golpes corpo a corpo da Entrega 3 (Delvemaw e Hoarskull): folga de piso
## das malhas acima do solo, velocidade contínua sem salto nas emendas (then/chain), alternância
## de lado/altura ao repetir o mesmo movimento, rastros em arco e preservação de muzzle()/tiros.

const STEP: float = 1.0 / 60.0
const FLOOR_LIMIT: float = -0.015
const MAX_BODY_SPEED: float = 20.0
const MAX_SEAM_POS: float = 0.09
const MAX_SEAM_ROT: float = 0.38

var _prey: Node3D
var _verts_by_mesh: Dictionary = {}


func before_each() -> void:
	_prey = Node3D.new()
	_prey.position = Vector3(0.0, 0.0, 2.6)
	add_child_autofree(_prey)


func test_delvemaw_every_melee_move_is_dynamic_and_continuous() -> void:
	var creature: Creature = _spawn(Creature.Species.DELVEMAW)
	var model: DelvemawModel = creature._body._model as DelvemawModel
	var peak_head_speed: float = 0.0

	for _rise in 30:
		model.pose(STEP)

	for move: StringName in WormArts.DELVEMAW["moves"]:
		if move == &"spew":
			continue

		var stats: Dictionary = _sweep_delvemaw_move(creature, model, move)

		peak_head_speed = maxf(peak_head_speed, stats["max_head_speed"])
		assert_gt(stats["head_span"], 0.45, "delvemaw %s moves head dynamically" % move)
		assert_lt(stats["max_head_speed"], 36.0, "delvemaw %s no single-frame head pop" % move)

	gut.p("Delvemaw moves: peak_head_speed=%.2f m/s" % peak_head_speed)


func test_delvemaw_chains_alternation_and_jaw_ribbon() -> void:
	var creature: Creature = _spawn(Creature.Species.DELVEMAW)
	var model: DelvemawModel = creature._body._model as DelvemawModel
	var worst_jump: float = 0.0

	for _rise in 30:
		model.pose(STEP)

	for first: StringName in WormArts.DELVEMAW["moves"]:
		if first == &"spew":
			continue

		for next: StringName in WormArts.DELVEMAW["moves"][first].get("then", []):
			if next == &"spew":
				continue

			var jump: float = _sweep_delvemaw_chain(creature, model, first, next)

			worst_jump = maxf(worst_jump, jump)
			assert_lt(jump, 0.35, "delvemaw %s->%s head seam" % [first, next])

	var first_snap: Vector3 = _sample_delvemaw_head(creature, model, &"snap")
	var second_snap: Vector3 = _sample_delvemaw_head(creature, model, &"snap")

	assert_lt(first_snap.x * second_snap.x, 0.0, "delvemaw snap alternates lateral side")

	creature._artist._begin(&"scythe")
	creature._artist._pace = 1.0
	var saw_ribbon: bool = false

	for _tick in 70:
		creature._artist.act(STEP)
		model.pose(STEP)
		if not model._ribbons.is_empty() and model._ribbons[0] != null:
			saw_ribbon = saw_ribbon or model._ribbons[0].is_cutting_now()

	assert_true(saw_ribbon, "delvemaw scythe draws jaw arc ribbon")
	gut.p("Delvemaw chains: worst_head_seam=%.4f m ribbon=%s" % [worst_jump, saw_ribbon])


func test_hoarskull_every_melee_move_clears_floor_and_moves_whole_body() -> void:
	var creature: Creature = _spawn(Creature.Species.HOARSKULL)
	var model: HoarskullModel = creature._body._model as HoarskullModel
	var lowest_all: float = INF
	var peak_speed_all: float = 0.0

	for move: StringName in HoarArts.HOARSKULL["moves"]:
		if move == &"volley":
			continue

		var stats: Dictionary = _sweep_hoarskull_move(creature, model, move)

		lowest_all = minf(lowest_all, stats["lowest_y"])
		peak_speed_all = maxf(peak_speed_all, stats["max_speed"])
		assert_gte(
			stats["lowest_y"],
			FLOOR_LIMIT,
			"hoarskull %s floor (%s)" % [move, stats["lowest_part"]]
		)
		assert_lt(stats["max_speed"], MAX_BODY_SPEED, "hoarskull %s body speed" % move)
		assert_gt(stats["rot_span"] + stats["pos_span"], 0.35, "hoarskull %s moves body" % move)

	gut.p("Hoarskull moves: lowest_y=%.4f peak_speed=%.2f m/s" % [lowest_all, peak_speed_all])


func test_hoarskull_chains_alternation_and_ribbons() -> void:
	var creature: Creature = _spawn(Creature.Species.HOARSKULL)
	var model: HoarskullModel = creature._body._model as HoarskullModel
	var worst_pos: float = 0.0
	var worst_rot: float = 0.0
	var lowest: float = INF

	for first: StringName in HoarArts.HOARSKULL["moves"]:
		if first == &"volley":
			continue

		for next: StringName in HoarArts.HOARSKULL["moves"][first].get("then", []):
			if next == &"volley":
				continue

			var seam: Dictionary = _sweep_hoarskull_chain(creature, model, first, next)

			worst_pos = maxf(worst_pos, seam["seam_pos"])
			worst_rot = maxf(worst_rot, seam["seam_rot"])
			lowest = minf(lowest, seam["lowest_y"])
			assert_lt(seam["seam_pos"], MAX_SEAM_POS, "hoarskull %s->%s pos" % [first, next])
			assert_lt(seam["seam_rot"], MAX_SEAM_ROT, "hoarskull %s->%s rot" % [first, next])
			assert_gte(seam["lowest_y"], FLOOR_LIMIT, "hoarskull %s->%s floor" % [first, next])

	var first_cleave: float = _sample_hoarskull_yaw(creature, model, &"cleave")
	var second_cleave: float = _sample_hoarskull_yaw(creature, model, &"cleave")

	assert_lt(first_cleave * second_cleave, 0.0, "hoarskull cleave alternates slash side")

	creature._artist._begin(&"cleave")
	creature._artist._pace = 1.0
	var saw_blade: bool = false

	for _tick in 60:
		creature._artist.act(STEP)
		model.pose(STEP)
		if not model._ribbons.is_empty() and model._ribbons[0] != null:
			saw_blade = saw_blade or model._ribbons[0].is_cutting_now()

	assert_true(saw_blade, "hoarskull cleave draws ice blade ribbon")

	creature._artist._begin(&"halo")
	creature._artist._pace = 1.0
	var saw_halo: bool = false

	for _tick in 55:
		creature._artist.act(STEP)
		model.pose(STEP)
		if model._ribbons.size() >= 2 and model._ribbons[1] != null:
			saw_halo = saw_halo or model._ribbons[1].is_cutting_now()

	assert_true(saw_halo, "hoarskull halo draws frost ring ribbons")
	gut.p(
		"Hoarskull chains: worst_pos=%.4f m worst_rot=%.3f rad lowest_y=%.4f blade=%s halo=%s"
		% [worst_pos, worst_rot, lowest, saw_blade, saw_halo]
	)


func _spawn(species: Creature.Species) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	creature.seed_random(23)
	add_child_autofree(creature)
	creature.set_physics_process(false)
	creature._mood = Creature.Mood.HUNT

	return creature


func _sweep_delvemaw_move(
	creature: Creature, model: DelvemawModel, move: StringName
) -> Dictionary:
	creature.global_position = Vector3.ZERO
	creature.global_rotation = Vector3.ZERO
	creature._artist.drop()
	for _idle in 15:
		model.pose(STEP)

	creature._artist._chain = 0
	creature._artist._begin(move)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true

	var prev: Vector3 = _head_in_creature(creature, model)
	var min_p: Vector3 = prev
	var max_p: Vector3 = prev
	var max_speed: float = 0.0

	for _tick in 220:
		if not creature._artist.is_busy():
			break

		creature._artist.act(STEP)
		model.pose(STEP)

		var now: Vector3 = _head_in_creature(creature, model)

		max_speed = maxf(max_speed, now.distance_to(prev) / STEP)
		min_p = min_p.min(now)
		max_p = max_p.max(now)
		prev = now

	return {"head_span": (max_p - min_p).length(), "max_head_speed": max_speed}


func _sweep_delvemaw_chain(
	creature: Creature, model: DelvemawModel, first: StringName, next: StringName
) -> float:
	creature.global_position = Vector3.ZERO
	creature.global_rotation = Vector3.ZERO
	creature._artist.drop()
	for _idle in 15:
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

	for _tick in 220:
		if not creature._artist.is_busy() or creature._artist._clock >= link_at:
			break

		creature._artist.act(STEP)
		model.pose(STEP)

	var before: Vector3 = _head_in_creature(creature, model)

	creature._artist._begin(next)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true
	creature._artist.act(STEP)
	model.pose(STEP)

	return before.distance_to(_head_in_creature(creature, model))


func _sample_delvemaw_head(
	creature: Creature, model: DelvemawModel, move: StringName
) -> Vector3:
	creature._artist.drop()
	for _idle in 12:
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
			return _head_in_creature(creature, model)

	return Vector3.ZERO


func _head_in_creature(creature: Creature, model: DelvemawModel) -> Vector3:
	return creature._body.global_transform.affine_inverse() * model.muzzle()


func _sweep_hoarskull_move(
	creature: Creature, model: HoarskullModel, move: StringName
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
	var prev_pos: Vector3 = _body_in_creature(creature, model._body).origin
	var min_p: Vector3 = prev_pos
	var max_p: Vector3 = prev_pos
	var rest_q: Quaternion = model._skull.basis.orthonormalized().get_rotation_quaternion()
	var max_rot: float = 0.0

	for _tick in 220:
		if not creature._artist.is_busy():
			break

		creature._artist.act(STEP)
		model.pose(STEP)

		var xform: Transform3D = _body_in_creature(creature, model._body)

		max_speed = maxf(max_speed, xform.origin.distance_to(prev_pos) / STEP)
		prev_pos = xform.origin
		min_p = min_p.min(xform.origin)
		max_p = max_p.max(xform.origin)
		max_rot = maxf(
			max_rot,
			rest_q.angle_to(model._skull.basis.orthonormalized().get_rotation_quaternion())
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


func _sweep_hoarskull_chain(
	creature: Creature, model: HoarskullModel, first: StringName, next: StringName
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
		lowest_y = minf(lowest_y, _lowest_mesh_info(creature, model)[0])

	var before: Transform3D = _body_in_creature(creature, model._body)
	var before_q: Quaternion = model._skull.basis.orthonormalized().get_rotation_quaternion()

	creature._artist._begin(next)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true
	creature._artist.act(STEP)
	model.pose(STEP)

	var after: Transform3D = _body_in_creature(creature, model._body)
	var seam_pos: float = before.origin.distance_to(after.origin)
	var seam_rot: float = before_q.angle_to(
		model._skull.basis.orthonormalized().get_rotation_quaternion()
	)

	lowest_y = minf(lowest_y, _lowest_mesh_info(creature, model)[0])

	for _tick in 25:
		if not creature._artist.is_busy():
			break

		creature._artist.act(STEP)
		model.pose(STEP)
		lowest_y = minf(lowest_y, _lowest_mesh_info(creature, model)[0])

	return {"seam_pos": seam_pos, "seam_rot": seam_rot, "lowest_y": lowest_y}


func _sample_hoarskull_yaw(
	creature: Creature, model: HoarskullModel, move: StringName
) -> float:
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
			return model._skull.basis.orthonormalized().get_euler().y

	return 0.0


func _body_in_creature(creature: Creature, body_node: Node3D) -> Transform3D:
	return creature._body.global_transform.affine_inverse() * body_node.global_transform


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
