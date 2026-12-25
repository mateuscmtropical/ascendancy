extends GutTest

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const FOUNTAIN_CLEARANCE: float = 5.9
const FOUNTAIN_CENTERS: Array[Vector2] = [Vector2(-34, 0), Vector2(0, -57)]
const CITY_BOUNDS: Rect2 = Rect2(-102, -96, 204, 184)
const NAVMESH_TOLERANCE: float = 0.3
const CATHEDRAL_FORECOURT: Vector3 = Vector3(8, 0, 4)
const CATHEDRAL_NAVE: Vector3 = Vector3(40, 1.05, 0)
const SHOP_TYPES: Array[String] = [
	"smith",
	"armor",
	"magic",
	"tailor",
	"tavern",
	"alchemy",
	"general",
	"guild",
	"library",
	"school",
	"seminary",
	"vestibule",
	"reading",
]
## Todo prédio da praça comercial tem casca e salão mobiliado (placa não: o seminário não tem).
const SHOP_PIECES: Array[String] = ["Building", "Interior"]
const STREET_POINT: Vector2 = Vector2(-68, 0)
const LAWN_POINT: Vector2 = Vector2(-20, -30)
## Na rua a oeste da praça oeste, entre dois postes da borda da praça.
const STREET_START: Vector3 = Vector3(-68, 0, 9)
const CURB_DISTANCE: float = 4.0
## Na frente da escadaria da catedral, de frente para a porta (+X).
const CATHEDRAL_STAIRS_START: Vector3 = Vector3(6, 0.1, -1.5)
const NAVE_FLOOR_HEIGHT: float = 1.05
const NAVE_ENTRANCE_X: float = 16.0
## Pé da escada do coreto; a escada sobe para -X.
const CORETO_STAIRS_START: Vector3 = Vector3(-37.5, 0.1, -13.0)
const CORETO_FLOOR_HEIGHT: float = 1.2
const CORETO_FLOOR_X: float = -43.0
## Diante da escadaria do casarão, nas coordenadas do vestíbulo (-Z entra no prédio).
const CASARAO_STAIR_FOOT: Vector3 = Vector3(0.0, 0.1, -9.5)
const CASARAO_LANDING_HEIGHT: float = 2.85
const CASARAO_LANDING_DEPTH: float = -16.5
## Pé da rampa da taverna, logo depois da porta (coordenadas da taverna, -Z entra no prédio);
## a rampa sobe junto à parede direita até o terraço em L (tools_src/tavern_layout.py).
const TAVERN_RAMP_FOOT: Vector3 = Vector3(7.65, 0.1, -1.0)
const TAVERN_TERRACE_HEIGHT: float = 1.3
const TAVERN_TERRACE_EDGE: float = -8.4
# On the side street, in front of the inn's door.
const TAVERN_INN_STREET: Vector3 = Vector3(-10.8, 0.4, -2.6)
const TAVERN_INN_INSIDE: float = -7.6  # model-local x past the inn's threshold
## Foot of the inn's stair in the reception and its half landing (model-local; flights climb on z).
const INN_STAIR_FOOT: Vector3 = Vector3(-4.92, 0.1, -5.9)
## Model-local x past the spine wall, on the landing at the foot of the second flight.
const INN_SECOND_FLIGHT_X: float = -4.0
const INN_LANDING_HEIGHT: float = 2.4
const INN_GUEST_FLOOR_HEIGHT: float = 5.0
## Model-local z past the top of the second flight.
const INN_GUEST_FLOOR_Z: float = -5.6

var _hub: Node3D


func before_all() -> void:
	_hub = HUB_SCENE.instantiate()
	add_child(_hub)


func after_all() -> void:
	_hub.free()


func test_hub_has_townsfolk_walking_and_standing() -> void:
	var walkers: Array[WalkingNpc] = _townsfolk_by_activity(WalkingNpc.Activity.PATROL)
	var standers: Array[WalkingNpc] = _townsfolk_by_activity(WalkingNpc.Activity.STAND)

	assert_gte(walkers.size(), 6)
	assert_gte(standers.size(), 4)


