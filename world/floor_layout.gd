class_name FloorLayout
extends RefCounted
## O plano do andar desenhado pelo dono (world/floors/floorN_layout.json): cidades, postos
## militares, focos de bandido, lago e chefes, em metros (x leste, z sul, vila no 0,0). Só lê.

const PATH: String = "res://world/floors/floor%d_layout.json"

var towns: Array = []
var posts: Array = []
var bandit_camps: Array = []
var bosses: Array = []
var lake: Dictionary = {}


## O plano do andar floor_number (1 é o primeiro); vazio se não houver arquivo.
static func of_floor(floor_number: int) -> FloorLayout:
	var layout: FloorLayout = FloorLayout.new()
	var path: String = PATH % floor_number
	var data: Variant

	if not FileAccess.file_exists(path):
		return layout

	data = JSON.parse_string(FileAccess.get_file_as_string(path))

	if data is Dictionary:
		layout.towns = data.get("towns", [])
		layout.posts = data.get("posts", [])
		layout.bandit_camps = data.get("bandit_camps", [])
		layout.bosses = data.get("bosses", [])
		layout.lake = data.get("lake", {})

	return layout


## Centro (x, z) de uma entrada do plano.
static func spot_of(entry: Dictionary) -> Vector2:
	return Vector2(entry.get("x", 0.0), entry.get("z", 0.0))


## O ponto cai dentro de uma cidade, vila ou posto (lugares sem bicho solto) ou no lago.
func is_settled_at(point: Vector2) -> bool:
	var in_lake: bool = (
		not lake.is_empty() and point.distance_to(spot_of(lake)) <= lake.get("radius", 0.0)
	)

	if in_lake:
		return true
	for town: Dictionary in towns:
		if _covers(town, point):
			return true
	for post: Dictionary in posts:
		if _covers(post, point):
			return true
	return false


## O ponto cai num foco de bandidos (só bandido nasce ali).
func is_in_camp(point: Vector2) -> bool:
	for camp: Dictionary in bandit_camps:
		if point.distance_to(spot_of(camp)) <= camp.get("radius", 0.0):
			return true
	return false


static func _covers(entry: Dictionary, point: Vector2) -> bool:
	var half: float = entry.get("size", 0.0) / 2.0
	var offset: Vector2 = (point - spot_of(entry)).abs()

	return offset.x <= half and offset.y <= half
