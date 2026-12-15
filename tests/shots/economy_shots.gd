extends "res://tests/shots/inventory_shots.gd"
## A economia no palco leve do inventário: a loja, o selo e o quadro da subida de nível, o aviso
## do que os bichos deixam e a aba de consumíveis.
## Argumentos (depois de --): --shot-out=<png>
## [--view=shop|shop_sell|badge|level_up|loot|badge_loot|consumables|apparel|equipment|outfit|
## boar_loot|death] [--choose=item --qty=n] (loja) [--burned=1] (boar_loot: javali morto no fogo)
## [--shop=0..6] (ShopCatalog.Shop) [--shot-delay=s] [--levels=n --plan=stat,stat] (level_up:
## n níveis de uma vez e os pontos planejados, HeroAttributes.Stat)
## Roupa: [--wear=item,item] (equipa antes) [--female=1] [--anim=<clipe>] [--yaw=graus] (outfit:
## câmera de frente ao herói, girada yaw graus em volta dele; o clipe mostra a roupa em movimento).

const DEATH_PACK: int = 3
const DEATH_HOME_OFFSET: float = 6.0
const CONSUMABLES: Array[StringName] = [
	&"bread", &"roast_meat", &"health_potion", &"mana_potion", &"mana_crystal"
]

## Peças sorteadas de exemplo na aba de roupas: a mesma capa comum e lendária, luva épica.
var _rolled_examples: Array[StringName] = [
	GearRoll.rolled(&"capa_viagem", 5, 0.8),
	GearRoll.rolled(&"luvas_couro", 4, 0.3),
	GearRoll.rolled(&"sobretudo_preto", 5, 1.0),
]
var _views: Dictionary[String, Callable] = {
	"shop": _show_shop.bind(ShopScreen.Mode.BUY),
	"shop_sell": _show_shop.bind(ShopScreen.Mode.SELL),
	"badge": _level_up.bind(false),
	"level_up": _level_up.bind(true),
	"loot": _pick_up_loot,
	"badge_loot": _badge_and_loot,
	"consumables": _show_consumables,
	"apparel": _show_tab.bind(ItemCatalog.Tab.APPAREL),
	"equipment": _show_tab.bind(ItemCatalog.Tab.EQUIPMENT),
	"outfit": _show_outfit,
	"boar_loot": _boar_loot,
	"death": _die_to_wolves,
}


func _show_view() -> void:
	var view: Callable = _views.get(_arguments.get("--view", "shop"), _show_shop)

	view.call()


func _show_shop(mode: ShopScreen.Mode = ShopScreen.Mode.BUY) -> void:
	var screen: ShopScreen = ShopScreen.new()
	var inventory: Inventory = _player.get_node("Inventory")
	var shop: ShopCatalog.Shop = _arguments.get("--shop", "0").to_int() as ShopCatalog.Shop

	inventory.add_item(&"wolf_pelt", 3)
	inventory.add_item(&"boar_tusk", 5)
	inventory.add_item(&"slime_jelly", 2)
	inventory.add_item(&"boar_meat", 4)
	inventory.add_item(&"roasted_boar_meat", 2)
	inventory.add_coins(70)
	add_child(screen)
	screen.open_shop(shop)
	screen.show_mode(mode)

	if _arguments.has("--choose"):
		screen.choose(StringName(_arguments["--choose"]))

	screen.set_quantity(_arguments.get("--qty", "1").to_int())


func _level_up(should_open: bool) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var notice: LevelUpNotice = _player.get_node("LevelUpNotice")

	for _level in _arguments.get("--levels", "1").to_int():
		combat.earn_xp(combat.xp_needed())

	notice.set_open(should_open)

	# --plan=3,4,4: the attributes (HeroAttributes.Stat) with a point planned, not confirmed yet.
	for stat in _arguments.get("--plan", "").split(",", false):
		notice.point_rows().add(stat.to_int() as HeroAttributes.Stat)


