extends GutTest
## Carga dos pedaços do mundo gerado em volta de um foco (features/wilds/wilds_streamer.gd).

const WORLD_SEED: int = 4242
const VIEW_RADIUS: int = 2
const SETTLE_SECONDS: float = 20.0
const RAY_REACH: float = 50.0
const GROUND_TOLERANCE: float = 0.3

var _streamer: WildsStreamer
var _focus: Node3D
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_focus = add_child_autoqfree(Node3D.new())
	_streamer.view_radius = VIEW_RADIUS
	_streamer.open_world(WORLD_SEED)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_focus.global_position = _spawn
	_streamer.focus = _focus
	_streamer.load_around(_spawn)


func test_player_is_born_with_solid_ground_under_the_feet() -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_spawn + Vector3.UP * RAY_REACH, _spawn + Vector3.DOWN * RAY_REACH
	)
	var hit: Dictionary

	await wait_physics_frames(2)

	hit = _streamer.get_world_3d().direct_space_state.intersect_ray(query)

	assert_false(hit.is_empty(), "o chão do nascimento tem colisão")
	assert_almost_eq(hit.get("position", Vector3.INF).y, _spawn.y, GROUND_TOLERANCE)


func test_every_chunk_in_reach_ends_up_loaded() -> void:
	var side: int = VIEW_RADIUS * 2 + 1

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	assert_eq(_streamer.loaded_chunk_count(), side * side)
	assert_eq(_streamer.complete_rings(), VIEW_RADIUS)


func test_chunks_left_behind_are_dropped() -> void:
	var side: int = VIEW_RADIUS * 2 + 1

	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	_focus.global_position += Vector3(WildsChunk.SIZE * (side + 2), 0.0, 0.0)

	await wait_process_frames(2)
	await wait_until(_streamer.is_settled, SETTLE_SECONDS)

	assert_eq(_streamer.loaded_chunk_count(), side * side)
	assert_true(is_nan(_streamer.height_at(_spawn.x, _spawn.z)), "o pedaço antigo foi solto")
