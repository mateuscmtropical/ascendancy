extends GutTest
## O andar é limitado (pedido do dono): cordilheira na borda e o corpo segurado dentro.


func test_the_middle_of_the_world_has_no_edge_mountain() -> void:
	assert_eq(WildsTerrain.edge_share(0.0, 0.0), 0.0)
	assert_eq(WildsTerrain.edge_share(3000.0, -3000.0), 0.0)


func test_the_border_is_a_full_mountain_range() -> void:
	var edge: float = WildsTerrain.WORLD_HALF_SIZE

	assert_eq(WildsTerrain.edge_share(edge - 100.0, 0.0), 1.0)
	assert_eq(WildsTerrain.edge_share(0.0, -edge + 50.0), 1.0)


func test_the_border_rises_above_the_land_inside() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var edge: float = WildsTerrain.WORLD_HALF_SIZE

	assert_gt(
		terrain.smooth_height(edge - 50.0, 0.0), terrain.smooth_height(edge - 1500.0, 0.0) + 100.0
	)


func test_a_body_past_the_border_is_pulled_back_inside() -> void:
	var limit: float = WildsTerrain.WORLD_HALF_SIZE - WildsTerrain.EDGE_KEEP_OUT

	assert_eq(WildsTerrain.keep_inside(Vector2(9000.0, -9000.0)), Vector2(limit, -limit))
	assert_eq(WildsTerrain.keep_inside(Vector2(10.0, 20.0)), Vector2(10.0, 20.0))
