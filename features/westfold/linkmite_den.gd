class_name LinkmiteDen
extends CreaturePen
## Os Linkmites em volta do pedaço que caiu do elo de Westfold: comem o ferro. Quantos e onde:
## números do Claude.

const SPOTS: Array[Vector2] = [
	Vector2(-7.5, 3.0), Vector2(6.8, 5.2), Vector2(2.0, -8.4), Vector2(-4.0, -7.0)
]
const ROAM: float = 26.0

var _ground: Callable


func _init(ground: Callable) -> void:
	name = "LinkmiteDen"
	_ground = ground
	species = Creature.Species.LINKMITE
	area = Rect2(WestfoldSite.SHARD - Vector2.ONE * ROAM, Vector2.ONE * ROAM * 2.0)

	for offset in SPOTS:
		spots.append(WestfoldSite.SHARD + offset)
		roles.append(LinkmiteTactics.ROLE)


func floor_at(x: float, z: float) -> float:
	return _ground.call(x, z)
