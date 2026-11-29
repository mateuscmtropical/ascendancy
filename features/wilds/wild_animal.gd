class_name WildAnimal
extends FarmAnimal
## Bicho solto no mundo gerado: o passeio do FarmAnimal num pasto quadrado em volta de onde nasceu,
## pisando no relevo, e parado de todo (sem IA nem animação) quando está longe da câmera.

## (x, z) -> altura do chão; NAN onde o pedaço não está carregado (o bicho mantém a altura).
var ground: Callable

var _is_frozen: bool = false


func _physics_process(delta: float) -> void:
	super(delta)
	_stick_to_ground()


## Congela (longe) ou solta (perto): sem passo de física e com a animação parada.
func set_frozen(frozen: bool) -> void:
	if frozen == _is_frozen:
		return

	_is_frozen = frozen
	set_physics_process(not frozen)

	if _animation_player != null:
		_animation_player.active = not frozen


func is_frozen() -> bool:
	return _is_frozen


func _stick_to_ground() -> void:
	var height: float

	if not ground.is_valid():
		return

	height = ground.call(global_position.x, global_position.z)

	if is_nan(height):
		return

	global_position.y = height
