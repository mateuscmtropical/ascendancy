extends GutTest
## Varredura a 60 Hz dos golpes corpo a corpo da Entrega 2 (Linkmite e Gloamwing): altura mínima
## de cada malha, velocidade máxima do corpo sem salto nas emendas (then/chain), alternância de
## lado e altura ao repetir o mesmo movimento e rastros em arco nas pontas que cortam.

const STEP: float = 1.0 / 60.0
const FLOOR_LIMIT: float = -0.015
const MAX_BODY_SPEED: float = 18.0
const MAX_SEAM_POS: float = 0.09
const MAX_SEAM_ROT: float = 0.38

var _prey: Node3D
var _verts_by_mesh: Dictionary = {}


func before_each() -> void:
	_prey = Node3D.new()
	_prey.position = Vector3(0.0, 0.0, 2.2)
	add_child_autofree(_prey)


func test_linkmite_every_move_clears_floor_and_moves_whole_body() -> void:
	var creature: Creature = _spawn(Creature.Species.LINKMITE, LinkmiteTactics.new())
	var model: LinkmiteModel = creature._body._model as LinkmiteModel
	var lowest_all: float = INF
	var peak_speed_all: float = 0.0

	for move: StringName in ShellArts.LINKMITE["moves"]:
		var stats: Dictionary = _sweep_move(creature, model, model._wheel, move)

		lowest_all = minf(lowest_all, stats["lowest_y"])
		peak_speed_all = maxf(peak_speed_all, stats["max_speed"])
		assert_gte(
			stats["lowest_y"], FLOOR_LIMIT, "linkmite %s floor (%s)" % [move, stats["lowest_part"]]
		)
		assert_lt(stats["max_speed"], MAX_BODY_SPEED, "linkmite %s body speed" % move)
		assert_gt(stats["rot_span"] + stats["pos_span"], 0.2, "linkmite %s moves body" % move)

	gut.p("Linkmite moves: lowest_y=%.4f peak_speed=%.2f m/s" % [lowest_all, peak_speed_all])


func test_linkmite_chains_alternation_and_ribbons() -> void:
	var creature: Creature = _spawn(Creature.Species.LINKMITE, LinkmiteTactics.new())
	var model: LinkmiteModel = creature._body._model as LinkmiteModel
	var worst_pos: float = 0.0
	var worst_rot: float = 0.0
	var lowest: float = INF

	for first: StringName in ShellArts.LINKMITE["moves"]:
		for next: StringName in ShellArts.LINKMITE["moves"][first].get("then", []):
			var seam: Dictionary = _sweep_chain(creature, model, model._wheel, first, next)

			worst_pos = maxf(worst_pos, seam["seam_pos"])
			worst_rot = maxf(worst_rot, seam["seam_rot"])
			lowest = minf(lowest, seam["lowest_y"])
			assert_lt(seam["seam_pos"], MAX_SEAM_POS, "linkmite %s->%s pos" % [first, next])
			assert_lt(seam["seam_rot"], MAX_SEAM_ROT, "linkmite %s->%s rot" % [first, next])
			assert_gte(seam["lowest_y"], FLOOR_LIMIT, "linkmite %s->%s floor" % [first, next])

	var first_bite: Vector3 = _sample_at_strike(creature, model, model._wheel, &"mandibles")
	var second_bite: Vector3 = _sample_at_strike(creature, model, model._wheel, &"mandibles")

	assert_lt(first_bite.x * second_bite.x, 0.0, "linkmite mandibles alternates side")

	creature._artist._begin(&"tail_lash")
	creature._artist._pace = 1.0
	var saw_tail: bool = false

	for _tick in 60:
		creature._artist.act(STEP)
		model.pose(STEP)
		if model._ribbons.size() >= 2 and model._ribbons[1] != null:
			saw_tail = saw_tail or model._ribbons[1].is_cutting_now()

	assert_true(saw_tail, "linkmite tail_lash draws tail arc ribbon")
	gut.p(
		(
			"Linkmite chains: worst_pos=%.4f m worst_rot=%.3f rad lowest_y=%.4f tail_ribbon=%s"
			% [worst_pos, worst_rot, lowest, saw_tail]
		)
	)


