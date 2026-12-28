extends Node3D
## O inventário e o HUD do jogador num palco leve (chão, céu e uns blocos coloridos atrás), para
## prints rápidos até no render por software: o mundo gerado inteiro leva minutos por quadro lá.
## Argumentos (depois de --): --shot-out=<png> [--view=inventory|hud|loot|bag|map|admin]
## [--walk=x,z;x,z...] [--zoom=passos]
## [--tab=weapons|materials|apparel]
## [--loot=0] (sem o que os bichos deixam: aba vazia) [--shot-delay=s]
## map: o mapa do andar com os pontos de --walk já andados; admin: o painel depois do Unlock all
## ([--god]: tudo no máximo e o modo deus ligado).
## loot: quatro coletas seguidas e uma recusada, a pilha do aviso no canto de baixo à direita;
## bag: a aba de armas com todas as armas do catálogo (ou as de --bag=item,item) e a espada longa
## travada e escolhida.
## [--wear=item,item] veste (com a bolsa já aberta: o boneco se troca na hora); [--off=item] põe a
## arma na mão esquerda; [--body=female]; [--turn=graus] gira o boneco.
## [--place=HEAD] clica nesse lugar do corpo (nomes de ItemCatalog.Slot); [--choose=item] escolhe;
## [--focus=HEAD] leva o teclado a esse lugar do corpo, como as setas levam.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const FEMALE_BODY: PackedScene = preload("res://art/characters/adventurer_female.gltf")
const HEADLESS_DISPLAY: String = "headless"
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
## Every weapon of the catalog the hero does not start with, for the bag view.
const MORE_WEAPONS: Array[StringName] = [
	&"clava", &"lanca", &"adaga", &"machado", &"maca", &"espada_longa"
]
const BLOCK_COLORS: Array[Color] = [
	Color(0.85, 0.55, 0.3),
	Color(0.35, 0.6, 0.85),
	Color(0.5, 0.75, 0.4),
	Color(0.9, 0.85, 0.7),
]

var _arguments: Dictionary[String, String] = {}
var _player: Node3D


func _ready() -> void:
	var delay: float

	_read_arguments()
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_build_stage()
	_player = PLAYER_SCENE.instantiate()
	add_child(_player)
	delay = _arguments.get("--shot-delay", "2.0").to_float()
	get_tree().create_timer(0.5, true).timeout.connect(_show_view)
	get_tree().create_timer(delay, true).timeout.connect(_save_and_quit)


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""


func _build_stage() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	var sky: Sky = Sky.new()

	plane.size = Vector2(80.0, 80.0)
	ground.mesh = plane
	ground.material_override = _flat_material(Color(0.4, 0.6, 0.3))
	add_child(ground)
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)

	for index in 12:
		_add_block(index)

	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	add_child(sun)
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	world.environment = environment
	add_child(world)


func _add_block(index: int) -> void:
	var block: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	var angle: float = TAU * index / 12.0

	box.size = Vector3(2.0, 1.5 + (index % 4) * 1.2, 2.0)
	block.mesh = box
	block.material_override = _flat_material(BLOCK_COLORS[index % BLOCK_COLORS.size()])
	block.position = Vector3(cos(angle) * 9.0, box.size.y * 0.5, sin(angle) * 9.0)
	add_child(block)


func _flat_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.albedo_color = color

	return material


func _show_view() -> void:
	var view_by_name: Dictionary[String, Callable] = {
		"inventory": _open_inventory,
		"hud": _wound_the_hero,
		"loot": _pick_up_loot,
		"bag": _open_full_bag,
		"map": _open_map,
		"admin": _open_admin,
	}
	var view: Callable = view_by_name[_arguments.get("--view", "inventory")]

	view.call()


## Out of a fight stamina is free (Vitals.stamina_is_free), so a stand-in hunter puts the hero in
## one first: without it the spend below does nothing and the stamina ring never shows.
func _wound_the_hero() -> void:
	var vitals: Vitals = _player.get_node("Vitals")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var hunter: Node = Node.new()

	hunter.name = &"StandInHunter"
	add_child(hunter)
	combat.feel_fight(hunter)
	vitals.take_damage(vitals.maximum(Vitals.Pool.HEALTH) * 0.3)
	vitals.spend(Vitals.Pool.STAMINA, 40.0)
	vitals.spend(Vitals.Pool.MANA, 25.0)


