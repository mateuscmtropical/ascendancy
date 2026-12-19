class_name AnimalLife
extends Node3D
## Vida dos bichos de pasto (vaca, porco, cavalo, zebra; pedido do dono): filho do FarmAnimal,
## apanha de qualquer golpe do mundo (grupo world_impact de Destruction.strike, o mesmo caminho dos
## bichos de luta), mostra o branco do golpe, o nome e a barra de vida no corpo dele
## (FarmAnimal.body, o CreatureBody dos bichos de luta), faz o bicho fugir de quem bateu e, sem
## vida, o derruba (FarmAnimal.fall: a morte do modelo e o sumiço). Morto pelo jogador dá XP e
## deixa carne ou couro, como no Minecraft e no Red Dead Redemption 2.

signal died

## Vida de cada bicho pelo modelo, na escala dos bichos de luta (CreatureStats.HEALTH_BY_SPECIES:
## javali 120).
const HEALTH_BY_MODEL: Dictionary[String, float] = {
	"res://art/town/farm/animals/cow.gltf": 140.0,
	"res://art/town/farm/animals/horse.gltf": 160.0,
	"res://art/town/farm/animals/pig.gltf": 70.0,
	"res://art/town/farm/animals/zebra.gltf": 140.0,
}
const DEFAULT_HEALTH: float = 100.0
const NAME_BY_MODEL: Dictionary[String, String] = {
	"res://art/town/farm/animals/cow.gltf": "Cow",
	"res://art/town/farm/animals/horse.gltf": "Horse",
	"res://art/town/farm/animals/pig.gltf": "Pig",
	"res://art/town/farm/animals/zebra.gltf": "Zebra",
}
## Perto do javali (CreatureStats.XP_BY_SPECIES: 10), que ao menos revida. Números do Claude, dono
## não escolheu (os das chances abaixo também).
const XP_BY_MODEL: Dictionary[String, float] = {
	"res://art/town/farm/animals/cow.gltf": 6.0,
	"res://art/town/farm/animals/horse.gltf": 7.0,
	"res://art/town/farm/animals/pig.gltf": 4.0,
	"res://art/town/farm/animals/zebra.gltf": 7.0,
}
## O que cada um deixa (GatheredItems) e a chance de cada coisa.
const LOOT_BY_MODEL: Dictionary[String, Dictionary] = {
	"res://art/town/farm/animals/cow.gltf": {&"raw_beef": 1.0, &"hide": 0.6},
	"res://art/town/farm/animals/horse.gltf": {&"hide": 1.0},
	"res://art/town/farm/animals/pig.gltf": {&"raw_pork": 1.0},
	"res://art/town/farm/animals/zebra.gltf": {&"zebra_hide": 1.0},
}

var vitals: Vitals = Vitals.new()

var _animal: FarmAnimal
var _last_striker: Node
var _was_burned: bool = false


func _ready() -> void:
	_animal = get_parent() as FarmAnimal
	vitals.max_by_pool = {Vitals.Pool.HEALTH: _health_of(_animal)}
	vitals.regen_by_pool = {}
	add_child(vitals)
	vitals.refill()
	vitals.died.connect(_fall)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	set_process(false)


## Só roda com a barra à mostra (apanhou há pouco); o corpo cuida dela e do branco do golpe. Parado
## o passo é 0: o do bicho de pasto é do FarmAnimal.
func _process(delta: float) -> void:
	_animal.body.follow(delta, vitals.share(Vitals.Pool.HEALTH), 0.0, 1.0)
	set_process(_animal.body.is_bar_shown())


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var chest: Vector3 = _animal.global_position + Vector3.UP * _animal.body_size.y * 0.5
	var toward: Vector3 = impact.nearest_point_to(chest) - chest
	var reach: float = maxf(_animal.body_size.x, _animal.body_size.z) * 0.5
	var damage: float = Vitals.damage_from_energy(
		impact.energy_at(chest + toward.limit_length(reach))
	)

	if damage <= 0.0 or vitals.is_dead() or BlowAuthor.of(context) is Creature:
		return

	# Every blow, the killing one too, flashes white and jolts the body away from the hit
	# (P3: the animal fell without the jolt of the blow first).
	_animal.body.show_hit()
	_animal.body.jolt(Vector3(chest.x - impact.origin.x, 0.0, chest.z - impact.origin.z))
	set_process(true)
	_last_striker = BlowAuthor.of(context)
	_was_burned = context is Fireball or context is ExplosionSpell
	vitals.take_damage(damage)

	if vitals.is_dead():
		return

	_animal.flee_from(impact.origin)


## O nome em cima da barra do alvo travado.
func shown_name() -> String:
	return NAME_BY_MODEL.get(_model_path(_animal), "")


static func _model_path(animal: FarmAnimal) -> String:
	return animal.model_scene.resource_path if animal.model_scene != null else ""


static func _health_of(animal: FarmAnimal) -> float:
	return HEALTH_BY_MODEL.get(_model_path(animal), DEFAULT_HEALTH)


## XP e saque, pelos mesmos grupos que Creature._die chama.
func _reward_player() -> void:
	var path: String = _model_path(_animal)
	var loot: Dictionary = LOOT_BY_MODEL.get(path, {})

	get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", XP_BY_MODEL.get(path, 0.0))

	for item: StringName in loot:
		if randf() < loot[item]:
			get_tree().call_group(
				Inventory.GROUP, &"pick_up", CreatureLoot.as_left(item, _was_burned), 1
			)


func _fall() -> void:
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	set_process(false)

	if _last_striker is PlayerController:
		_reward_player()

	_animal.fall()
	died.emit()
