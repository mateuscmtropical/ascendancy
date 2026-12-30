class_name Wayside
extends Node3D
## Um lugar da beira da estrada montado (WaysideRecipes diz do que é feito): peças com a colisão
## delas, o chão pisado, as luzes que a noite acende, as palavras, o baú e a gente.

const PLAN_FILE: String = "plan.json"
const LANDMARK_SEEN: float = 760.0
const SEEN: float = 400.0
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const RUNE_COLOR: Color = Color(0.45, 0.95, 0.88)
const LAMP_ENERGY: float = 2.2
const LAMP_RANGE: float = 8.0
const TREE_SCALE: float = 1.15
const TRODDEN_SHARE: float = 0.62
const UNTRODDEN: Array[StringName] = [&"orchard", &"ribs", &"farm_left"]
## As pastas que dizem onde a peça tem lampião e chaminé; na casa vazia ninguém os acende.
const PLANNED: Array[String] = [WaysideRecipes.OWN, WaysideRecipes.WESTFOLD]
const UNLIT: Array[StringName] = [&"farm_left"]

static var _plans: Dictionary[String, Dictionary] = {}

var spot_plan: WaysidePlan.Spot
## Pisa-se no tabuleiro, e a altura dele é a das pontas (RoadBridges).
var is_bridge: bool
var ground: Callable
var folk: WaysideFolk
var stone: CarvedStone
var chest: DungeonChest
var bees: FarmBees


func _init(
	place: WaysidePlan.Spot, world_ground: Callable, day_night: DayNightCycle, listener: Node3D
) -> void:
	var lamps: Array[OmniLight3D] = []

	spot_plan = place
	is_bridge = RoadBridges.has(place.kind)
	ground = RoadBridges.footing.bind(world_ground) if is_bridge else world_ground
	name = "%s%d" % [String(place.kind).to_pascal_case(), place.number]
	transform = frame_of(place, ground)

	for entry: Array in WaysideRecipes.PIECES[place.kind]:
		lamps.append_array(_raise(entry))

	if not lamps.is_empty():
		add_child(LampRow.new(lamps, day_night))

	_tread()
	_write()
	_hide_chest()

	if place.kind == &"camp":
		var fire: WildsCampFire = WildsCampFire.new()

		add_child(fire)

	if place.kind == &"bees":
		bees = FarmBees.new(listener, day_night)
		add_child(bees)

	if place.kind == &"stall":
		_open_stall.call_deferred()

	if not WaysideRecipes.PEOPLE[place.kind].is_empty() and listener != null:
		folk = WaysideFolk.new(self, day_night, listener)
		# Lista nova: a que ele traz é a mesma para todos, e assign nela trocava a gente dos outros.
		folk.standing = Array(WaysideRecipes.PEOPLE[place.kind], TYPE_DICTIONARY, &"", null)
		folk.walks = []
		folk.says = WaysideWords.SAID.get(place.kind, FarmWords.of(place))

		if bees != null:
			folk.says = FarmBees.said(_turn_of())

		folk.stays_at_night = place.kind in WaysideRecipes.AWAKE_AT_NIGHT
		add_child(folk)


static func frame_of(place: WaysidePlan.Spot, world_ground: Callable) -> Transform3D:
	var level: float = (
		RoadBridges.of_kind(place.kind)["level"]
		if RoadBridges.has(place.kind)
		else world_ground.call(place.at.x, place.at.y)
	)

	return Transform3D(Basis(Vector3.UP, place.turn), Vector3(place.at.x, level, place.at.y))


static func reach_of(kind: StringName) -> float:
	return LANDMARK_SEEN if kind in WaysideRecipes.LANDMARKS else SEEN


## Lampiões ou chaminés da peça, nos eixos dela.
static func marks_of(piece: String, what: String, folder: String = WaysideRecipes.OWN) -> Array:
	if not folder in PLANNED:
		return []

	if not _plans.has(folder):
		_plans[folder] = JSON.parse_string(
			FileAccess.get_file_as_string(folder.get_base_dir().path_join(PLAN_FILE))
		)

	return (_plans[folder].get(piece, {}) as Dictionary).get(what, [])


## Um ponto (à direita, à frente) neste nó, no chão do mundo.
func spot(right: float, front: float) -> Vector3:
	var flat: Vector3 = transform * Vector3(right, 0.0, front)

	return Vector3(right, float(ground.call(flat.x, flat.z)) - position.y, front)


