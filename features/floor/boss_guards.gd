class_name BossGuards
extends Node3D
## Os guardas do chefe (BossCatalog "guards": quantos em cada fase, "guard_species"): nascem na
## beira da arena quando a luta começa e de novo quando ele jura a segunda fase, como os sentinelas
## do Illfang (SAO, andar 1); o slime grande se parte em slimes comuns. Somem quando a luta acaba.

## Onde nascem, em parte do raio da arena, espalhados em volta do chefe.
const RING_SHARE: float = 0.55

var _members: Array[Creature] = []


## Os guardas da fase phase do chefe id, já caçando prey.
func call_in(id: StringName, phase: int, radius: float, prey: Node3D, ground: Callable) -> void:
	var info: Dictionary = BossCatalog.of(id)
	var count: int = info.get("guards", {}).get(phase, 0)

	for index in count:
		_add(info.get("guard_species", info["species"]), TAU * (index + 0.5) / count, radius)

	for guard in _members.slice(_members.size() - count):
		guard.prey = prey
		guard.ground = ground
		guard.alert()


func dismiss() -> void:
	for guard in _members.filter(is_instance_valid):
		guard.queue_free()

	_members.clear()


func members() -> Array[Creature]:
	return _members.filter(is_instance_valid)


func _add(species: Creature.Species, angle: float, radius: float) -> void:
	var guard: Creature = Creature.new()

	guard.species = species
	guard.position = Vector3(sin(angle), 0.0, cos(angle)) * radius * RING_SHARE
	guard.group = _members
	_members.append(guard)
	add_child(guard)