func test_the_pens_hold_their_animals_away_from_the_fence() -> void:
	var pens: Array[Node] = _hub.find_child("FarmAnimals", false, false).get_children()

	assert_eq(pens.size(), 2)

	for pen: CreaturePen in pens:
		assert_true(CreatureHerd.has(pen.species), pen.name)
		assert_gte(pen.spots.size(), 4, pen.name)
		assert_true(Array(pen.spots).all(pen.area.has_point), "%s nascem dentro" % pen.name)
		assert_gt(pen.floor_height, 0.0, "%s pisam no chão do curral, não no relevo" % pen.name)


func test_patrol_routes_avoid_fountains_and_stay_in_city() -> void:
	for point in _patrol_route_points():
		var ground_point: Vector2 = Vector2(point.x, point.z)

		assert_true(CITY_BOUNDS.has_point(ground_point), "route point %s inside city" % point)

		for fountain_center in FOUNTAIN_CENTERS:
			assert_gt(
				ground_point.distance_to(fountain_center),
				FOUNTAIN_CLEARANCE,
				"%s clears fountain" % point
			)


func test_cathedral_interior_is_reachable_on_foot() -> void:
	var navigation_map: RID = _hub.get_world_3d().navigation_map
	var path: PackedVector3Array

	await _wait_for_navigation_map(navigation_map)
	path = NavigationServer3D.map_get_path(
		navigation_map, CATHEDRAL_FORECOURT, CATHEDRAL_NAVE, true
	)

	assert_gt(path.size(), 1, "forecourt connects to the nave")
	assert_lt(path[-1].distance_to(CATHEDRAL_NAVE), 0.5, "path ends inside the nave, not outside")


func test_patrol_route_points_lie_on_navmesh() -> void:
	var navigation_map: RID = _hub.get_world_3d().navigation_map
	var closest_point: Vector3

	await _wait_for_navigation_map(navigation_map)

	for point in _patrol_route_points():
		closest_point = NavigationServer3D.map_get_closest_point(navigation_map, point)

		assert_lt(
			Vector2(closest_point.x - point.x, closest_point.z - point.z).length(),
			NAVMESH_TOLERANCE,
			"route point %s is walkable, not inside a prop" % point
		)


## O morador só dá o ponto por alcançado a até target_desired_distance dele, em 3D: ponto da rota
## no chão (y = 0) com o piso da nave a 1,05 m deixava o caminho a 1,2 m do alvo e o NavigationAgent
## o dava por inalcançável.
func test_every_patrol_leg_ends_within_the_agent_arrival_distance_of_its_point() -> void:
	var navigation_map: RID = _hub.get_world_3d().navigation_map

	await _wait_for_navigation_map(navigation_map)

	for leg in _patrol_legs():
		var walker: WalkingNpc = leg["walker"]
		var agent: NavigationAgent3D = walker.get_node("NavigationAgent3D")
		var path: PackedVector3Array = NavigationServer3D.map_get_path(
			navigation_map, leg["from"], leg["to"], true
		)

		assert_gt(path.size(), 1, "%s: há caminho %s -> %s" % [walker.name, leg["from"], leg["to"]])
		assert_lte(
			path[-1].distance_to(leg["to"]),
			agent.target_desired_distance,
			"%s: o caminho termina no ponto %s" % [walker.name, leg["to"]]
		)


func test_character_select_opens_without_preset_character() -> void:
	var character_select: CharacterSelect = _hub.get_node("CharacterSelect")
	var player: PlayerController = _hub.get_node("Player")

	assert_true(character_select.visible)
	assert_false(player.is_input_enabled)


func test_every_shop_type_has_a_dressed_front() -> void:
	for shop_type in SHOP_TYPES:
		var shops: Array[Node] = get_tree().get_nodes_in_group("shop_" + shop_type)

		assert_gt(shops.size(), 0, "%s shop exists" % shop_type)

		for piece in SHOP_PIECES:
			assert_not_null(
				shops[0].get_node_or_null(piece), "%s shop has its %s" % [shop_type, piece]
			)


