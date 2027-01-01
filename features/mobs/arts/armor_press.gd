class_name ArmorPress
extends PackHunt
## A caça do guerreiro vivo: a do bando (PackHunt), um de cada vez, mas quem o herói deixou para
## trás corre até a roda e até ele, em vez de segui-lo no passo: medido, com ele correndo o
## guerreiro golpeava uma vez por minuto. Números do Claude.

## Perto assim (m) do lugar dele, o passo da roda; de RUN_FROM.y em diante, a corrida inteira, mais
## depressa que o herói (5,2 m/s).
const RUN_FROM: Vector2 = Vector2(1.5, 5.0)
const RUN_SPEED: float = 5.7
## Correndo mais que isto ele vira para onde vai.
const FACES_WAY: float = 3.0
## Sem fôlego, logo depois da cadeia, ele só recua devagar.
const SPENT_SPEED: float = 0.9
## De que distância ele abre a cadeia, sorteada a cada investida: uma vez arrasta a espada de longe,
## outra chega até o corpo.
const OPENS_FROM: Vector2 = Vector2(2.6, 7.4)

var _was_closing: bool = false


func hunt(delta: float) -> void:
	super.hunt(delta)

	if _creature._is_closing and not _was_closing:
		_creature._artist.opens_from = _creature._random.randf_range(OPENS_FROM.x, OPENS_FROM.y)

	_was_closing = _creature._is_closing


## A que velocidade ele vai até um lugar a gap metros.
static func speed_to(gap: float, near: float) -> float:
	return lerpf(near, RUN_SPEED, smoothstep(RUN_FROM.x, RUN_FROM.y, gap))


func _speed(gap: float) -> float:
	var guard: ArmorGuard = ArmorGuard.held_by(_creature)

	if guard != null and guard.is_open():
		return SPENT_SPEED

	return speed_to(gap, super._speed(gap))


func _is_running() -> bool:
	return _velocity.length() > FACES_WAY


## De lado o peito dele fica no herói: o clipe do passo é que abre o quadril (ArmorGait).
func _front(to_prey: Vector3) -> Vector3:
	return to_prey
