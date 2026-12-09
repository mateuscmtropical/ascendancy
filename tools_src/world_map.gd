extends SceneTree
## Mapa do mundo do primeiro andar visto de cima, tirado direto do gerador (sem GPU nem câmera):
## relevo sombreado, água, mata, serra, estradas, a vila, os lugares do plano do andar
## (WildsPlace: miolo em terra batida) e os lugares dos bandos de bichos (CreatureRings).
## Escreve <saída>.png (1 px = METERS_PER_PIXEL m, norte = -Z em cima) e <saída>.json com a
## escala, os lugares e os bandos; tools_src/world_map_labels.py põe grade, nomes e legenda.
## Uso: godot --headless --path . -s tools_src/world_map.gd -- --out=<caminho sem extensão>
## [--seed=N] [--half=metros] [--mpp=metros por pixel]

const METERS_PER_PIXEL: float = 2.0
const DEFAULT_HALF_SIZE: float = 800.0
const LIGHT_DIRECTION: Vector2 = Vector2(-0.7, -0.7)
const SHADE_STRENGTH: float = 0.09
const WATER: Color = Color8(70, 140, 215)
const ROAD: Color = Color8(196, 168, 118)
const TOWN: Color = Color8(214, 196, 168)
const PACKED_EARTH: Color = Color8(170, 138, 98)
const MEADOW: Color = Color8(126, 178, 86)
const FOREST: Color = Color8(46, 112, 56)
const ROCK: Color = Color8(150, 142, 134)
const SNOW: Color = Color8(238, 238, 242)
const SNOW_HEIGHT: Vector2 = Vector2(150.0, 200.0)

var _meters_per_pixel: float = METERS_PER_PIXEL


func _initialize() -> void:
	var arguments: Dictionary = _arguments()
	var world_seed: int = int(arguments.get("--seed", str(Wilds.DEFAULT_SEED)))
	_meters_per_pixel = float(arguments.get("--mpp", str(METERS_PER_PIXEL)))
	var half_size: float = float(arguments.get("--half", str(DEFAULT_HALF_SIZE)))
	var out: String = arguments.get("--out", "user://world_map")
	var clearing: WildsClearing = WildsClearing.hub_default()
	var terrain: WildsTerrain = WildsTerrain.new(world_seed, 0, clearing)
	var side: int = int(half_size * 2.0 / _meters_per_pixel)
	var heights: PackedFloat32Array = _heights(terrain, side, half_size)
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGB8)

	for index in side * side:
		var pixel: Vector2i = Vector2i(index % side, index / side)

		image.set_pixelv(pixel, _color(terrain, clearing, heights, pixel, side, half_size))

	image.save_png(out + ".png")
	_save_sites(out + ".json", world_seed, half_size, terrain, clearing)
	print("MAP %s.png %dx%d seed=%d" % [out, side, side, world_seed])
	quit()


func _arguments() -> Dictionary:
	var found: Dictionary = {}

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		found[parts[0]] = parts[1] if parts.size() > 1 else ""

	return found


func _point(pixel: Vector2i, half_size: float) -> Vector2:
	return Vector2(pixel) * _meters_per_pixel - Vector2.ONE * half_size


func _heights(terrain: WildsTerrain, side: int, half_size: float) -> PackedFloat32Array:
	var heights: PackedFloat32Array = PackedFloat32Array()

	heights.resize(side * side)

	for index in side * side:
		var point: Vector2 = _point(Vector2i(index % side, index / side), half_size)

		heights[index] = terrain.height_at(point.x, point.y)

	return heights


func _color(
	terrain: WildsTerrain,
	clearing: WildsClearing,
	heights: PackedFloat32Array,
	pixel: Vector2i,
	side: int,
	half_size: float
) -> Color:
	var point: Vector2 = _point(pixel, half_size)
	var height: float = heights[pixel.y * side + pixel.x]

	if WildsClearing.HUB_CITY_CUTOUT.has_point(point):
		return TOWN

	if terrain.clearing.pads.is_built(point.x, point.y):
		return PACKED_EARTH

	if terrain.is_water_at(point.x, point.y):
		return WATER

	if terrain.is_road_at(point.x, point.y):
		return ROAD

	var ground: Color = MEADOW.lerp(
		FOREST, clampf(terrain.forest_share(point.x, point.y), 0.0, 1.0)
	)
	var rock: Color = ROCK.lerp(SNOW, smoothstep(SNOW_HEIGHT.x, SNOW_HEIGHT.y, height))

	ground = ground.lerp(rock, clampf(terrain.mountain_share(point.x, point.y) * 1.6, 0.0, 1.0))

	var shade: float = _shade(heights, pixel, side)

	return ground.lightened(shade) if shade > 0.0 else ground.darkened(-shade)


## Luz de noroeste: a encosta virada para ela clareia, a de trás escurece.
func _shade(heights: PackedFloat32Array, pixel: Vector2i, side: int) -> float:
	var east: int = mini(pixel.x + 1, side - 1)
	var south: int = mini(pixel.y + 1, side - 1)
	var here: float = heights[pixel.y * side + pixel.x]
	var slope: Vector2 = Vector2(
		heights[pixel.y * side + east] - here, heights[south * side + pixel.x] - here
	)

	return clampf(-slope.dot(LIGHT_DIRECTION) * SHADE_STRENGTH, -0.45, 0.45)


## Um lugar do plano do andar para o mapa: nome, tipo, centro, lado do miolo e do chão limpo.
func _place_entry(place: WildsPlace) -> Dictionary:
	return {
		"name": place.name,
		"kind": WildsPlace.Kind.keys()[place.kind],
		"x": place.center.x,
		"z": place.center.y,
		"core": place.core_half * 2.0,
		"clear": place.clear_half * 2.0,
		"levels": place.levels.size(),
	}


func _save_sites(
	path: String, world_seed: int, half_size: float, terrain: WildsTerrain, clearing: WildsClearing
) -> void:
	var rings: CreatureRings = CreatureRings.new()
	var sites: Array = []

	rings.clearing = clearing
	rings.is_water = terrain.is_water_at
	rings.place_sites(world_seed)

	for site in rings.sites():
		(
			sites
			. append(
				{
					"species": Creature.Species.keys()[site.species],
					"x": site.spot.x,
					"z": site.spot.z,
					"leader": site.has_leader,
				}
			)
		)

	rings.free()

	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)

	(
		file
		. store_string(
			(
				JSON
				. stringify(
					{
						"seed": world_seed,
						"half": half_size,
						"meters_per_pixel": _meters_per_pixel,
						"town": [-102.0, -96.0, 204.0, 184.0],
						"sites": sites,
						"places": terrain.clearing.pads.places.map(_place_entry),
					},
					"  "
				)
			)
		)
	)
