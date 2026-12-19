extends Node
## Bichos de rebanho no mundo de verdade (a vila e os campos, nascidos pelo CreatureRings): para o
## jogador num lugar, espera o rebanho nascer e tira três prints do mais perto: pastando com a mira
## travada, correndo depois de um golpe e caído com o saque. Argumentos (depois de --):
## --shot-out=<caminho.png> (vira _1, _2 e _3) [--start=x,z] [--species=cow|horse|pig|zebra]
## [--time-of-day=0.35]. Sem --start vai ao lugar de rebanho da espécie mais perto da vila.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const PROBE_HEIGHT: float = 400.0
const SETTLE_LIMIT_MSEC: int = 45000
const STAND_BACK: float = 12.0
const CAMERA_OFFSET: Vector3 = Vector3(4.5, 2.6, 6.5)
const SPECIES_BY_NAME: Dictionary[String, Creature.Species] = {
	"cow": Creature.Species.COW,
	"horse": Creature.Species.HORSE,
	"pig": Creature.Species.PIG,
	"zebra": Creature.Species.ZEBRA,
}

var _arguments: Dictionary = {}
var _hub: Node3D
var _player: PlayerController
var _rings: CreatureRings
var _camera: Camera3D = Camera3D.new()


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	_run()


func _run() -> void:
	var species: Creature.Species = SPECIES_BY_NAME[_arguments.get("--species", "cow")]
	var animal: Creature

	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	add_child(_camera)
	_hub.start_playing(CharacterSelect.Choice.MALE)
	_hub.set_time_of_day(_arguments.get("--time-of-day", "0.35").to_float())
	_player = _hub.get_node("Player") as PlayerController
	_rings = _hub.get_node("OpenWorld/Creatures") as CreatureRings
	_player.set_physics_process(false)
	_player.global_position = _start_of(species) + Vector3.UP * PROBE_HEIGHT
	await _wait_until_settled()
	_player.global_position.y = _rings.ground.call(
		_player.global_position.x, _player.global_position.z
	)
	await get_tree().create_timer(6.0).timeout
	animal = _nearest(species)

	if animal == null:
		print("SHOT nenhum nasceu; vivos=%d" % _rings.alive_count())
		get_tree().quit()

		return

	print("SHOT vivos=%d rebanho=%d" % [_rings.alive_count(), animal.group.size()])
	_player.global_position = animal.global_position + Vector3(STAND_BACK, 0.0, 0.0)
	animal._body.mark(true)
	await _shoot(animal, 1)

	animal.take_world_impact(_blow_at(animal, 40.0), _player)
	await get_tree().create_timer(1.2).timeout
	print("SHOT humor=%s" % Creature.Mood.keys()[animal.mood()])
	await _shoot(animal, 2)

	animal.take_world_impact(_blow_at(animal, 5000.0), _player)
	await get_tree().create_timer(0.9).timeout
	await _shoot(animal, 3)
	get_tree().quit()


func _shoot(animal: Creature, index: int) -> void:
	var middle: Vector3 = animal.global_position + Vector3.UP * 0.9
	var path: String = _arguments["--shot-out"]

	_camera.look_at_from_position(middle + CAMERA_OFFSET, middle)
	_camera.make_current()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%d.png" % [path.get_basename(), index])


func _start_of(species: Creature.Species) -> Vector3:
	var start: PackedStringArray = _arguments.get("--start", "").split(",", false)
	var spot: Vector3 = Vector3(INF, 0.0, 0.0)

	if start.size() == 2:
		return Vector3(start[0].to_float(), 0.0, start[1].to_float())

	for site in _rings.ring_sites():
		if site.species == species and site.spot.length() < spot.length():
			spot = site.spot

	return spot + Vector3(STAND_BACK, 0.0, 0.0)


func _nearest(species: Creature.Species) -> Creature:
	var nearest: Creature

	for child in _rings.get_children():
		var creature: Creature = child as Creature

		if creature == null or creature.species != species:
			continue

		if nearest == null or _distance(creature) < _distance(nearest):
			nearest = creature

	return nearest


func _distance(creature: Creature) -> float:
	return creature.global_position.distance_to(_player.global_position)


func _blow_at(animal: Creature, energy: float) -> Impact:
	return Impact.new(animal.global_position + Vector3.UP * 0.8, Vector3.LEFT, 1.0, energy)


func _wait_until_settled() -> void:
	var waited_msec: int = Time.get_ticks_msec()

	await get_tree().create_timer(1.0).timeout

	while not _hub.is_settled() and Time.get_ticks_msec() - waited_msec < SETTLE_LIMIT_MSEC:
		await get_tree().process_frame
