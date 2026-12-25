class_name Glassworks
extends Node3D
## The great square of Glasshaven has buildings no other place has: the Great Cone, a brick furnace
## as tall as a hill with a crown of blown glass, open on four sides, where the glassblowers work
## round the fire; the long hall behind it where the glass cools; the Still Fountain, whose jets are
## glass; and the Glass Exchange, with its arcade and its belfry over the avenue. The owner asked
## that no landmark of one town be used in another. Pieces: tools_src/build_glassworks.py; places:
## GlassworksSite. Lights and sounds are Claude's numbers, the owner chose none.

const MODELS: String = "res://art/glassworks/%s.gltf"
const WATER: ShaderMaterial = preload("res://art/materials/water.tres")
const WATER_SOUND: AudioStream = preload("res://art/audio/fountain_loop.wav")
const FIRE_SOUND: AudioStream = Glasshaven.FIRE_SOUND
const POOL_RADIUS: float = 4.72
const POOL_HEIGHT: float = 0.74
const POOL_DEPTH: float = 0.6
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.42)
const LAMP_ENERGY: float = 2.2
const LAMP_RANGE: float = 11.0
const FIRE_COLOR: Color = Color(1.0, 0.5, 0.2)
const FIRE_ENERGY: float = 3.6
const FIRE_RANGE: float = 13.0
## Of the eight mouths, those that light the hall.
const FIRE_STEP: int = 2
const GLOW_COLOR: Color = Color(1.0, 0.66, 0.4)
const GLOW_ENERGY: float = 1.6
const GLOW_RANGE: float = 10.0

var folk: GlassworksFolk
var pool: WaterPool = WaterPool.new()

var _city: WildsPlace
var _day_night: DayNightCycle


func _init(city: WildsPlace, day_night: DayNightCycle, listener: Node3D) -> void:
	var middle: Vector2 = GlassworksSite.middle_of(city)
	var cone: Node3D
	var fountain: Node3D

	name = "Glassworks"
	_city = city
	_day_night = day_night
	cone = _raise("cone", middle + GlassworksSite.CONE, 0.0)
	cone.add_child(BuiltPiece.raise(MODELS, "lehr"))
	cone.add_child(_lamps_of("lehr"))
	_light_fires(cone)
	fountain = _raise("fountain", middle + GlassworksSite.FOUNTAIN, 0.0)
	_fill(fountain)
	_raise("exchange", GlassworksSite.exchange_of(city), PI)
	folk = GlassworksFolk.new(city, listener)
	add_child(folk)


## The piece with its lamps, on the ground of the city.
func _raise(piece: String, spot: Vector2, yaw: float) -> Node3D:
	var stand: Node3D = Node3D.new()

	stand.name = piece.to_pascal_case() + "Stand"
	stand.position = Vector3(spot.x, _city.floor_at(spot.x, spot.y), spot.y)
	stand.rotation.y = yaw
	stand.add_child(BuiltPiece.raise(MODELS, piece))
	stand.add_child(_lamps_of(piece))
	add_child(stand)

	return stand


func _lamps_of(piece: String) -> LampRow:
	var lamps: Array[OmniLight3D] = []

	for spot in GlassworksSite.spots_of(piece, "lamps"):
		lamps.append(BuiltPiece.lamp(spot, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))

	return LampRow.new(lamps, _day_night)


## The furnace never goes out: lit by day and by night, with its crackle and its smoke.
func _light_fires(cone: Node3D) -> void:
	var mouths: Array[Vector3] = GlassworksSite.spots_of("cone", "mouths")
	var smoke: Marker3D = Marker3D.new()

	for index in range(0, mouths.size(), FIRE_STEP):
		var ahead: Vector3 = mouths[index] * Vector3(1.25, 1.0, 1.25)

		cone.add_child(BuiltPiece.lamp(ahead, FIRE_COLOR, FIRE_ENERGY, FIRE_RANGE))

	for spot in GlassworksSite.spots_of("lehr", "glow"):
		cone.add_child(BuiltPiece.lamp(spot, GLOW_COLOR, GLOW_ENERGY, GLOW_RANGE))

	smoke.position = GlassworksSite.spots_of("cone", "smoke")[0]
	smoke.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
	cone.add_child(smoke)
	cone.add_child(_voice(FIRE_SOUND, Vector3.UP * 1.5, 20.0, -5.0))


func _fill(fountain: Node3D) -> void:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()

	disc.top_radius = POOL_RADIUS
	disc.bottom_radius = POOL_RADIUS
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 1
	disc.material = WATER
	sheet.mesh = disc
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.name = "Pool"
	pool.radius = POOL_RADIUS
	pool.depth = POOL_DEPTH
	pool.surface_material = WATER
	pool.position = Vector3.UP * POOL_HEIGHT
	pool.add_child(sheet)
	fountain.add_child(pool)
	fountain.add_child(_voice(WATER_SOUND, Vector3.UP, 26.0, -12.0))


static func _voice(
	sound: AudioStream, at: Vector3, reach: float, loud: float
) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = sound
	voice.position = at
	voice.max_distance = reach
	voice.volume_db = loud
	voice.autoplay = true

	return voice