func _pick_up_loot() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	for species in CreatureLoot.LOOT_BY_SPECIES:
		inventory.pick_up(CreatureLoot.LOOT_BY_SPECIES[species], 1 + species)

	inventory.pickup_refused.emit(&"espada_longa")


## Anda em linha reta de ponto a ponto, como o jogador andaria, e abre o mapa no último.
func _open_map() -> void:
	var screen: WorldMapScreen = _player.get_node("WorldMapScreen")
	var from: Vector2 = Vector2.ZERO

	for text in _arguments.get("--walk", "0,0").split(";"):
		var to: Vector2 = Vector2(
			text.get_slice(",", 0).to_float(), text.get_slice(",", 1).to_float()
		)

		_walk(screen.explored, from, to)
		from = to

	_player.global_position = Vector3(from.x, 0.0, from.y)
	screen.set_open(true)
	screen.zoom(
		_arguments.get("--zoom", "0").to_float(), get_viewport().get_visible_rect().size / 2
	)


func _walk(explored: ExploredMap, from: Vector2, to: Vector2) -> void:
	for step in ceili(from.distance_to(to) / ExploredMap.CELL) + 1:
		explored.reveal_around(from.move_toward(to, step * ExploredMap.CELL))


func _open_admin() -> void:
	var panel: AdminPanel = _player.get_node("AdminPanel")

	panel.unlock_all()

	if _arguments.has("--god"):
		panel.set_everything(true)
		panel.set_god_mode(true)

	panel.set_open(true)


func _open_full_bag() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var screen: InventoryScreen = _player.get_node("InventoryScreen")

	for weapon: StringName in _arguments.get("--bag", ",".join(MORE_WEAPONS)).split(",", false):
		inventory.add_item(weapon, 1)

	inventory.marks.toggle_lock(&"espada_longa")
	if _arguments.get("--body", "") == "female":
		_player.set_appearance(FEMALE_BODY, Color("5a3a28"))
		# The weapons go to the new body on its next frame.
		await get_tree().create_timer(0.2, true).timeout

	screen.set_open(true)
	screen.show_tab(ItemCatalog.Tab.WEAPONS)
	screen.choose(&"espada_longa")
	_dress_the_figure(inventory, screen)


## Equips by the inventory with the bag open, as a click does, and turns the figure as a drag does.
func _dress_the_figure(inventory: Inventory, screen: InventoryScreen) -> void:
	var stage: HeroStage = screen.find_children("*", "HeroStage", true, false)[0]
	var off: StringName = _arguments.get("--off", "")

	for item: StringName in _arguments.get("--wear", "").split(",", false):
		inventory.add_item(item, 1)
		inventory.equip(item)

	if off != &"":
		WornGear.left_hand_takes_weapons = true
		inventory.add_item(off, 1)
		inventory.equip(off, ItemCatalog.Slot.OFF_HAND)

	if _arguments.has("--turn"):
		stage.figure().rotation.y = deg_to_rad(_arguments["--turn"].to_float())

	if _arguments.get("--tab", "") == "apparel":
		screen.show_tab(ItemCatalog.Tab.APPAREL)

	if _arguments.has("--place"):
		screen.show_place(ItemCatalog.Slot[_arguments["--place"]])

	if _arguments.has("--choose"):
		screen.choose(StringName(_arguments["--choose"]))

	if _arguments.has("--focus"):
		var doll: HeroDoll = screen.find_children("*", "HeroDoll", true, false)[0]

		doll.focus_place(ItemCatalog.Slot[_arguments["--focus"]])


func _open_inventory() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var screen: InventoryScreen = _player.get_node("InventoryScreen")
	var shown_tab: ItemCatalog.Tab = (
		ItemCatalog.Tab.MATERIALS
		if _arguments.get("--tab", "weapons") == "materials"
		else ItemCatalog.Tab.WEAPONS
	)

	for species in CreatureLoot.LOOT_BY_SPECIES:
		if _arguments.get("--loot", "1") == "0":
			break

		inventory.add_item(CreatureLoot.LOOT_BY_SPECIES[species], 3 + species * 4)

	screen.set_open(true)
	screen.show_tab(shown_tab)


func _save_and_quit() -> void:
	var image: Image

	if DisplayServer.get_name() == HEADLESS_DISPLAY or not _arguments.has("--shot-out"):
		get_tree().quit()

		return

	image = get_viewport().get_texture().get_image()
	image.save_png(_arguments["--shot-out"])
	print("SHOT ", _arguments["--shot-out"])
	get_tree().quit()
