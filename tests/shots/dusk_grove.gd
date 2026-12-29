class_name DuskGrove
extends Node3D
## A clearing at nightfall round the bare floor of SpellStage: at noon the light of a spell is lost
## against the sky, here it falls on the hero, the grass and the trees. The same clearing each time.

const TREE: PackedScene = preload("res://art/town/trees/old_tree_3.gltf")
const ROCK: PackedScene = preload("res://art/wilds/boulder.gltf")
const TUFT: PackedScene = preload("res://art/wilds/grass_patch.gltf")
const SPIRE: PackedScene = preload("res://art/wilds/spire_tall.gltf")
## Few enough for a processor to draw them (the films are made without a graphics card).
const RING: int = 26
const TUFTS: int = 130
const SEED: int = 2741

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


## Turns the light of that stage (creature_fight.tscn) to dusk and plants the clearing in it.
## In daylight for what is black: it is against the sky that it shows.
static func plant(stage: Node3D, is_day: bool = false) -> void:
	var grove: DuskGrove = DuskGrove.new()

	if not is_day:
		_dim(stage)

	grove._random.seed = SEED
	grove._fill()
	stage.add_child(grove)


static func _dim(stage: Node3D) -> void:
	var sun: DirectionalLight3D = stage.get_node("Sun")
	var rim: DirectionalLight3D = stage.get_node("RimLight")
	var holder: WorldEnvironment = stage.get_node("WorldEnvironment")
	var air: Environment = holder.environment.duplicate(true)
	var sky: ProceduralSkyMaterial = air.sky.sky_material

	sky.sky_top_color = Color(0.03, 0.05, 0.12)
	sky.sky_horizon_color = Color(0.32, 0.24, 0.3)
	sky.ground_horizon_color = Color(0.2, 0.17, 0.22)
	sky.ground_bottom_color = Color(0.05, 0.06, 0.09)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.66, 0.74, 1.0)
	air.ambient_light_energy = 0.34
	air.fog_light_color = Color(0.16, 0.16, 0.24)
	air.fog_density = 0.006
	holder.environment = air
	sun.light_color = Color(0.7, 0.76, 1.0)
	sun.light_energy = 0.55
	rim.light_color = Color(1.0, 0.7, 0.5)
	rim.light_energy = 0.4


func _fill() -> void:
	for index in RING:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / RING)

		_place(TREE, way * _random.randf_range(15.5, 26.0), _random.randf_range(0.77, 1.3))
		_place(ROCK, way * _random.randf_range(12.4, 21.0), _random.randf_range(0.41, 1.05))

	for index in 12:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 12.0)

		_place(SPIRE, way * _random.randf_range(39.0, 65.0), _random.randf_range(0.52, 1.05))

	for index in TUFTS:
		var spot: Vector3 = Vector3(
			_random.randf_range(-13.0, 13.0), 0.0, _random.randf_range(-15.0, 15.0)
		)

		if spot.length() > 2.4:
			_place(TUFT, spot, _random.randf_range(0.44, 0.9))


func _place(scene: PackedScene, spot: Vector3, size: float) -> void:
	var piece: Node3D = scene.instantiate()

	piece.position = spot
	piece.scale = Vector3.ONE * size
	piece.rotation.y = spot.x
	add_child(piece)

	for part: GeometryInstance3D in piece.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
