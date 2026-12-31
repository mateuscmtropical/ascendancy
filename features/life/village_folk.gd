class_name VillageFolk
extends PlaceCrew
## O povo das vilas do andar (WildsPlace.Kind.VILLAGE): feirante atrás de cada banca e freguês na
## frente, gente sentada nos bancos da árvore velha, duas rodas de conversa e quem cruza a vila pela
## rua de pedra e pelas ruelas. É a praça da vila inicial e a das vilas de The Witcher 3, onde cada
## morador está fazendo alguma coisa. Quantos são e onde ficam: números do Claude.

const MAN: PackedScene = preload("res://art/characters/villager_male.gltf")
const WOMAN: PackedScene = preload("res://art/characters/villager_female.gltf")
const TRAVELLER: PackedScene = preload("res://art/characters/adventurer_female.gltf")
const BODIES: Array[PackedScene] = [MAN, WOMAN, MAN, WOMAN, TRAVELLER]
const STALLS: Array[int] = [WildsPlaceParts.Part.STALL, WildsPlaceParts.Part.STALL_CART]
## Do meio da banca: o feirante atrás, o freguês na frente.
const VENDOR_BACK: float = 1.05
const SHOPPER_AHEAD: float = 1.5
## O que cada banca vende (um lojista por ofício, como em Kakariko e na feira de Novigrad): as duas
## vilas têm o armazém; o resto muda de uma para a outra.
const SHOPS: Array[Array] = [
	[ShopCatalog.Shop.GENERAL, ShopCatalog.Shop.ALCHEMY, ShopCatalog.Shop.TAILOR],
	[ShopCatalog.Shop.GENERAL, ShopCatalog.Shop.SMITH, ShopCatalog.Shop.ARMOR],
]
const VENDOR_ANIMATIONS: Array[StringName] = [
	&"ual1/Idle_Talking", &"ual2/Idle_FoldArms", &"ual1/Idle_Talking"
]
## Os bancos ocupados, dos cinco em roda da árvore, e como se senta em cada um.
const SITTERS: Dictionary[int, StringName] = {1: &"ual1/Sitting_Idle", 3: &"ual1/Sitting_Talking"}
## Quem conversa de pé, dois a dois (metros para fora do portão, metros de lado).
const CHATS: Array[Vector2] = [
	Vector2(-9.6, 4.6), Vector2(-10.4, 5.6), Vector2(31.0, -0.4), Vector2(32.2, -1.0)
]
const TALK_TURN_SECONDS: float = 4.0
## Caminhos de ida e volta, com descanso só nas pontas: os dois lados da rua de pedra, desviando do
## marco do largo, e as duas ruelas.
const WALKS: Array[Array] = [
	[
		Vector2(59.0, 0.0),
		Vector2(46.0, -2.9),
		Vector2(14.0, 2.0),
		Vector2(5.0, 5.7),
		Vector2(-5.0, 5.7),
		Vector2(-14.0, 4.0),
		Vector2(-46.0, 9.0),
		Vector2(-58.0, 4.8),
	],
	[
		Vector2(-58.0, 0.6),
		Vector2(-46.0, 5.0),
		Vector2(-14.0, 0.2),
		Vector2(-5.0, -4.8),
		Vector2(5.0, -4.8),
		Vector2(14.0, -2.0),
		Vector2(46.0, -7.0),
		Vector2(59.0, -4.4),
	],
	[Vector2(49.0, 20.0), Vector2(39.0, 36.0), Vector2(8.0, 41.0), Vector2(-22.0, 39.0)],
	[Vector2(-46.0, -22.0), Vector2(-28.0, -38.0), Vector2(0.0, -41.0), Vector2(32.0, -39.0)],
]
const WALK_SPEEDS: Array[float] = [1.25, 1.1, 1.35, 1.0]
## O tecido da roupa de camponês (o mesmo em corpo, mangas e calça) e as tintas dele: cada morador
## com a sua, nas cores das casas da vila. Números do Claude.
const CLOTH: String = "MI_Peasant"
const DYES: Array[Color] = [
	Color(1.0, 1.0, 1.0),
	Color(1.0, 0.62, 0.55),
	Color(0.62, 0.8, 1.0),
	Color(0.72, 0.95, 0.66),
	Color(1.0, 0.86, 0.52),
	Color(0.86, 0.7, 0.95),
]

## Tinta -> o tecido tingido, um só para todos que a vestem.
static var _cloth_by_dye: Dictionary[Color, StandardMaterial3D] = {}


