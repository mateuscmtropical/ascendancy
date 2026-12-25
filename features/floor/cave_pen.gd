class_name CavePen
extends CreaturePen
## O posto de um bando dentro de uma caverna: o chão sobe e desce (CaveFloor) em vez de ser plano.
## Quem guarda a boca fica no terreiro, onde o chão é o do mundo.

## A boca fica no zero da planta: daqui para fora, sem chão de caverna, é terreiro.
const YARD_FROM: float = 1.0

var cave_floor: CaveFloor
## O zero da planta no mundo.
var origin: Vector3
## Para que lado de z a caverna entra na terra (1 ou -1); do outro lado é o terreiro.
var inward: float = 1.0
## O chão do mundo, func(x, z) -> float; sem ele o terreiro é plano, na altura da boca.
var yard: Callable


## NAN só na rocha: o bando com o meio sem chão não nasce (CreatureRings).
func floor_at(x: float, z: float) -> float:
	var height: float = origin.y + cave_floor.height_at(x - origin.x, z - origin.z)

	if not is_nan(height) or (z - origin.z) * inward > YARD_FROM:
		return height

	height = yard.call(x, z) if yard.is_valid() else NAN

	return origin.y if is_nan(height) else height
