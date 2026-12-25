class_name ThresherField
extends CreaturePen
## Um espantalho de Westfold, no meio de um talhão grande, na cruz dele (Westfold põe a madeira).
## Cada um é um bando só dele: mexer com um não chama o campo inteiro. São bichos desde o começo do
## dia, e ninguém avisa: ThresherTactics diz quando andam. Quantos e onde: números do Claude.

const COUNT: int = 14
## O talhão tem de ter esta folga em volta do espantalho.
const ROOM: float = 13.0
## Até onde persegue, da cruz (m).
const ROAM: float = 60.0

static var _posts: Array[Vector2] = []

var _ground: Callable


func _init(place: Vector2, ground: Callable) -> void:
	name = "ThresherField"
	_ground = ground
	species = Creature.Species.THRESHER
	area = Rect2(place - Vector2.ONE * ROAM, Vector2.ONE * ROAM * 2.0)
	spots = [place]
	facings = [rad_to_deg(facing_at(place))]
	roles = [ThresherTactics.ROLE]


static func all_on(ground: Callable) -> Array[CreaturePen]:
	var found: Array[CreaturePen] = []

	for place in posts():
		found.append(ThresherField.new(place, ground))

	return found


func floor_at(x: float, z: float) -> float:
	return _ground.call(x, z)


static func posts() -> Array[Vector2]:
	if _posts.is_empty():
		_posts = WestfoldSite.plot_centers(WestfoldSite.Crop.WHEAT, ROOM)
		_posts.append_array(WestfoldSite.plot_centers(WestfoldSite.Crop.PALE, ROOM))
		_posts = _posts.slice(0, COUNT + 1)

	return _posts.slice(0, COUNT)


## A cruz seguinte à do último: a do espantalho que não é bicho (StrayScarecrow).
static func spare_post() -> Vector2:
	posts()

	return _posts[COUNT]


## Todos olham para a estrada: é de lá que vêm os corvos, dizem na vila.
static func facing_at(place: Vector2) -> float:
	var way: Vector2 = WestfoldSite.HALT - place

	return atan2(way.x, way.y)
