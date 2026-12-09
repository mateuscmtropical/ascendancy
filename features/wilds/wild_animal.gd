class_name WildAnimal
extends FarmAnimal
## Bicho solto no mundo gerado: o passeio do FarmAnimal num pasto quadrado em volta de onde nasceu,
## pisando no relevo, parando na beira da água, e parado de todo (sem IA nem animação) quando
## está longe da câmera.

## O modelo olha para +Z; confere a água a esta distância à frente do focinho.
const WATER_LOOKAHEAD: float = 1.2

## (x, z) -> altura do chão; NAN onde o pedaço não está carregado (o bicho mantém a altura).
var ground: Callable
## (x, z) -> se ali é rio ou lago; o bicho para antes de entrar.
var is_water: Callable

var _is_frozen: bool = false


func _physics_process(delta: float) -> void:
	_stop_at_the_water()
	super(delta)
	_stick_to_ground()


## Congela (longe) ou solta (perto): sem passo de física e com a animação parada. Quem está
## morrendo fica como está, para a morte tocar até o fim (FarmAnimal.fall).
func set_frozen(frozen: bool) -> void:
	if frozen == _is_frozen or is_down:
		return

	_is_frozen = frozen
	set_physics_process(not frozen and not is_down)

	if _animation_player != null:
		_animation_player.active = not frozen


func is_frozen() -> bool:
	return _is_frozen


func _stop_at_the_water() -> void:
	var ahead: Vector3 = global_position + global_transform.basis.z * WATER_LOOKAHEAD

	if _mood != Mood.WALKING or not is_water.is_valid():
		return

	if is_water.call(ahead.x, ahead.z):
		_start_grazing()


func _stick_to_ground() -> void:
	var height: float

	if not ground.is_valid():
		return

	height = ground.call(global_position.x, global_position.z)

	if is_nan(height):
		return

	global_position.y = height
