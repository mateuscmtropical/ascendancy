class_name CapTactics
extends ArmorTactics
## A Murkcap: com o chapéu fechado até o chão, a espada resvala; espera-se ela abrir, fora da
## nuvem. Números do Claude.

const ROLE: String = "murkcap"
const SHUT_WOUND: float = 0.25

var _creature: WeakRef


func _init() -> void:
	role = ROLE


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	_creature = weakref(creature)

	return usual


func sight(species: Creature.Species) -> float:
	return CreatureStats.AGGRO_BY_SPECIES[species]


func has_shield() -> bool:
	return false


func wound_scale() -> float:
	var creature: Creature = _creature.get_ref() if _creature != null else null
	var artist: CreatureArtist = creature._artist if creature != null else null

	if artist == null or not artist._move.has("shut"):
		return 1.0

	return SHUT_WOUND if artist._clock < artist._move["shut"] else 1.0