## Cada lojista da praça ganha um balcão; perto do ferreiro o aviso aparece, F abre a loja dele
## (pausando o jogo) e o mesmo F, de novo, fecha e despausa.
func test_the_keepers_open_their_shop_with_the_interact_key() -> void:
	var player: PlayerController = _hub.get_node("Player")
	var smith: Node3D = _hub.get_node(
		"Townsfolk/%s" % ShopCatalog.SHOPS[ShopCatalog.Shop.SMITH]["keeper"]
	)
	var counter: ShopCounter = smith.get_node("ShopCounter")
	var screen: ShopScreen = counter.screen

	assert_eq(get_tree().get_nodes_in_group(&"shop_screen").size(), 1)
	assert_eq(
		(
			_hub
			. find_children("ShopCounter", "ShopCounter", true, false)
			# Holdfast e as bancas da beira da estrada têm os balcões delas.
			. filter(func(it: Node) -> bool: return not _is_out_of_town(it))
			. size()
		),
		ShopCatalog.SHOPS.size()
	)

	player.global_position = smith.global_position + smith.global_basis.z * 1.5 + Vector3.UP * 0.2
	player.velocity = Vector3.ZERO
	await wait_physics_frames(6)

	assert_true(counter.is_prompt_shown(), "o aviso F: Talk aparece perto do ferreiro")

	_tap(ShopCounter.PROMPT_ACTION)

	assert_true(screen.visible, "F abre a loja")
	assert_eq(screen.shop, ShopCatalog.Shop.SMITH)
	assert_true(get_tree().paused)

	_tap(ShopCounter.PROMPT_ACTION)

	assert_false(screen.visible, "F de novo fecha")
	assert_false(get_tree().paused)


func test_streets_sit_below_pavement_and_lawns_above() -> void:
	var street_height: float = await _ground_height_at(STREET_POINT)
	var lawn_height: float = await _ground_height_at(LAWN_POINT)

	assert_lt(street_height, -0.05, "street is lower than the pavement")
	assert_gt(lawn_height, 0.1, "lawn bed is raised above the pavement")


func test_player_walks_up_the_curb_from_the_street() -> void:
	var player: PlayerController = _hub.get_node("Player")
	var travelled: float

	player.global_position = STREET_START
	player.velocity = Vector3.ZERO
	player.is_input_enabled = true
	Input.action_press(&"move_forward")
	await wait_physics_frames(110)
	Input.action_release(&"move_forward")
	player.is_input_enabled = false
	travelled = absf(player.global_position.x - STREET_START.x)

	assert_gt(travelled, CURB_DISTANCE + 1.0, "player crossed the curb instead of stopping at it")
	assert_almost_eq(player.global_position.y, 0.0, 0.06, "player stands on the pavement")


func test_player_climbs_the_cathedral_stairs_into_the_nave() -> void:
	var player: PlayerController = _hub.get_node("Player")

	player.global_position = CATHEDRAL_STAIRS_START
	player.velocity = Vector3.ZERO
	player.is_input_enabled = true
	Input.action_press(&"move_forward")
	await wait_physics_frames(150)
	Input.action_release(&"move_forward")
	player.is_input_enabled = false

	assert_gt(player.global_position.x, NAVE_ENTRANCE_X, "player walked through the portal")
	assert_almost_eq(
		player.global_position.y, NAVE_FLOOR_HEIGHT, 0.05, "player stands on the nave floor"
	)


func test_player_climbs_the_coreto_stairs() -> void:
	var player: PlayerController = _hub.get_node("Player")

	player.global_position = CORETO_STAIRS_START
	player.velocity = Vector3.ZERO
	player.is_input_enabled = true
	Input.action_press(&"move_back")
	await wait_physics_frames(110)
	Input.action_release(&"move_back")
	player.is_input_enabled = false

	assert_lt(player.global_position.x, CORETO_FLOOR_X, "player reached the bandstand floor")
	assert_almost_eq(
		player.global_position.y, CORETO_FLOOR_HEIGHT, 0.05, "player stands on the floor"
	)


func test_player_climbs_the_casarao_grand_stair() -> void:
	var player: PlayerController = _hub.get_node("Player")
	var camera_yaw: Node3D = player.get_node("CameraYaw")
	var vestibule: Node3D = get_tree().get_first_node_in_group("shop_vestibule")
	var street_yaw: float = camera_yaw.global_rotation.y
	var reached: Vector3

	player.global_position = vestibule.global_transform * CASARAO_STAIR_FOOT
	player.velocity = Vector3.ZERO
	camera_yaw.global_rotation.y = vestibule.global_rotation.y
	player.is_input_enabled = true
	Input.action_press(&"move_forward")
	await wait_physics_frames(200)
	Input.action_release(&"move_forward")
	player.is_input_enabled = false
	camera_yaw.global_rotation.y = street_yaw
	reached = vestibule.global_transform.affine_inverse() * player.global_position

	assert_lt(reached.z, CASARAO_LANDING_DEPTH, "player reached the landing")
	assert_almost_eq(reached.y, CASARAO_LANDING_HEIGHT, 0.05, "player stands on the landing")


