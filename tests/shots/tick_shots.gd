extends Node3D
## Prints dos Shellticks agarrados: o do lombo de uma vaca e os três da barriga da Old Barrow, num
## chão liso. Argumento (depois de --): --shot-out=<png> (vira <nome>_cow.png, _belly.png e
## _drop.png, a vaca com o herói já perto).

const DAY_SECONDS: float = 1440.0
const WALKING: float = 0.18 * DAY_SECONDS + 260.0
const COW_AT: Vector3 = Vector3(4000.0, 0.0, 4000.0)

var _out: String = ""
var _camera: Camera3D = Camera3D.new()
var _hero: Node3D = Node3D.new()


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shot-out="):
			_out = argument.trim_prefix("--shot-out=").get_basename()

	_light()
	add_child(_camera)
	add_child(_hero)
	_camera.fov = 55.0
	_run.call_deferred()


func _run() -> void:
	await _shoot_cow()
	await _shoot_belly()
	get_tree().quit()


func _shoot_cow() -> void:
	var cow: Creature = Creature.new()

	_hero.position = COW_AT + Vector3(40.0, 0.0, 0.0)
	cow.species = Creature.Species.COW
	cow.is_varied = false
	cow.ground = _flat
	cow.is_water = _dry
	cow.prey = _hero
	cow.position = COW_AT
	add_child(cow)
	TickRiders.bother(cow)
	_look(COW_AT + Vector3(2.6, 1.9, 1.5), COW_AT + Vector3(0.0, 1.1, 0.0))
	await _save("cow", 0.8)
	_hero.position = COW_AT + Vector3(1.9, 0.0, 0.4)
	await _save("drop", 0.45)


func _shoot_belly() -> void:
	var barrow: OldBarrow = OldBarrow.new(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED), DAY_SECONDS)
	var hull: Transform3D

	barrow.clock = func() -> float: return WALKING
	barrow.ground = _flat
	barrow.listener = _hero
	add_child(barrow)
	_hero.position = Vector3(barrow.whereabouts().x + 40.0, 0.0, barrow.whereabouts().y)
	await get_tree().create_timer(0.5).timeout
	hull = barrow.body.hull.global_transform
	_look(hull * Vector3(-5.0, 1.0, 13.0), hull * Vector3(0.4, 3.6, 0.0))
	await _save("belly", 1.0)


func _look(from: Vector3, to: Vector3) -> void:
	_camera.position = from
	_camera.look_at(to)
	_camera.make_current()


func _save(shot: String, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_out, shot])
	print("SHOT %s" % shot)


func _light() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var air: WorldEnvironment = WorldEnvironment.new()
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var grass: StandardMaterial3D = StandardMaterial3D.new()

	sun.rotation_degrees = Vector3(-38.0, 40.0, 0.0)
	sun.shadow_enabled = true
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.6, 0.74, 0.86)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.72, 0.76, 0.8)
	air.environment.ambient_light_energy = 0.7
	grass.albedo_color = Color(0.36, 0.5, 0.22)
	plane.size = Vector2.ONE * 14000.0
	plane.material = grass
	ground.mesh = plane
	add_child(sun)
	add_child(air)
	add_child(ground)


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _dry(_x: float, _z: float) -> bool:
	return false
