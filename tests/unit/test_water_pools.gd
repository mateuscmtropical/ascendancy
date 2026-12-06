extends GutTest
## Toda água do mundo entra no módulo da água: a bacia do chafariz (WaterPool) responde como o rio
## (nível, anéis no material, choque de explosão) e a nascente do rio termina redonda, como o leito.

const SEED: int = 20261128
const POOL_SPOT: Vector3 = Vector3(5000.0, 3.0, 5000.0)
const FOUNTAIN_SHADER: Shader = preload("res://art/shaders/water_fountain.gdshader")

var _terrain: WildsTerrain
var _water: WaterWorld
var _pool: WaterPool


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED)


func before_each() -> void:
	_water = WaterWorld.new()
	_water.rivers = _terrain.rivers
	add_child_autofree(_water)
	_pool = WaterPool.new()
	_pool.radius = 2.0
	_pool.surface_material = ShaderMaterial.new()
	_pool.surface_material.shader = FOUNTAIN_SHADER
	add_child_autofree(_pool)
	_pool.global_position = POOL_SPOT


func test_the_basin_has_water_level_inside_and_none_outside() -> void:
	var inside: Vector3 = POOL_SPOT + Vector3(1.5, -1.0, 0.0)
	var outside: Vector3 = POOL_SPOT + Vector3(2.5, -1.0, 0.0)

	assert_eq(_water.level_at(inside), POOL_SPOT.y)
	assert_eq(_water.level_at(outside), WildsRivers.NO_WATER)


func test_under_a_raised_bowl_the_basin_below_holds_the_water() -> void:
	var bowl: WaterPool = WaterPool.new()
	var under_the_bowl: Vector3 = POOL_SPOT + Vector3(1.0, -0.3, 0.0)

	bowl.radius = 1.5
	add_child_autofree(bowl)
	bowl.global_position = POOL_SPOT + Vector3(0.0, 2.84, 0.0)

	assert_eq(_water.level_at(under_the_bowl), POOL_SPOT.y, "a tigela de cima não afoga a bacia")
	assert_eq(
		_water.level_at(bowl.global_position + Vector3(0.5, -0.2, 0.0)), bowl.global_position.y
	)


func test_a_splash_rings_on_the_basin_surface_too() -> void:
	_water.splash_at(POOL_SPOT, 1.0)

	assert_eq(_pool.surface_material.get_shader_parameter(&"ripple_hit_count"), 1)


func test_an_explosion_by_the_fountain_shakes_its_water() -> void:
	var blast: Impact = Impact.new(POOL_SPOT + Vector3(6.0, 0.0, 0.0), Vector3.DOWN, 8.0, 3000.0)

	_water.shock_at(blast)

	assert_eq(_water.hits.count(), 1)
	assert_almost_eq(_water.hits.hit_at(0).x, POOL_SPOT.x, 0.01, "o choque cai na bacia")


func test_a_freed_basin_leaves_the_list() -> void:
	_pool.free()

	assert_eq(WaterPool.placed.size(), 0)
	assert_eq(_water.level_at(POOL_SPOT), WildsRivers.NO_WATER)


func test_the_river_source_ends_round_like_its_bed() -> void:
	var river: PackedVector3Array = _first_river()
	var source: Vector2 = Vector2(river[0].x, river[0].z)
	var back: Vector2 = (source - Vector2(river[1].x, river[1].z)).normalized()
	var chunk: WildsChunk = WildsChunkBuilder.build(
		_terrain, WildsChunk.coords_of(source.x, source.y)
	)
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var furthest_back: float = 0.0

	for vertex in chunk.water_vertices:
		var offset: Vector2 = Vector2(vertex.x, vertex.z) + corner - source

		furthest_back = maxf(furthest_back, offset.dot(back))

	assert_gt(
		furthest_back,
		WildsRivers.SOURCE_HALF_WIDTH,
		"a água passa da nascente para trás e acompanha o fim redondo do leito"
	)


func _first_river() -> PackedVector3Array:
	for offset in 9:
		@warning_ignore("integer_division")
		var region: Vector2i = Vector2i(offset % 3 - 1, offset / 3 - 1)
		var rivers: Array = _terrain.rivers.rivers_of_region(region)

		if not rivers.is_empty():
			return rivers[0]

	return PackedVector3Array()