func test_player_walks_up_the_tavern_ramp() -> void:
	var player: PlayerController = _hub.get_node("Player")
	var camera_yaw: Node3D = player.get_node("CameraYaw")
	var tavern: Node3D = get_tree().get_first_node_in_group("shop_tavern")
	var street_yaw: float = camera_yaw.global_rotation.y
	var reached: Vector3

	player.global_position = tavern.global_transform * TAVERN_RAMP_FOOT
	player.velocity = Vector3.ZERO
	camera_yaw.global_rotation.y = tavern.global_rotation.y
	player.is_input_enabled = true
	Input.action_press(&"move_forward")
	await wait_physics_frames(200)
	Input.action_release(&"move_forward")
	player.is_input_enabled = false
	camera_yaw.global_rotation.y = street_yaw
	reached = tavern.global_transform.affine_inverse() * player.global_position

	assert_lt(reached.z, TAVERN_TERRACE_EDGE, "player reached the terrace")
	assert_almost_eq(reached.y, TAVERN_TERRACE_HEIGHT, 0.05, "player stands on the terrace")


func test_player_walks_into_the_inn_from_the_side_street() -> void:
	var player: PlayerController = _hub.get_node("Player")
	var camera_yaw: Node3D = player.get_node("CameraYaw")
	var tavern: Node3D = get_tree().get_first_node_in_group("shop_tavern")
	var street_yaw: float = camera_yaw.global_rotation.y
	var reached: Vector3

	player.global_position = tavern.global_transform * TAVERN_INN_STREET
	player.velocity = Vector3.ZERO
	camera_yaw.global_rotation.y = tavern.global_rotation.y - PI / 2.0
	player.is_input_enabled = true
	Input.action_press(&"move_forward")
	await wait_physics_frames(120)
	Input.action_release(&"move_forward")
	player.is_input_enabled = false
	camera_yaw.global_rotation.y = street_yaw
	reached = tavern.global_transform.affine_inverse() * player.global_position

	assert_gt(reached.x, TAVERN_INN_INSIDE, "player walked through the inn's door")


## Pedido do dono (07/12): a arma se guarda sozinha ao entrar na estalagem, e lá não se saca.
func test_the_drawn_sword_goes_back_to_its_sheath_inside_the_inn() -> void:
	var player: PlayerController = _hub.get_node("Player")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var tavern: Node3D = get_tree().get_first_node_in_group("shop_tavern")
	var draw: InputEventAction = InputEventAction.new()

	player.global_position = Vector3(125.0, 0.3, 0.0)
	await wait_physics_frames(3)
	hands.toggle_drawn()
	await wait_seconds(2.0)

	assert_true(hands.is_armed(), "fora dos muros a espada fica na mão")

	player.global_position = tavern.global_transform * INN_STAIR_FOOT
	await wait_seconds(2.0)

	assert_false(hands.is_armed(), "na estalagem ela volta à bainha")

	draw.action = WeaponHands.TOGGLE_ACTION
	draw.pressed = true
	hands.take_input(draw, true)
	await wait_seconds(1.0)

	assert_false(hands.is_armed(), "e não sai de lá")


func test_player_climbs_the_inn_stair_to_the_guest_floor() -> void:
	var tavern: Node3D = get_tree().get_first_node_in_group("shop_tavern")
	var legs: Array[Vector3] = await _walk_in_tavern(
		tavern, INN_STAIR_FOOT, [[PI, 150], [-PI / 2.0, 40], [0.0, 180]]
	)
	var on_landing: Vector3 = legs[0]
	var across_landing: Vector3 = legs[1]
	var upstairs: Vector3 = legs[2]

	assert_gt(on_landing.y, INN_LANDING_HEIGHT, "first flight climbs to the half landing")
	assert_gt(
		across_landing.x, INN_SECOND_FLIGHT_X, "player walked round the spine wall on the landing"
	)
	assert_gt(upstairs.y, INN_GUEST_FLOOR_HEIGHT, "second flight climbs to the guest floor")
	assert_lt(upstairs.z, INN_GUEST_FLOOR_Z, "player stepped off the stair onto the guest floor")


