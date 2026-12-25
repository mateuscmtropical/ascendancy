class_name HoarTactics
extends ArmorTactics
## A Hoarskull: depois de estilhaçar, os cacos estão longe e a caveira, nua: o golpe dói mais. É a
## hora de bater. Números do Claude.

const ROLE: String = "hoarskull"
const SIGHT: float = 14.0
const BARE_WOUND: float = 1.8

var _creature: WeakRef


func _init() -> void:
	role = ROLE


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	_creature = weakref(creature)

	return usual


func sight(_species: Creature.Species) -> float:
	return SIGHT


func has_shield() -> bool:
	return false


func wound_scale() -> float:
	var creature: Creature = _creature.get_ref() if _creature != null else null
	var model: HoarskullModel = (
		creature._body._model as HoarskullModel if creature != null else null
	)

	return BARE_WOUND if model != null and model.is_bare() else 1.0
