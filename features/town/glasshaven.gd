class_name Glasshaven
extends Node3D
## A rua que sobe do portão sul da cidade grande até o largo do chafariz, feita à mão
## (tools_src/build_glasshaven.py): catorze casas diferentes, o muro, o aqueduto seco, a oficina de
## vidro e o quarto do guarda da comporta. Cada peça tem duas malhas: a de perto, pedra por pedra, e
## a de longe, que também faz a sombra das duas. O caminho de cima (escada da casa-torre, ponte,
## canal) acaba no quarto; a saída dele é a carroça de feno do largo.
## Distâncias, luzes e prêmio são números do Claude; o dono não escolheu nenhum.

const MODEL_PATH: String = "res://art/glasshaven/%s.gltf"
## O chão não faz sombra: nada fica debaixo dele.
const FLAT: String = "pavement"
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.1
const LAMP_RANGE: float = 8.5
const FIRE_COLOR: Color = Color(1.0, 0.5, 0.2)
const FIRE_ENERGY: float = 2.6
const FIRE_RANGE: float = 6.0
const FIRE_SOUND: AudioStream = preload("res://art/audio/fire_loop.wav")
const WATER_SOUND: AudioStream = preload("res://art/audio/fountain_loop.wav")
const BASIN_WATER: ShaderMaterial = preload("res://art/materials/water.tres")
const BASIN_RADIUS: float = 2.24
const BOWL_RADIUS: float = 1.02
const BOWL_LIFT: float = 1.02
## O baú do quarto, ao pé da cama do guarda.
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
const CHEST_AT: Vector3 = Vector3(6.1, 19.56, -83.9)
const CHEST_TURN: float = 125.0
const CHEST_LOOT: Dictionary[StringName, int] = {&"mana_crystal": 1, &"health_potion": 2}
const CHEST_COINS: int = 80
## Pedra e reboco com limo e sujeira no pé dos muros, medido do caminho mais perto: um ponto da rua
## a cada tantos do gerador, e a escada da padeira do pé ao topo.
const AGED_MATERIALS: Array[ShaderMaterial] = [
	preload("res://art/materials/haven_stone.tres"),
	preload("res://art/materials/haven_plaster.tres"),
]
const STRETCH_POINTS: int = 4
const BAKERS_STEPS: Array[Vector3] = [Vector3(-11.6, 1.7, -30.0), Vector3(-11.6, 14.0, -62.0)]

var chest: DungeonChest
var folk: GlasshavenFolk = GlasshavenFolk.new()
var crowd: HavenCrowd
var back_folk: HavenBackFolk
var hens: HavenHens
var gutters: RainGutters = RainGutters.new()
var kite: GlasshavenKite = GlasshavenKite.new()
var doves: SquareDoves = SquareDoves.new()

var _day_night: DayNightCycle
var _listener: Node3D