## Walks the player forward without stopping from a model-local point of the tavern, one leg
## per [yaw, frames] (camera turned by yaw from the tavern's own); returns where each leg
## ended, model-local.
func _walk_in_tavern(tavern: Node3D, start: Vector3, legs: Array) -> Array[Vector3]:
	var player: PlayerController = _hub.get_node("Player")
	var camera_yaw: Node3D = player.get_node("CameraYaw")
	var street_yaw: float = camera_yaw.global_rotation.y
	var reached: Array[Vector3] = []

	player.global_position = tavern.global_transform * start
	player.velocity = Vector3.ZERO
	player.is_input_enabled = true
	Input.action_press(&"move_forward")

	for leg: Array in legs:
		camera_yaw.global_rotation.y = tavern.global_rotation.y + leg[0]
		await wait_physics_frames(leg[1])
		reached.append(tavern.global_transform.affine_inverse() * player.global_position)

	Input.action_release(&"move_forward")
	player.is_input_enabled = false
	camera_yaw.global_rotation.y = street_yaw

	return reached


func _ground_height_at(ground_point: Vector2) -> float:
	var space_state: PhysicsDirectSpaceState3D = _hub.get_world_3d().direct_space_state
	var ray_top: Vector3 = Vector3(ground_point.x, 5.0, ground_point.y)
	var ray_bottom: Vector3 = Vector3(ground_point.x, -5.0, ground_point.y)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_top, ray_bottom)
	var hit: Dictionary

	await wait_physics_frames(2)
	hit = space_state.intersect_ray(query)

	return hit.get("position", Vector3.ZERO).y


func _townsfolk_by_activity(activity: WalkingNpc.Activity) -> Array[WalkingNpc]:
	var matches: Array[WalkingNpc] = []

	for child in _hub.get_node("Townsfolk").get_children():
		if child is WalkingNpc and child.activity == activity:
			matches.append(child)

	return matches


## Cada trecho da rota de cada ronda, do ponto ao seguinte (o último volta ao primeiro).
func _patrol_legs() -> Array[Dictionary]:
	var legs: Array[Dictionary] = []

	for walker in _townsfolk_by_activity(WalkingNpc.Activity.PATROL):
		legs.append_array(_legs_of(walker))

	return legs


func _legs_of(walker: WalkingNpc) -> Array[Dictionary]:
	var legs: Array[Dictionary] = []

	for index in walker.route.size():
		var next_index: int = WalkingNpc.next_route_index(index, walker.route.size())

		legs.append({"walker": walker, "from": walker.route[index], "to": walker.route[next_index]})

	return legs


func _patrol_route_points() -> Array[Vector3]:
	var route_points: Array[Vector3] = []

	for walker in _townsfolk_by_activity(WalkingNpc.Activity.PATROL):
		route_points.append_array(Array(walker.route))

	return route_points


## Mapa de navegação sincroniza em segundo plano; a navmesh da cidade leva alguns frames.
func _wait_for_navigation_map(navigation_map: RID) -> void:
	var closest_point: Vector3

	for frame in 600:
		await wait_physics_frames(1)

		if NavigationServer3D.map_get_iteration_id(navigation_map) == 0:
			continue

		closest_point = NavigationServer3D.map_get_closest_point(
			navigation_map, CATHEDRAL_FORECOURT
		)

		if closest_point.distance_to(CATHEDRAL_FORECOURT) < 1.0:
			return


func _tap(action: StringName) -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()


## Um bando de slimes morava na praça de Holdfast: o jogo dava ao sorteio a clareira sem estradas.
func test_no_band_lives_in_a_village_of_the_road() -> void:
	var creatures: CreatureRings = _hub.find_children("*", "CreatureRings", true, false)[0]

	assert_not_null(creatures.clearing.trails)

	for site in creatures._sites:
		assert_false(HoldfastGround.is_lived_in(site.spot.x, site.spot.z), "%s" % site.spot)


func _is_out_of_town(node: Node) -> bool:
	var path: String = str(node.get_path())

	return "/Waysides/" in path or "/Holdfast/" in path
