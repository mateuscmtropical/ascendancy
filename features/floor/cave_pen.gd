class_name CavePen
extends CreaturePen
## O posto de um bando dentro de uma caverna: o chão sobe e desce (CaveFloor) em vez de ser plano.

var cave_floor: CaveFloor
## O zero da planta no mundo.
var origin: Vector3


func floor_at(x: float, z: float) -> float:
	return origin.y + cave_floor.height_at(x - origin.x, z - origin.z)