func _init(place: WildsPlace, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Glasshaven"
	_day_night = day_night
	_listener = listener
	position = Vector3(
		GlasshavenSite.GATE.x,
		place.floor_at(GlasshavenSite.GATE.x, GlasshavenSite.GATE.y),
		GlasshavenSite.GATE.y
	)

	_age_the_walls()

	for piece: String in GlasshavenSite.document()["pieces"]:
		add_child(BuiltPiece.raise(MODEL_PATH, piece, piece != FLAT))

	add_child(GlasshavenProps.new(place.layout.relief))
	add_child(LampRow.new(_lamps(), day_night))
	add_child(HavenLamps.of(place, position, day_night))

	for hearth in GlasshavenSite.spots_of("fires"):
		_kindle(hearth)

	for mouth in GlasshavenSite.spots_of("smoke"):
		_smoke_from(mouth)

	for basin in GlasshavenSite.spots_of("water"):
		_fill(basin)

	_hide_chest()
	folk.street = self
	folk.listener = listener
	folk.places = [place]
	add_child(folk)
	crowd = HavenCrowd.new(place, listener)
	add_child(crowd)
	back_folk = HavenBackFolk.new(place, listener)
	add_child(back_folk)
	add_child(HavenSquareFolk.new(place, listener))
	hens = HavenHens.new(place, listener, day_night)
	add_child(hens)
	add_child(gutters)
	add_child(GutterCats.new(gutters, listener))
	add_child(HavenAlleyLights.lanterns(place, listener, day_night))
	add_child(HavenAlleyLights.hearths(place, listener))
	doves.listener = listener
	doves.day_night = day_night
	add_child(doves)
	add_child(kite)


## Um ponto da planta (leste, norte, altura) neste nó.
static func spot(east: float, north: float, height: float) -> Vector3:
	return Vector3(east, height, -north)


## O caminho em trechos (começo e fim, no mundo), de onde sai a altura do pé de cada muro.
func stretches() -> PackedVector3Array:
	var street: Array[Vector3] = GlasshavenSite.street()
	var found: PackedVector3Array = PackedVector3Array()

	for first in range(0, street.size() - 1, STRETCH_POINTS):
		found.append(position + street[first])
		found.append(position + street[mini(first + STRETCH_POINTS, street.size() - 1)])

	for end in BAKERS_STEPS:
		found.append(position + end)

	return found


func _age_the_walls() -> void:
	var ends: PackedVector3Array = stretches()

	for material in AGED_MATERIALS:
		material.set_shader_parameter(&"stretches", ends)
		@warning_ignore("integer_division")
		material.set_shader_parameter(&"stretch_count", ends.size() / 2)


## As lanternas na ordem em que a rua sobe: é nela que elas acendem.
func _lamps() -> Array[OmniLight3D]:
	var street: Array[Vector3] = GlasshavenSite.street()
	var spots: Array[Vector3] = GlasshavenSite.spots_of("lamps")
	var lamps: Array[OmniLight3D] = []
	var rank: Callable = func(lamp: Vector3) -> int:
		var distances: Array = street.map(lamp.distance_squared_to)

		return distances.find(distances.min())

	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return rank.call(a) < rank.call(b))

	for lamp in spots:
		lamps.append(BuiltPiece.lamp(lamp, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))

	return lamps


## A boca de um forno: acesa de dia e de noite, com o estalo do fogo.
func _kindle(at: Vector3) -> void:
	add_child(BuiltPiece.lamp(at, FIRE_COLOR, FIRE_ENERGY, FIRE_RANGE))
	add_child(_voice(FIRE_SOUND, at, 14.0, -8.0))


func _smoke_from(at: Vector3) -> void:
	var mouth: Marker3D = Marker3D.new()

	mouth.position = at
	mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
	add_child(mouth)


## A água da bacia e a da taça, que valem como água do jogo (respingo, anéis).
func _fill(at: Vector3) -> void:
	_add_pool(at, BASIN_RADIUS)
	_add_pool(at + Vector3.UP * BOWL_LIFT, BOWL_RADIUS)
	add_child(_voice(WATER_SOUND, at, 26.0, -10.0))


func _add_pool(at: Vector3, radius: float) -> void:
	var pool: WaterPool = WaterPool.new()
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()

	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 32
	disc.rings = 1
	disc.material = BASIN_WATER
	sheet.mesh = disc
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.radius = radius
	pool.depth = 0.5
	pool.surface_material = BASIN_WATER
	pool.position = at
	pool.add_child(sheet)
	add_child(pool)


func _voice(sound: AudioStream, at: Vector3, reach: float, volume: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = sound
	voice.position = at
	voice.max_distance = reach
	voice.volume_db = volume
	voice.bus = &"Ambient"
	voice.autoplay = true

	return voice


func _hide_chest() -> void:
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = CHEST_LOOT
	chest.coins = CHEST_COINS
	chest.position = CHEST_AT
	chest.rotation_degrees.y = CHEST_TURN
	add_child(chest)
