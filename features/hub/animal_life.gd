class_name AnimalLife
extends Node3D
## Vida dos bichos de pasto (vaca, porco, cavalo, zebra; pedido do dono): filho do FarmAnimal,
## apanha de qualquer golpe do mundo (grupo world_impact de Destruction.strike, o mesmo caminho dos
## bichos de luta), mostra o branco do golpe e a barra de vida no corpo dele (FarmAnimal.body, o
## CreatureBody dos bichos de luta), faz o bicho fugir de quem bateu e, sem vida, o derruba
## (FarmAnimal.fall: a morte do modelo e o sumiço).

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

var vitals: Vitals = Vitals.new()

var _animal: FarmAnimal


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
	vitals.take_damage(damage)

	if vitals.is_dead():
		return

	_animal.flee_from(impact.origin)


static func _health_of(animal: FarmAnimal) -> float:
	var path: String = animal.model_scene.resource_path if animal.model_scene != null else ""

	return HEALTH_BY_MODEL.get(path, DEFAULT_HEALTH)


func _fall() -> void:
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	set_process(false)
	_animal.fall()
	died.emit()
