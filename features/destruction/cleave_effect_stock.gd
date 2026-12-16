class_name CleaveEffectStock
extends Node
## Lâminas do corte (CleaveEffect) já montadas na cena antes do golpe: instanciar a cena de cada
## lâmina no quadro do golpe (até seis num corte riscado, com as partículas de cada uma) era o
## quadro mais caro do corte. O estoque enche uma por passo de física, quando o jogo começa e de
## novo a cada carga, e o golpe só pega as prontas; as usadas se apagam sozinhas no fim. Nó comum
## (não Node3D): as lâminas ficam no espaço do mundo, sem herdar o lugar de quem conjura.

const EFFECT_SCENE: PackedScene = preload("res://features/destruction/cleave_effect.tscn")
## Um corte riscado solta até CleaveStroke.MAX_PARTS lâminas de uma vez.
const SIZE: int = CleaveStroke.MAX_PARTS

var _waiting: Array[CleaveEffect] = []


func _physics_process(_delta: float) -> void:
	if _waiting.size() >= SIZE:
		set_physics_process(false)

		return

	_waiting.append(_make())


func waiting_count() -> int:
	return _waiting.size()


## Volta a encher o que o último golpe gastou (uma lâmina por passo de física).
func refill() -> void:
	set_physics_process(true)


## Uma lâmina pronta para play; sem nenhuma à espera (dois cortes colados), feita na hora.
func take() -> CleaveEffect:
	if _waiting.is_empty():
		return _make()

	return _waiting.pop_back()


func _make() -> CleaveEffect:
	var effect: CleaveEffect = EFFECT_SCENE.instantiate()

	add_child(effect)

	return effect