func _pick_up_loot() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	inventory.pick_up(&"boar_tusk", 1)
	inventory.pick_up(&"wolf_pelt", 1)
	inventory.pick_up(&"goblin_charm", 1)


## O selo de nível e o aviso de coleta ao mesmo tempo (não podem se cobrir).
func _badge_and_loot() -> void:
	_level_up(false)
	_pick_up_loot()


func _show_consumables() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var screen: InventoryScreen = _player.get_node("InventoryScreen")

	for item in CONSUMABLES:
		inventory.add_item(item, 2)

	screen.set_open(true)
	screen.show_tab(ItemCatalog.Tab.CONSUMABLES)


func _wear_arguments() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	for item in _arguments.get("--wear", "").split(",", false):
		inventory.add_item(StringName(item), 1)
		inventory.equip(StringName(item))


func _show_tab(tab: ItemCatalog.Tab) -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var screen: InventoryScreen = _player.get_node("InventoryScreen")

	for item in ItemCatalog.ITEMS:
		if ItemCatalog.ITEMS[item]["tab"] == ItemCatalog.Tab.APPAREL:
			inventory.add_item(item, 1)

	for piece in _rolled_examples:
		inventory.add_item(piece, 1)

	inventory.add_coins(430)
	_wear_arguments()
	screen.set_open(true)
	screen.show_tab(tab)


## O herói vestido, de frente (ou girado --yaw), num clipe parado no meio.
func _show_outfit() -> void:
	var model: CharacterModel = _player.get_node("CharacterModel")
	var camera: Camera3D = Camera3D.new()
	var yaw: float = deg_to_rad(_arguments.get("--yaw", "20").to_float())
	var front: Vector3 = model.global_basis.z.rotated(Vector3.UP, yaw)
	var chest: Vector3 = model.global_position + Vector3.UP * 1.05

	if _arguments.get("--female", "0") == "1":
		model.set_body(load("res://art/characters/adventurer_female.gltf"), Color("5a3a28"))

	_wear_arguments()

	if _arguments.has("--anim"):
		model.play_animation(StringName(_arguments["--anim"]))

	add_child(camera)
	camera.fov = 40.0
	camera.global_position = chest + front * 3.4 + Vector3.UP * 0.25
	camera.look_at(chest)
	camera.make_current()


## O saque do javali no aviso de coleta: a carne (assada, se morreu no fogo) e a presa.
func _boar_loot() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var burned: bool = _arguments.get("--burned", "0") == "1"

	inventory.pick_up(&"roasted_boar_meat" if burned else &"boar_meat", 1)
	inventory.pick_up(&"boar_tusk", 1)


## The player's death: a wolf pack comes from beyond the hero (the stage camera faces him) and the
## first bite kills (health left at
## 1); home is a town square DEATH_HOME_OFFSET behind. Prints DIED at the frame of the blow, for
## cutting the video. Record with --shot-delay long enough for the getting up.
func _die_to_wolves() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var vitals: Vitals = _player.get_node("Vitals")
	var model: CharacterModel = _player.get_node("CharacterModel")
	var away: Vector3 = -model.global_basis.z
	var pack: Array[Creature] = []
	var home: Vector3 = _player.global_position

	combat.towns = [TownZone.new(Rect2(home.x - 3.0, home.z - 3.0, 6.0, 6.0))]
	_player.global_position = home + away * DEATH_HOME_OFFSET
	vitals.take_damage(vitals.value(Vitals.Pool.HEALTH) - 1.0)
	vitals.died.connect(func() -> void: print("DIED frame=%d" % Engine.get_frames_drawn()))

	for index in DEATH_PACK:
		var wolf: Creature = Creature.new()
		var side: float = (index - (DEATH_PACK - 1) * 0.5) * 2.5

		wolf.species = Creature.Species.WOLF
		wolf.prey = _player
		wolf.group = pack
		wolf.seed_random(index)
		wolf.position = (_player.global_position + away * 9.0 + away.cross(Vector3.UP) * side)
		pack.append(wolf)
		add_child(wolf)
		wolf.alert()
