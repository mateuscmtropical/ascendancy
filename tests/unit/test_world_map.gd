extends GutTest
## O mapa do jogador (pedido do dono, 09/12 e 19/12): em branco até ele passar, e o que abriu fica.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BIG_CITY: Vector2 = Vector2(3650.0, -3650.0)
const FIRST_CAMP: Vector2 = Vector2(-3950.0, -2260.0)

var _player: PlayerController
var _map: WorldMapScreen


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_map = _player.get_node("WorldMapScreen")


func after_each() -> void:
	_map.set_open(false)


func test_walking_opens_the_map_around_the_hero_and_it_stays_open() -> void:
	var map: ExploredMap = ExploredMap.new()
	var here: Vector2 = Vector2(1000.0, -2000.0)

	assert_eq(map.share_at(here), 0.0)
	assert_true(map.reveal_around(here))
	assert_eq(map.share_at(here), 1.0)
	assert_eq(map.share_at(here + Vector2(ExploredMap.REVEAL_RADIUS + 40.0, 0.0)), 0.0)

	map.reveal_around(here + Vector2(900.0, 0.0))
	assert_eq(map.share_at(here), 1.0, "o que abriu fica")


func test_standing_still_costs_nothing() -> void:
	var map: ExploredMap = ExploredMap.new()

	assert_true(map.reveal_around(Vector2(55.0, 55.0)))
	assert_false(map.reveal_around(Vector2(58.0, 52.0)), "a mesma casa não redesenha")


func test_the_edge_of_the_world_is_safe() -> void:
	var map: ExploredMap = ExploredMap.new()
	var corner: Vector2 = Vector2.ONE * WildsTerrain.WORLD_HALF_SIZE

	map.reveal_around(corner)
	map.reveal_around(-corner)

	assert_eq(map.share_at(-corner), 1.0)
	assert_eq(map.share_at(corner * 2.0), 0.0)


## Os cinco acampamentos têm o mesmo nome: achar um não mostra os outros.
func test_a_place_is_named_only_after_the_hero_gets_there() -> void:
	assert_eq(_map.found_places().size(), 0)

	_map.explored.reveal_around(BIG_CITY)
	assert_eq(_names(), ["Glasshaven"])

	_map.explored.reveal_around(FIRST_CAMP)
	assert_eq(_names(), ["Glasshaven", "Bandit camp"])


func test_the_key_opens_it_paused_on_the_hero_and_closes_it() -> void:
	_player.global_position = Vector3(700.0, 0.0, 300.0)
	_press_map()

	assert_true(_map.visible)
	assert_true(get_tree().paused)
	assert_eq(_map.center, Vector2(700.0, 300.0))
	assert_eq(_map.explored.share_at(_map.center), 1.0)

	_press_map()

	assert_false(_map.visible)
	assert_false(get_tree().paused)


func test_it_does_not_open_over_a_paused_screen() -> void:
	get_tree().paused = true
	_press_map()
	get_tree().paused = false

	assert_false(_map.visible)


func test_zoom_keeps_the_point_under_the_mouse_and_stops_at_the_ends() -> void:
	var mouse: Vector2 = Vector2(200.0, 150.0)
	var under: Vector2

	_map.set_open(true)
	under = _map.world_at(mouse)
	_map.zoom(2.0, mouse)

	assert_almost_eq(_map.world_at(mouse).x, under.x, 0.5)
	assert_almost_eq(_map.world_at(mouse).y, under.y, 0.5)

	_map.zoom(100.0, mouse)
	assert_eq(_map.meters_high, WorldMapScreen.METERS_CLOSEST)

	_map.zoom(-100.0, mouse)
	assert_eq(_map.meters_high, WorldMapScreen.METERS_FARTHEST)


