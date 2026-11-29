extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const COTTAGE: PackedScene = preload("res://art/destruction/cottage.gltf")

var _material: StandardMaterial3D = StandardMaterial3D.new()
var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	# Dois quadros de processo garantem que a fila de queue_free() rode antes da checagem
	# de órfãos do GUT.
	await get_tree().process_frame
	await get_tree().process_frame


func test_broken_crate_and_ruin_rebuild_whole_after_regrow_time() -> void:
	var crate: WoodenCrate = WoodenCrate.new()
	var gate: BlockRuin = BlockRuin.new()
	var cottage: FracturedBuilding = FracturedBuilding.new()
	var crate_total: int
	var gate_total: int
	var front_wall: Node3D
	var rebuilt_front_wall: Node3D

	crate.regrow_seconds = 0.12
	crate.appear_seconds = 0.02
	gate.plan = BlockRuin.Plan.GATE
	gate.position = Vector3(12.0, 0.0, 0.0)
	gate.regrow_seconds = 0.12
	gate.appear_seconds = 0.02
	cottage.model = COTTAGE
	cottage.position = Vector3(-12.0, 0.0, 0.0)
	cottage.regrow_seconds = 0.12
	cottage.appear_seconds = 0.02
	_stage.add_child(crate)
	_stage.add_child(gate)
	_stage.add_child(cottage)
	await _settle()

	crate_total = _piece_count(crate)
	gate_total = _piece_count(gate)
	front_wall = cottage.find_child("Section_PLASTER_FrontWall", true, false)

	Destruction.strike(Impact.new(Vector3(0.0, 0.45, -0.5), Vector3.BACK, 0.8, 100.0), _stage)
	Destruction.strike(Impact.new(Vector3(12.0, 1.0, -0.5), Vector3.BACK, 2.0, 1200.0), _stage)
	Destruction.strike(Impact.new(Vector3(-10.8, 1.4, 2.6), Vector3.FORWARD, 1.5, 900.0), _stage)

	assert_true(crate.is_damaged())
	assert_true(gate.is_damaged())
	assert_false(_whole_of(front_wall).visible, "broken cottage wall shows its pieces")

	await wait_seconds(0.24)
	rebuilt_front_wall = cottage.find_child("Section_PLASTER_FrontWall", true, false)

	assert_false(crate.is_damaged(), "crate regrew after regrow_seconds")
	assert_eq(_loose_count(crate), 0)
	assert_eq(_piece_count(crate), crate_total)
	assert_false(gate.is_damaged(), "ruin regrew after regrow_seconds")
	assert_eq(_loose_count(gate), 0)
	assert_eq(_piece_count(gate), gate_total)
	assert_false(cottage.is_damaged(), "fractured building regrew after regrow_seconds")
	assert_eq(_loose_count(cottage), 0)
	assert_true(_whole_of(rebuilt_front_wall).visible, "whole mesh is shown again")


func test_a_new_hit_restarts_the_regrow_countdown() -> void:
	var crate: WoodenCrate = WoodenCrate.new()

	crate.regrow_seconds = 0.22
	crate.appear_seconds = 0.0
	_stage.add_child(crate)
	await _settle()

	Destruction.strike(Impact.new(Vector3(0.0, 0.45, -0.45), Vector3.BACK, 0.35, 60.0), _stage)

	assert_true(crate.is_damaged())

	await wait_seconds(0.13)

	assert_true(crate.is_damaged(), "still waiting before regrow_seconds elapses")

	Destruction.strike(Impact.new(Vector3(0.0, 0.45, 0.45), Vector3.FORWARD, 0.35, 60.0), _stage)
	await wait_seconds(0.13)

	assert_true(crate.is_damaged(), "second hit restarted the countdown")

	await wait_seconds(0.16)

	assert_false(crate.is_damaged(), "rebuilds once the restarted countdown finishes")
	assert_eq(_loose_count(crate), 0)


