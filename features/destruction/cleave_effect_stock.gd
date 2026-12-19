class_name CleaveEffectStock
extends Node
## Lâminas do corte (CleaveEffect) já montadas na cena antes do golpe: instanciar a cena de cada
## lâmina no quadro do golpe (até seis num corte riscado, com as partículas de cada uma) era o
## quadro mais caro do corte. O estoque enche aos poucos, quando o jogo começa e de novo a cada
## carga: uma lâmina ou um estouro dela (CleaveEffect.build_burst) por passo de física, que uma
## lâmina inteira num passo só custava 4 ms. O golpe pega as prontas; a que ainda não acabou
## termina de se montar no play, e as usadas se apagam sozinhas no fim. Nó comum (não Node3D): as
## lâminas ficam no espaço do mundo, sem herdar o lugar de quem conjura.

const EFFECT_SCENE: PackedScene = preload("res://features/destruction/cleave_effect.tscn")
## Um corte riscado solta até CleaveStroke.MAX_PARTS lâminas de uma vez.
const SIZE: int = CleaveStroke.MAX_PARTS

var _waiting: Array[CleaveEffect] = []


func _physics_process(_delta: float) -> void:
	if not _waiting.is_empty() and not _waiting[-1].has_all_bursts():
		_waiting[-1].build_burst()

		return

	if _waiting.size() >= SIZE:
		set_physics_process(false)

		return

	_waiting.append(_make())


func waiting_count() -> int:
	return _waiting.size()


## Todas as lâminas à espera, e cada uma com todos os estouros?
func is_full() -> bool:
	return _waiting.size() >= SIZE and _waiting[-1].has_all_bursts()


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
