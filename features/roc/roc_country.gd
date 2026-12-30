class_name RocCountry
extends Node3D
## As elo-torres (LinkTowers), a Tower Roc e o que se faz no ninho com ela: dar carne crua, se
## segurar na pata e mexer debaixo do ovo. Só usa a tecla de interagir. Números do Claude.

const PRIZE_COINS: int = 120
const NIGHT_BELOW: float = 0.12
const REACH: float = 3.4
const EGG_TOWER: int = 1

var towers: Array[RocTower] = []
var roc: TowerRoc
var meal: DungeonSwitch
var egg: DungeonSwitch

var _hero: PlayerController
var _sky: DayNightCycle


## height_at: altura do chão do mundo em (x, z), ou vazio para usar a de LinkTowers.
func _init(sky: DayNightCycle, hero: PlayerController) -> void:
	name = "RocCountry"
	_sky = sky
	_hero = hero

	for index in LinkTowers.SPOTS.size():
		var tower: RocTower = RocTower.new(index == EGG_TOWER)

		tower.position = LinkTowers.SPOTS[index]
		towers.append(tower)
		add_child(tower)

	roc = TowerRoc.new(towers, hero, is_night)
	add_child(roc)
	meal = DungeonSwitch.make("", REACH, 2.4)
	meal.used.connect(_on_meal_used)
	add_child(meal)
	egg = DungeonSwitch.make("Reach under the egg", 1.6, 1.4)
	egg.position = LinkTowers.SPOTS[EGG_TOWER] + RocTower.EGG
	egg.used.connect(_on_egg_used)
	add_child(egg)

	if RocTrust.took_prize():
		egg.is_used = true


func _physics_process(_delta: float) -> void:
	var is_open: bool = roc.is_home() and roc.rider == null

	# O aviso anda com ela, um pouco à frente dos pés.
	meal.position = roc.position + roc.basis.z * 2.2

	if is_open == meal.is_used:
		if is_open:
			meal.reset()
		else:
			meal.hush()

	if is_open and meal.is_in_reach():
		meal.say(_words())


func is_night() -> bool:
	return _sky != null and _sky.sunlight < NIGHT_BELOW


func _words() -> String:
	if RocTrust.is_friend():
		return InputHints.prompt(&"interact", "Hold on to her claw")

	if RocTrust.meat_in(_bag()).is_empty():
		return "She smells your bag for raw meat"

	return InputHints.prompt(
		&"interact", "Offer raw meat (%d/%d)" % [RocTrust.meals(), RocTrust.ENOUGH]
	)


func _bag() -> Inventory:
	return _hero.get_node_or_null(^"Inventory") as Inventory


func _on_meal_used() -> void:
	var meat: StringName = RocTrust.meat_in(_bag())

	if RocTrust.is_friend():
		roc.carry(_hero)
	elif not meat.is_empty():
		_bag().remove_item(meat, 1)
		roc.eat()
		get_tree().call_group(QuestLog.GROUP, &"achieve", QuestCatalog.Quest.EGG)

		if RocTrust.is_friend():
			await get_tree().create_timer(TowerRoc.EAT_SECONDS, false, true).timeout
			roc.enter(TowerRoc.State.BOW)


func _on_egg_used() -> void:
	RocTrust.take_prize()
	_bag().add_coins(PRIZE_COINS)

	if roc.home == EGG_TOWER and roc.is_home():
		roc.quarrel.start()
