class_name SimActor
extends RefCounted
## Um ator da simulação (morador, bicho, carroça, Boitatá) lido de fora: sem mexer no jogo, só
## pergunta ao nó onde está, se quer andar e em que estado está. Cada tipo tem seu leitor.

enum Kind { NPC, HERD, CARRIAGE, BOITATA }

const KIND_NAMES: Dictionary[Kind, String] = {
	Kind.NPC: "npc",
	Kind.HERD: "herd",
	Kind.CARRIAGE: "carriage",
	Kind.BOITATA: "boitata",
}
## Altura (m) da esfera que confere se o corpo está enfiado em colisão sólida.
const PROBE_HEIGHT_BY_KIND: Dictionary[Kind, float] = {
	Kind.NPC: 1.0,
	Kind.HERD: 0.9,
	Kind.CARRIAGE: 1.2,
	Kind.BOITATA: 1.0,
}
## Parado perto do alvo não é travado: o bicho de pasto desacelera até 0,15 m/s ao chegar.
const BOITATA_ARRIVAL: float = 4.0
## Estado do morador andando: "walking:<índice do ponto>". Cada ponto é um estado; quem tem pausa
## zero passa pela parada em um quadro só e a leitura a cada 0,25 s nunca a veria.
const WALKING_STATE: String = "walking"

var id: String
var kind: Kind
var node: Node3D

var _readers: Dictionary[Kind, Callable] = {
	Kind.NPC: _read_npc,
	Kind.HERD: _read_herd,
	Kind.CARRIAGE: _read_carriage,
	Kind.BOITATA: _read_boitata,
}


func _init(actor_id: String, actor_kind: Kind, actor_node: Node3D) -> void:
	id = actor_id
	kind = actor_kind
	node = actor_node


func kind_name() -> String:
	return KIND_NAMES[kind]


func is_alive() -> bool:
	return is_instance_valid(node) and node.is_inside_tree()


## Retrato do ator agora: position, wants_move, state e, quando o tipo tem, blockers (círculos),
## pen (pasto) e ground (altura do chão que o bicho usa).
func read() -> Dictionary:
	var reader: Callable = _readers[kind]

	return reader.call()


func _read_npc() -> Dictionary:
	var is_walking: bool = node.get("_patrol_state") == WalkingNpc.PatrolState.WALKING
	var walking_state: String = "%s:%d" % [WALKING_STATE, node.get("_target_index")]

	return {
		"position": node.global_position,
		"wants_move": is_walking,
		"state": walking_state if is_walking else "paused",
	}


## Vaca, cavalo, porco ou zebra (CreatureHerd).
func _read_herd() -> Dictionary:
	var creature: Creature = node as Creature
	var to_target: Vector3 = creature._flat(creature._wander_target - node.global_position)
	var is_grazing: bool = creature.mood() == Creature.Mood.WANDER
	var is_still: bool = is_grazing and to_target.length() <= CreatureHerd.ARRIVAL_DISTANCE
	var sample: Dictionary = {
		"position": node.global_position,
		"wants_move": not is_still,
		"state": Creature.Mood.keys()[creature.mood()].to_lower(),
	}

	if creature.pen.has_area():
		sample["pen"] = creature.pen

	if creature.ground.is_valid():
		sample["ground"] = creature.ground.call(node.global_position.x, node.global_position.z)

	return sample


func _read_carriage() -> Dictionary:
	return {"position": node.global_position, "wants_move": true, "state": "route"}


func _read_boitata() -> Dictionary:
	var boitata: Boitata = node as Boitata
	var chest: Vector3 = boitata.chest_point()
	var target: Vector3 = boitata.brain.travel_target
	var distance_to_target: float = Vector2(chest.x - target.x, chest.z - target.z).length()
	var is_travelling: bool = (
		boitata.brain.travel_speed > 0.1 and distance_to_target > BOITATA_ARRIVAL
	)

	return {
		"position": chest,
		"wants_move": is_travelling,
		"state": BoitataBrain.State.keys()[boitata.brain.state],
	}
