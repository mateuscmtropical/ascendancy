class_name DelveTactics
extends ArmorTactics
## A Delvemaw, o verme que nada na terra do pomar. Ela espera e anda por baixo, com o monte de
## terra à vista de quem olha o chão; bater no monte dói pouco nela, mas a desenterra. Depois de
## despencar, a cabeça fica presa no chão e o golpe dói mais: é a hora de bater. Referências: os
## vermes do deserto de Zelda e de Monster Hunter. Números do Claude.

const ROLE: String = "delvemaw"
const SIGHT: float = 13.0
const BURIED_WOUND: float = 0.3
const STUCK_WOUND: float = 1.6

var _creature: WeakRef


func _init() -> void:
	role = ROLE
	is_silent = true


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	_creature = weakref(creature)

	return usual


func sight(_species: Creature.Species) -> float:
	return SIGHT


func has_shield() -> bool:
	return false


func wound_scale() -> float:
	var creature: Creature = _creature.get_ref() if _creature != null else null
	var model: DelvemawModel = creature._body._model as DelvemawModel if creature != null else null

	if model == null:
		return 1.0

	if model.is_buried():
		return BURIED_WOUND

	return STUCK_WOUND if model.is_stuck() else 1.0
