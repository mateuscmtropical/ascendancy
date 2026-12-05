extends GutTest
## Onde os bichos do mundo gerado nascem: nunca colados num tronco ou pedra.

const SEED: int = 20261128
## Pedaços varridos (de 3 em 3), os mesmos de test_wilds_content.gd.
const SURVEY_SIDE: int = 12
const LONGEST_BODY: Vector3 = Vector3(0.9, 1.4, 2.2)

var _survey: Array[WildsChunk] = []


func before_all() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(SEED)

	for chunk_index in SURVEY_SIDE * SURVEY_SIDE:
		@warning_ignore("integer_division")
		var coords: Vector2i = Vector2i(chunk_index % SURVEY_SIDE, chunk_index / SURVEY_SIDE)

		_survey.append(WildsChunkBuilder.build(terrain, coords * 3))


func test_spot_free_needs_radius_plus_clearance_from_every_obstacle() -> void:
	var obstacles: PackedVector3Array = PackedVector3Array([Vector3(10.0, 0.5, 20.0)])
	var edge: float = 0.5 + WildsFauna.OBSTACLE_CLEARANCE

	assert_false(WildsFauna.is_spot_free(Vector2(10.0, 20.0), obstacles), "no meio do tronco")
	assert_false(WildsFauna.is_spot_free(Vector2(10.0 + edge - 0.1, 20.0), obstacles))
	assert_true(WildsFauna.is_spot_free(Vector2(10.0 + edge + 0.1, 20.0), obstacles))
	assert_true(WildsFauna.is_spot_free(Vector2.ZERO, PackedVector3Array()), "sem obstáculo")


func test_clearance_covers_the_turn_of_the_longest_animal() -> void:
	assert_gte(WildsFauna.OBSTACLE_CLEARANCE, FarmAnimal.swing_radius(LONGEST_BODY))


func test_herds_are_born_clear_of_every_trunk_and_rock_of_their_chunk() -> void:
	var animals: int = 0
	var crowded: Array[String] = []

	for chunk: WildsChunk in _survey:
		animals += chunk.animal_spots.size()
		crowded.append_array(_crowded_spots(chunk))

	assert_gt(animals, 20, "a varredura achou bichos")
	assert_eq(crowded, [] as Array[String], "nascem a menos de uma volta do corpo de um tronco")


## Bichos que nascem mais perto de um tronco do que o giro do corpo alcança.
func _crowded_spots(chunk: WildsChunk) -> Array[String]:
	var crowded: Array[String] = []
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var turn: float = FarmAnimal.swing_radius(LONGEST_BODY)

	for spot in chunk.animal_spots:
		var local: Vector2 = Vector2(spot.x, spot.z) - corner

		if _room_around(local, chunk.obstacles) < turn:
			crowded.append("%s %s" % [chunk.coords, spot])

	return crowded


static func _room_around(local: Vector2, obstacles: PackedVector3Array) -> float:
	var room: float = INF

	for obstacle in obstacles:
		room = minf(room, local.distance_to(Vector2(obstacle.x, obstacle.z)) - obstacle.y)

	return room


func test_chunk_world_obstacles_are_shifted_to_the_world_and_follow_what_still_stands() -> void:
	var chunk: WildsChunk = WildsChunk.new(Vector2i(2, -1))

	chunk.obstacles = PackedVector3Array([Vector3(5.0, 0.5, 7.0), Vector3(9.0, 1.0, 3.0)])
	chunk.obstacles.remove_at(1)

	assert_eq(
		chunk.world_obstacles(),
		PackedVector3Array([Vector3(2.0 * WildsChunk.SIZE + 5.0, -WildsChunk.SIZE + 7.0, 0.5)]),
		"(x, z, raio) no mundo; o tronco que caiu já não está"
	)
