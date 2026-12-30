class_name GreatGlasshouse
extends Node3D
## The Great Glasshouse of Glasshaven: a hall under a glass dome on a terrace over the roofs, built
## round the Skyseed, a turquoise tree whose blossoms light at night; three wings of orchard, ferns
## and herbs, a gallery up a winding stair, a plank walk over the west wing and the clock tower at
## its end, whose top is the best view of the city and holds a chest.
## Pieces: tools_src/build_conservatory.py. The place in the city: GlasshouseSite. Lights, prize and
## sounds are Claude's numbers, the owner chose none.

const MODELS: String = "res://art/conservatory/%s.gltf"
const PANES: String = "glasshouse_panes"
const PIECES: Array[String] = [
	"glasshouse_terrace", "glasshouse", "glasshouse_garden", "clock_tower"
]
const WATER: ShaderMaterial = preload("res://art/materials/water.tres")
const WATER_SOUND: AudioStream = preload("res://art/audio/fountain_loop.wav")
const POOL_RADIUS: float = 5.0
const POOL_DEPTH: float = 0.35
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.42)
const LAMP_ENERGY: float = 2.4
const LAMP_RANGE: float = 11.0
const TREE_COLOR: Color = Color(0.5, 0.95, 0.86)
const TREE_ENERGY: float = 3.0
const TREE_RANGE: float = 15.0
## Of the seven boughs, those that light the hall.
const TREE_LAMP_STEP: int = 2
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
const CHEST_LOOT: Dictionary[StringName, int] = {&"mana_crystal": 2, &"stamina_potion": 2}
const CHEST_COINS: int = 150
const CHEST_TURN: float = -90.0

var clock: GreatClock
var chest: DungeonChest
var folk: GlasshouseFolk
var pool: WaterPool = WaterPool.new()


func _init(city: WildsPlace, day_night: DayNightCycle, listener: Node3D) -> void:
	var middle: Vector2 = GlasshouseSite.lot(city).get_center()

	name = "GreatGlasshouse"
	position = Vector3(middle.x, city.floor_at(middle.x, middle.y), middle.y)

	for piece in PIECES:
		add_child(BuiltPiece.raise(MODELS, piece))

	_glaze()
	_fill_pool()
	add_child(LampRow.new(_lamps(), day_night))
	clock = GreatClock.new(day_night)
	add_child(clock)
	_hide_chest()
	folk = GlasshouseFolk.new(city, listener)
	add_child(folk)


## The glass is one light mesh, seen from any distance and with no shadow of its own.
func _glaze() -> void:
	var panes: Node3D = (load(MODELS % PANES) as PackedScene).instantiate()

	panes.name = "Panes"

	for sheet: GeometryInstance3D in panes.find_children("*", "GeometryInstance3D", true, false):
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(panes)


func _fill_pool() -> void:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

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
	pool.position = GlasshouseSite.spots_of("glasshouse_garden", "pool")[0]
	pool.add_child(sheet)
	add_child(pool)
	voice.stream = WATER_SOUND
	voice.max_distance = 24.0
	voice.volume_db = -12.0
	voice.autoplay = true
	voice.position = pool.position + Vector3.UP
	add_child(voice)


func _lamps() -> Array[OmniLight3D]:
	var found: Array[OmniLight3D] = []
	var blossoms: Array[Vector3] = GlasshouseSite.spots_of("glasshouse_garden", "blossoms")

	for piece: String in ["glasshouse_terrace", "clock_tower"]:
		for spot in GlasshouseSite.spots_of(piece, "lamps"):
			found.append(BuiltPiece.lamp(spot, LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE))

	for index in range(0, blossoms.size(), TREE_LAMP_STEP):
		found.append(BuiltPiece.lamp(blossoms[index], TREE_COLOR, TREE_ENERGY, TREE_RANGE))

	return found


func _hide_chest() -> void:
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = CHEST_LOOT
	chest.coins = CHEST_COINS
	chest.position = GlasshouseSite.spots_of("clock_tower", "chest")[0]
	chest.rotation_degrees.y = CHEST_TURN
	add_child(chest)