func test_structure_waits_while_player_stands_inside_bounds() -> void:
	var player: PlayerController = _spawn_player()
	var crate: WoodenCrate = WoodenCrate.new()

	player.is_input_enabled = false
	player.global_position = Vector3(6.0, 0.0, 0.0)
	crate.regrow_seconds = 0.12
	crate.retry_seconds = 0.08
	crate.appear_seconds = 0.0
	_stage.add_child(crate)
	await _settle()

	assert_true(crate.local_bounds().has_point(Vector3(0.0, 0.45, 0.0)), "crate captured bounds")

	Destruction.strike(Impact.new(Vector3(0.0, 0.45, 0.0), Vector3.BACK, 1.5, 200.0), _stage)

	assert_true(crate.is_damaged())

	# Remove o entulho solto (como após BreakablePiece.LOOSE_SECONDS) para não empurrar o
	# jogador ao entrar no espaço onde estava o caixote.
	_clear_loose_pieces(crate)
	await get_tree().physics_frame

	player.velocity = Vector3.ZERO
	player.global_position = Vector3.ZERO
	await wait_seconds(0.24)

	assert_almost_eq(
		player.global_position.distance_to(Vector3.ZERO),
		0.0,
		0.1,
		"player remained inside the crate bounds"
	)
	assert_true(crate.is_damaged(), "waits while the player stands inside the crate bounds")

	player.velocity = Vector3.ZERO
	player.global_position = Vector3(6.0, 0.0, 0.0)
	await wait_seconds(0.18)

	assert_false(crate.is_damaged(), "rebuilds once the player leaves the bounds")
	assert_eq(_loose_count(crate), 0)


func test_crater_and_charcoal_heal_back_to_flat_after_delay() -> void:
	var ground: BlastGround = BlastGround.new()
	var fire: FireGrid = FireGrid.new()
	var fire_spot: Vector3 = Vector3(5.0, 0.0, 0.0)

	ground.size = 16.0
	ground.regrow_seconds = 0.1
	ground.heal_seconds = 0.16
	fire.ground = ground
	fire.random_seed = 7
	_stage.add_child(ground)
	_stage.add_child(fire)
	await _settle()

	ground.dig_crater(Vector3.ZERO, 2.5, 1.0)
	ground.scorch(Vector3.ZERO, 3.0, 1.0)
	ground.heat(Vector3.ZERO, 2.5, 1.0)
	fire.ignite(fire_spot, 1.5)
	fire.advance(120.0)
	await get_tree().physics_frame

	assert_lt(ground.height_at(Vector3.ZERO), -0.5, "crater is dug")
	assert_lt(_ground_collision_height(Vector3.ZERO), -0.5, "collision sank with crater")
	assert_gt(ground.burn_at(fire_spot), FireGrid.FUEL_BURN_LIMIT, "fire left charcoal")

	await wait_seconds(0.36)
	await get_tree().physics_frame

	assert_false(ground.is_damaged(), "ground finished healing")
	assert_almost_eq(ground.height_at(Vector3.ZERO), 0.0, 0.01, "crater rose back to flat")
	assert_almost_eq(
		_ground_collision_height(Vector3.ZERO), 0.0, 0.05, "collision heightmap is flat again"
	)
	assert_almost_eq(ground.burn_at(Vector3.ZERO), 0.0, 0.01, "crater scorch faded out")
	assert_almost_eq(ground.burn_at(fire_spot), 0.0, 0.01, "fire charcoal faded out")

	fire.ignite(fire_spot, 1.5)

	assert_gt(fire.burning_cell_count(), 0, "healed grass can catch fire again")

	fire.restore()