## Dono, 20/12: "ficar andando tudo isso é uma merda": o botão direito leva o herói até ali.
func test_the_right_button_asks_to_travel_there_and_closes_the_map() -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	var wanted: Vector2

	_map.set_open(true)
	watch_signals(_map)
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = _map.screen_at(_map.center + Vector2(300.0, -200.0))
	wanted = _map.world_at(click.position)
	_map._paper.gui_input.emit(click)

	assert_signal_emitted_with_parameters(_map, "travel_chosen", [wanted])
	assert_false(_map.visible)
	assert_false(get_tree().paused)


func _names() -> Array:
	return _map.found_places().map(func(place: Dictionary) -> String: return place["name"])


func _press_map() -> void:
	var press: InputEventKey = InputEventKey.new()

	press.physical_keycode = KEY_N
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()


## O nome de rascunho do plano do dono nunca aparece, e Anchorfoot, que não está nele, aparece.
func test_every_place_has_the_name_the_game_gives_it() -> void:
	var names: Array = WorldMapScreen._places_of(FloorLayout.of_floor(1)).map(
		func(place: Dictionary) -> String: return place["name"]
	)

	for draft: String in WorldMapScreen.SHOWN_NAMES:
		assert_does_not_have(names, draft)
		assert_has(names, WorldMapScreen.SHOWN_NAMES[draft])

	assert_has(names, WorldMapScreen.ANCHOR_NAME)
	assert_has(names, WorldMapScreen.HOLDFAST_NAME)


## Confere a máscara L8 completa, incluindo revisitas, bordas parciais e casa repetida.
func test_reveal_matches_l8_reference_along_overlapping_steps_and_world_edge() -> void:
	var explored := ExploredMap.new()
	var expected := Image.create(ExploredMap.SIDE, ExploredMap.SIDE, false, Image.FORMAT_L8)
	var last := Vector2i(-1, -1)
	for center: Vector2 in [Vector2(13, -3), Vector2(22, -2), Vector2(33, -2),
			Vector2(13, -3), Vector2.ONE * WildsTerrain.WORLD_HALF_SIZE - Vector2.ONE]:
		var cell := Vector2i(ExploredMap.uv_of(center) * ExploredMap.SIDE)
		assert_eq(explored.reveal_around(center), cell != last)
		if cell == last:
			continue
		last = cell
		for y in range(maxi(0, cell.y - 12), mini(ExploredMap.SIDE, cell.y + 13)):
			for x in range(maxi(0, cell.x - 12), mini(ExploredMap.SIDE, cell.x + 13)):
				var dx: float = (x + 0.5) * ExploredMap.CELL - WildsTerrain.WORLD_HALF_SIZE - center.x
				var dz: float = (y + 0.5) * ExploredMap.CELL - WildsTerrain.WORLD_HALF_SIZE - center.y
				var u: float = sqrt(dx * dx + dz * dz) / ExploredMap.REVEAL_RADIUS
				var light := 1.0 - smoothstep(1.0 - ExploredMap.EDGE_SHARE, 1.0, u)
				if light > expected.get_pixel(x, y).r:
					expected.set_pixel(x, y, Color(light, light, light))
		assert_true(explored.image.get_data() == expected.get_data())


## Every 8-bit pair, in mixed words (including the sign bit) and unaligned tails.
func test_merging_old_fog_keeps_the_brightest_byte_at_every_cell() -> void:
	var local := PackedByteArray()
	var saved := PackedByteArray()
	var expected := PackedByteArray()
	local.resize(65536)
	saved.resize(65536)
	expected.resize(65536)
	for index in 65536:
		# Bijective mixing: adjacent lanes do not all make the same choice.
		var key: int = (index * 40503 + 17) & 65535
		local[index] = key >> 8
		saved[index] = key & 255
		expected[index] = maxi(local[index], saved[index])
	assert_true(ExploredMap._brightest(local.duplicate(), saved) == expected)
	for tail in 16:
		var merged := ExploredMap._brightest(local.slice(0, tail), saved.slice(0, tail))
		assert_true(merged == expected.slice(0, tail))