func _raise(entry: Array) -> Array[OmniLight3D]:
	var folder: String = entry[0]
	var goods: String = entry[1]
	var is_dark: bool = spot_plan.kind in UNLIT
	var found: Array[OmniLight3D] = []
	var piece: Node3D

	if ResourceLoader.exists(folder % (goods + BuiltPiece.FAR_SUFFIX)):
		piece = BuiltPiece.raise(folder, goods, true, reach_of(spot_plan.kind))
	else:
		piece = (load(folder % goods) as PackedScene).instantiate()
		_fade_far(piece)

	if not is_bridge or goods != String(spot_plan.kind):
		piece.position = spot(entry[2], entry[3])

	piece.rotation_degrees.y = entry[4]

	if WaysideRecipes.SOLIDS.has(goods):
		var size: Vector3 = WaysideRecipes.SOLIDS[goods]

		piece.add_child(RoadGoods.solid(size, Vector3.UP * size.y * 0.5))

	if goods == "apple_tree":
		piece.scale = Vector3.ONE * TREE_SCALE

	add_child(piece)

	for at: Array in [] if is_dark else marks_of(goods, "lamps", folder):
		var color: Color = RUNE_COLOR if spot_plan.kind == &"ring" else LAMP_COLOR
		var here: Vector3 = piece.transform * Vector3(at[0], at[1], at[2])

		found.append(BuiltPiece.lamp(here, color, LAMP_ENERGY, LAMP_RANGE))

	return found


## O que não tem modelo de longe some de vez antes de o lugar ser desfeito.
func _fade_far(piece: Node3D) -> void:
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = SEEN * 0.7
		mesh.visibility_range_end_margin = BuiltPiece.GONE_MARGIN


func _tread() -> void:
	if not is_bridge and not spot_plan.kind in UNTRODDEN:
		add_child(
			TroddenGround.new(spot(0.0, 1.0), WaysidePlan.ROOM[spot_plan.kind] * TRODDEN_SHARE)
		)


func _write() -> void:
	var where: Array = WaysideRecipes.READ_AT.get(spot_plan.kind, [])
	var texts: Array = WaysideRecipes.WORDS.get(spot_plan.kind, [])

	if spot_plan.kind == &"shelter":
		stone = CarvedStone.new(WaysideRecipes.arms_at(spot_plan.at), 3.7, "Read the arms", 2.4)
		stone.position = spot(2.5, 1.3)
		add_child(stone)
	elif not where.is_empty():
		stone = CarvedStone.new(texts[_turn_of() % texts.size()], where[3], where[0], where[4])
		stone.position = spot(where[1], where[2])
		add_child(stone)


## Quantos do mesmo tipo vêm antes deste: cada um com as suas palavras.
func _turn_of() -> int:
	var before: int = 0

	for other in WaysidePlan.spots():
		if other.kind == spot_plan.kind and other.number < spot_plan.number:
			before += 1

	return before


func _hide_chest() -> void:
	var where: Array = WaysideRecipes.CHEST_AT.get(spot_plan.kind, [])
	var luck: int = spot_plan.number % WaysideRecipes.LOOT.size()

	if FieldCache.FOUND.has(spot_plan.kind):
		chest = FieldCache.new(spot_plan.kind, _turn_of())
		chest.position = spot(chest.position.x, chest.position.z)
		add_child(chest)

	if where.is_empty():
		return

	chest = DungeonChest.make(DungeonKit.of(FortPostern.CHEST_KIT))
	chest.loot.assign(WaysideRecipes.LOOT[luck])
	chest.coins = WaysideRecipes.COINS[luck]
	chest.position = spot(where[0], where[1])

	if where[2] > 0.0:
		chest.position = Vector3(where[0], where[2], where[1])

	chest.rotation_degrees.y = where[3]
	add_child(chest)


func _open_stall() -> void:
	var screen: ShopScreen = get_tree().get_first_node_in_group(ShopScreen.GROUP) as ShopScreen
	var keeper: BeatWalker = WestfoldFolk.new_farmer(
		WestfoldFolk.WOMAN if spot_plan.number % 2 == 0 else WestfoldFolk.MAN, spot_plan.number
	)

	keeper.name = "Keeper"
	keeper.idle_animation = WalkingNpc.CHAT_ANIMATION
	keeper.position = spot(0.0, 1.5 - RoadStand.KEEPER_BACK)
	add_child(keeper)

	if screen != null:
		keeper.add_child(ShopCounter.new(ShopCatalog.Shop.PEDDLER, screen))