func _muster(village: WildsPlace, crew: Node3D) -> void:
	var layout: WildsPlaceLayout = WildsVillagePlan.of(village)
	var stalls: Array = layout.pieces.filter(func(piece: Array) -> bool: return piece[0] in STALLS)
	var benches: Array = layout.pieces.filter(
		func(piece: Array) -> bool: return piece[0] == WildsPlaceParts.Part.BENCH
	)

	for index in stalls.size():
		_man_stall(village, crew, stalls[index], index)

	for index: int in SITTERS:
		_seat(village, crew, benches[index], SITTERS[index])

	for index in CHATS.size():
		var here: Vector2 = layout.at(CHATS[index].x, CHATS[index].y)
		var pair: Vector2 = CHATS[index + 1 - 2 * (index % 2)]

		_recruits.append(_talk.bind(crew, village, here, layout.at(pair.x, pair.y), index % 2 == 0))

	for index in WALKS.size():
		_recruits.append(_walk.bind(crew, village, beat_of(layout, index), index))


## O caminho de ida e volta no mundo; as pontas aparecem uma vez só.
static func beat_of(layout: WildsPlaceLayout, walk: int) -> PackedVector2Array:
	var way_back: Array = WALKS[walk].slice(1, -1)
	var beat: PackedVector2Array = PackedVector2Array()

	way_back.reverse()

	for point: Vector2 in WALKS[walk] + way_back:
		beat.append(layout.at(point.x, point.y))

	return beat


func _man_stall(village: WildsPlace, crew: Node3D, stall: Array, index: int) -> void:
	var spot: Vector2 = stall[1]
	var front: Vector2 = Vector2(sin(stall[2]), cos(stall[2]))
	var behind: Vector2 = spot - front * VENDOR_BACK
	var before: Vector2 = spot + front * SHOPPER_AHEAD

	_recruits.append(
		_sell.bind(
			crew,
			village,
			behind,
			before,
			VENDOR_ANIMATIONS[index],
			SHOPS[places.find(village) % SHOPS.size()][index]
		)
	)

	if VENDOR_ANIMATIONS[index] == WalkingNpc.CHAT_ANIMATION:
		_recruits.append(_stand.bind(crew, village, before, behind, &"ual1/Idle"))


## O feirante, com o balcão dele (a loja da praça, ShopScreen).
func _sell(
	crew: Node3D,
	village: WildsPlace,
	here: Vector2,
	facing: Vector2,
	animation: StringName,
	shop: ShopCatalog.Shop
) -> void:
	var keeper: BeatWalker = _stand(crew, village, here, facing, animation)
	var screen: ShopScreen = get_tree().get_first_node_in_group(ShopScreen.GROUP) as ShopScreen

	if screen != null:
		keeper.add_child(ShopCounter.new(shop, screen))


func _seat(village: WildsPlace, crew: Node3D, bench: Array, animation: StringName) -> void:
	var front: Vector2 = Vector2(sin(bench[2]), cos(bench[2]))
	var here: Vector2 = bench[1] + front * TavernSeats.SITTER_FORWARD

	_recruits.append(_stand.bind(crew, village, here, here + front, animation))


func _stand(
	crew: Node3D, village: WildsPlace, here: Vector2, facing: Vector2, animation: StringName
) -> BeatWalker:
	var villager: BeatWalker = _new_villager(crew)

	villager.idle_animation = animation

	return _enlist(crew, villager, village, here, facing)


func _talk(
	crew: Node3D, village: WildsPlace, here: Vector2, other: Vector2, talks_first: bool
) -> void:
	var villager: BeatWalker = _new_villager(crew)

	villager.idle_animation = WalkingNpc.CHAT_ANIMATION
	villager.talk_turn_seconds = TALK_TURN_SECONDS
	villager.talks_first = talks_first
	_enlist(crew, villager, village, here, other)


func _walk(crew: Node3D, village: WildsPlace, beat: PackedVector2Array, index: int) -> void:
	var villager: BeatWalker = _new_villager(crew)

	villager.beat = beat
	villager.stops = [0, WALKS[index].size() - 1]
	villager.walk_speed = WALK_SPEEDS[index]
	_enlist(crew, villager, village, beat[0], beat[1])


func _new_villager(crew: Node3D) -> BeatWalker:
	var villager: BeatWalker = BeatWalker.new_walker(BeatWalker)
	var number: int = crew.get_child_count()

	villager.body_scene = BODIES[number % BODIES.size()]
	villager.manner = &"village"
	villager.ready.connect(_dress.bind(villager, DYES[number % DYES.size()]))

	return villager


static func _dress(villager: BeatWalker, dye: Color) -> void:
	for part: MeshInstance3D in villager.model().find_children("*", "MeshInstance3D", true, false):
		var cloth: StandardMaterial3D = part.get_active_material(0) as StandardMaterial3D

		if cloth != null and cloth.resource_name.begins_with(CLOTH):
			part.set_surface_override_material(0, _dyed(cloth, dye))


static func _dyed(cloth: StandardMaterial3D, dye: Color) -> StandardMaterial3D:
	if not _cloth_by_dye.has(dye):
		_cloth_by_dye[dye] = cloth.duplicate()
		_cloth_by_dye[dye].albedo_color = dye

	return _cloth_by_dye[dye]
