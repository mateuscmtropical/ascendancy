extends GutTest
## O acabamento de terra e calçamento é só cor: as grades que guiam a rota
## (trail/road/place), a mediana e a quantidade de leituras ficam intactas.

const INCLUDE: String = "res://art/shaders/wilds_ground_color.gdshaderinc"
const TRAIL_BASE_HASH: String = "f3561fbe4eaa3be0aee0394044233f9038c5d04fce0f9bf6f16f5893dc0186e5"
const ROAD_BASE_HASH: String = "88e5e47c2f2ae5629f16c71ddb2c58fd3083c408bb917a28e2290e359a5f553a"
const SEED: int = 20261128


func test_route_decoders_remain_bit_identical_to_the_r3_base() -> void:
	var code: String = FileAccess.get_file_as_string(INCLUDE)

	assert_eq(_section(code, "vec4 trail_at(").sha256_text(), TRAIL_BASE_HASH)
	assert_eq(_section(code, "vec4 road_at(").sha256_text(), ROAD_BASE_HASH)
	assert_string_contains(code, "if (road.r < ROAD_REACH)")
	assert_string_contains(code, "if (road.a > 0.5 && road.b < paving_until)")


func test_road_and_street_do_not_add_texture_reads() -> void:
	var code: String = FileAccess.get_file_as_string(INCLUDE)
	var road: String = _section(code, "vec3 apply_road(")
	var street: String = _section(code, "vec3 apply_street(")

	assert_eq(road.count("texture("), 0)
	assert_eq(street.count("texture("), 1)
	for section: String in [road, street]:
		assert_eq(section.count("textureLod("), 0)
		assert_eq(section.count("texelFetch("), 0)
		assert_eq(section.count("fwidth("), 0)
		assert_string_contains(section, "max(road_footprint.x, road_footprint.y)")
		assert_string_contains(section, "smoothstep(0.1, 0.45, footprint)")
	assert_string_contains(street, "texture(place_paving, world_xz * place_paving_scale)")
	assert_eq(code.count("fwidth(road.rg)"), 1)
	assert_lt(code.find("fwidth(road.rg)"), code.find("if (road.r < ROAD_REACH)"))
	assert_string_contains(code, "mid_mottle, fine, road_footprint);")
	assert_string_contains(road, "paving_until")
	assert_string_contains(road, "strip_from")
	assert_string_contains(road, "rut_offset")


func test_actual_barrows_grassy_median_and_two_lanes_still_exist() -> void:
	var trails: WildsTrails = WildsTrails.of_floor(1, SEED)
	var points: PackedVector2Array = trails.points_of("Barrow Road")
	var center: Vector2 = points[130]
	var along: Vector2 = (points[133] - points[127]).normalized()
	var side: Vector2 = along.orthogonal()
	var median: Vector3 = trails.spot_at(center.x, center.y)
	var left: Vector2 = center - side * 5.0
	var right: Vector2 = center + side * 5.0
	var outside: Vector2 = center + side * 14.0

	assert_gt(median.x, 0.0, "a faixa central continua sendo relva")
	assert_lt(trails.spot_at(left.x, left.y).x, 0.0, "pista esquerda")
	assert_lt(trails.spot_at(right.x, right.y).x, 0.0, "pista direita")
	assert_gt(trails.spot_at(outside.x, outside.y).x, 0.0)


func test_real_hub_trail_and_paved_square_keep_their_map_codes() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(SEED, 0, WildsClearing.hub_default())
	var farm: Vector3 = terrain.clearing.road_map.spot_at(198.0, 31.5)
	var trails: WildsTrails = terrain.clearing.trails
	var trail: Vector2 = trails.points_of("North Road")[40]
	var track: Vector2 = trails.points_of("Camp Track 2")[14]
	var village: WildsPlace

	assert_lt(farm.x, 0.0)
	assert_gt(farm.z, 40.0, "a estrada da fazenda já saiu do trecho de lajes")
	assert_lt(trails.spot_at(trail.x, trail.y).x, 0.0)
	assert_lt(trails.spot_at(track.x, track.y).x, 0.0)

	for place: WildsPlace in terrain.clearing.pads.places:
		if place.name == "West village":
			village = place
			break

	assert_not_null(village)

	if village != null:
		var square: Vector3 = village.layout.street_map.spot_at(village.center.x, village.center.y)
		assert_lt(square.x, 0.0)
		assert_eq(square.z, WildsPlaceStreets.PAVED_ALONG, "largo continua calçado")


## Funções de nível superior terminam em uma chave sem indentação.
func _section(code: String, marker: String) -> String:
	var start: int = code.find(marker)
	var finish: int = code.find("\n}", start)

	return code.substr(start, finish + 2 - start) if start >= 0 and finish >= 0 else ""