func test_gloamwing_every_move_clears_floor_and_moves_whole_body() -> void:
	var creature: Creature = _spawn(Creature.Species.GLOAMWING)
	var model: GloamwingModel = creature._body._model as GloamwingModel
	var lowest_all: float = INF
	var peak_speed_all: float = 0.0

	for move: StringName in WingArts.GLOAMWING["moves"]:
		var stats: Dictionary = _sweep_move(creature, model, model._body, move)

		lowest_all = minf(lowest_all, stats["lowest_y"])
		peak_speed_all = maxf(peak_speed_all, stats["max_speed"])
		assert_gte(
			stats["lowest_y"], FLOOR_LIMIT, "gloamwing %s floor (%s)" % [move, stats["lowest_part"]]
		)
		assert_lt(stats["max_speed"], MAX_BODY_SPEED, "gloamwing %s body speed" % move)
		assert_gt(stats["rot_span"] + stats["pos_span"], 0.35, "gloamwing %s moves body" % move)

	gut.p("Gloamwing moves: lowest_y=%.4f peak_speed=%.2f m/s" % [lowest_all, peak_speed_all])


func test_gloamwing_chains_alternation_and_ribbons() -> void:
	var creature: Creature = _spawn(Creature.Species.GLOAMWING)
	var model: GloamwingModel = creature._body._model as GloamwingModel
	var worst_pos: float = 0.0
	var worst_rot: float = 0.0
	var lowest: float = INF

	for first: StringName in WingArts.GLOAMWING["moves"]:
		for next: StringName in WingArts.GLOAMWING["moves"][first].get("then", []):
			var seam: Dictionary = _sweep_chain(creature, model, model._body, first, next)

			worst_pos = maxf(worst_pos, seam["seam_pos"])
			worst_rot = maxf(worst_rot, seam["seam_rot"])
			lowest = minf(lowest, seam["lowest_y"])
			assert_lt(seam["seam_pos"], MAX_SEAM_POS, "gloamwing %s->%s pos" % [first, next])
			assert_lt(seam["seam_rot"], MAX_SEAM_ROT, "gloamwing %s->%s rot" % [first, next])
			assert_gte(seam["lowest_y"], FLOOR_LIMIT, "gloamwing %s->%s floor" % [first, next])

	var first_swoop: Vector3 = _sample_at_strike(creature, model, model._body, &"swoop")
	var second_swoop: Vector3 = _sample_at_strike(creature, model, model._body, &"swoop")

	assert_lt(first_swoop.x * second_swoop.x, 0.0, "gloamwing swoop alternates bank/yaw side")

	creature._artist._begin(&"wing_clap")
	creature._artist._pace = 1.0
	var saw_wing: bool = false

	for _tick in 50:
		creature._artist.act(STEP)
		model.pose(STEP)
		if not model._ribbons.is_empty() and model._ribbons[0] != null:
			saw_wing = saw_wing or model._ribbons[0].is_cutting_now()

	assert_true(saw_wing, "gloamwing wing_clap draws wing arc ribbons")

	creature._artist._begin(&"rake")
	creature._artist._pace = 1.0
	var saw_claw: bool = false

	for _tick in 65:
		creature._artist.act(STEP)
		model.pose(STEP)
		if model._ribbons.size() >= 3 and model._ribbons[2] != null:
			saw_claw = saw_claw or model._ribbons[2].is_cutting_now()

	assert_true(saw_claw, "gloamwing rake draws claw arc ribbons")
	gut.p(
		(
			"Gloamwing chains: worst_pos=%.4f m worst_rot=%.3f rad lowest_y=%.4f wing=%s claw=%s"
			% [worst_pos, worst_rot, lowest, saw_wing, saw_claw]
		)
	)


func _spawn(species: Creature.Species, tactics: ArmorTactics = null) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.tactics = tactics
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	creature.seed_random(17)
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
		lowest_y = minf(lowest_y, _lowest_mesh_info(creature, model)[0])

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

	lowest_y = minf(lowest_y, _lowest_mesh_info(creature, model)[0])

	for _tick in 25:
		if not creature._artist.is_busy():
			break

		creature._artist.act(STEP)
		model.pose(STEP)
		lowest_y = minf(lowest_y, _lowest_mesh_info(creature, model)[0])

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
