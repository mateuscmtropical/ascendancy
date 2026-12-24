class_name BossGuards
extends Node3D
## Os guardas do chefe (BossCatalog "guards": quantos em cada fase, "guard_species"): nascem na
## beira da arena quando a luta começa e de novo quando ele jura a segunda fase, como os sentinelas
## do Illfang (SAO, andar 1); o slime grande se parte em slimes comuns. Somem quando a luta acaba.
## Um golpe de cada vez: com o do chefe a caminho, ou o de outro guarda, eles esperam. Quem apanha
## de dois lados ao mesmo tempo não tem o que ler (a regra dos grupos de Ghost of Tsushima e DMC).

## Onde nascem, em parte do raio da arena, espalhados em volta do chefe.
const RING_SHARE: float = 0.55
## Com o acerto do chefe a menos disto, guarda não começa golpe. Número do Claude.
const BOSS_FIRST_SECONDS: float = 1.3
const WAIT_SECONDS: float = 0.3

var boss: Boss

var _members: Array[Creature] = []


func _physics_process(_delta: float) -> void:
	var is_boss_striking: bool = (
		is_instance_valid(boss) and boss.seconds_to_strike() < BOSS_FIRST_SECONDS
	)
	var guards: Array[Creature] = members()
	var is_one_striking: bool = guards.any(
		func(guard: Creature) -> bool: return guard.is_winding_up()
	)

	if not is_boss_striking and not is_one_striking:
		return

	for guard in guards:
		if not guard.is_winding_up():
			guard._recover = maxf(guard._recover, WAIT_SECONDS)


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