func test_restore_world_restores_everything_at_once() -> void:
	var crate: WoodenCrate = WoodenCrate.new()
	var fence: WoodenFence = WoodenFence.new()
	var gate: BlockRuin = BlockRuin.new()
	var cottage: FracturedBuilding = FracturedBuilding.new()
	var ground: BlastGround = BlastGround.new()
	var fire: FireGrid = FireGrid.new()
	var stray_piece: BreakablePiece = BreakablePiece.make_box(
		Vector3(0.5, 0.5, 0.5), Destruction.Substance.WOOD, _material
	)
	var split_piece: BreakablePiece = BreakablePiece.make_box(
		Vector3(0.4, 0.4, 0.05), Destruction.Substance.WOOD, _material
	)
	var ground_center: Vector3 = Vector3(0.0, 0.0, 12.0)
	var crate_total: int
	var rebuilt_front_wall: Node3D

	fence.position = Vector3(4.0, 0.0, 0.0)
	fence.bays = 2
	gate.plan = BlockRuin.Plan.GATE
	gate.position = Vector3(12.0, 0.0, 0.0)
	cottage.model = COTTAGE
	cottage.position = Vector3(-12.0, 0.0, 0.0)
	ground.size = 16.0
	ground.position = ground_center
	fire.ground = ground
	fire.random_seed = 7
	stray_piece.position = Vector3(0.0, 4.0, 0.0)
	_stage.add_child(crate)
	_stage.add_child(fence)
	_stage.add_child(gate)
	_stage.add_child(cottage)
	_stage.add_child(ground)
	_stage.add_child(fire)
	_stage.add_child(stray_piece)
	await _settle()

	crate_total = _piece_count(crate)
	crate.add_child(split_piece)

	Destruction.strike(Impact.new(Vector3(0.0, 0.45, -0.5), Vector3.BACK, 0.9, 100.0), _stage)
	Destruction.strike(Impact.new(Vector3(5.0, 0.6, 0.0), Vector3.BACK, 1.0, 100.0), _stage)
	Destruction.strike(Impact.new(Vector3(12.0, 1.0, -0.5), Vector3.BACK, 2.0, 1200.0), _stage)
	Destruction.strike(Impact.new(Vector3(-10.8, 1.4, 2.6), Vector3.FORWARD, 1.5, 900.0), _stage)
	stray_piece.break_free()
	ground.dig_crater(ground_center, 2.5, 1.0)
	ground.scorch(ground_center, 3.0, 1.0)
	fire.ignite(ground_center + Vector3(5.0, 0.0, 0.0), 1.5)

	assert_true(crate.is_damaged())
	assert_true(fence.is_damaged())
	assert_true(gate.is_damaged())
	assert_true(cottage.is_damaged())
	assert_gt(Destruction.loose_piece_count(), 0)
	assert_lt(ground.height_at(ground_center), -0.5)
	assert_gt(fire.burning_cell_count(), 0)

	Destruction.restore_world(get_tree())
	rebuilt_front_wall = cottage.find_child("Section_PLASTER_FrontWall", true, false)

	assert_eq(Destruction.loose_piece_count(), 0, "all loose pieces removed")
	assert_false(crate.is_damaged())
	assert_eq(_loose_count(crate), 0)
	assert_eq(_piece_count(crate), crate_total, "runtime-split pieces cleared on rebuild")
	assert_false(fence.is_damaged())
	assert_eq(_loose_count(fence), 0)
	assert_false(gate.is_damaged())
	assert_eq(_loose_count(gate), 0)
	assert_false(cottage.is_damaged())
	assert_eq(_loose_count(cottage), 0)
	assert_true(_whole_of(rebuilt_front_wall).visible, "cottage whole mesh is back")
	assert_almost_eq(ground.height_at(ground_center), 0.0, 0.01, "ground flattened immediately")
	assert_almost_eq(ground.burn_at(ground_center), 0.0, 0.01, "ground scorch cleared")
	assert_eq(fire.burning_cell_count(), 0, "all fires extinguished")


func _piece_count(holder: Node) -> int:
	return holder.find_children("*", "BreakablePiece", true, false).size()


func _loose_count(holder: Node) -> int:
	var pieces: Array[Node] = holder.find_children("*", "BreakablePiece", true, false)

	return pieces.filter(func(piece: BreakablePiece) -> bool: return piece.is_loose).size()


func _whole_of(section: Node3D) -> MeshInstance3D:
	return section.find_child("Whole_*", false, false) as MeshInstance3D


func _ground_collision_height(world_point: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		world_point + Vector3.UP * 5.0, world_point + Vector3.DOWN * 5.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _stage.get_world_3d().direct_space_state.intersect_ray(query)

	return hit.position.y


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)
	_stage.add_child(player)

	return player


func _clear_loose_pieces(holder: Node) -> void:
	for node in holder.find_children("*", "BreakablePiece", true, false):
		var piece: BreakablePiece = node as BreakablePiece

		if piece != null and piece.is_loose:
			piece.queue_free()
			piece.get_parent().remove_child(piece)


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
