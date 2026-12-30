extends Node3D
## Procura em cada caverna de chefe as fendas de onde o herói não sai (PitFinder), com o portão do
## atalho já aberto, e imprime FENDA e o fundo de cada uma. Uso:
##   godot --headless --path . res://tests/shots/cave_pits.tscn -- [chefe do lugar ...]

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const DOOR: float = 8.0
const INSIDE: float = 2.0


func _ready() -> void:
	var asked: PackedStringArray = OS.get_cmdline_user_args()

	for boss_id: StringName in CaveTrail.ROUTES:
		if asked.is_empty() or asked.has(String(boss_id)):
			await _look_through(boss_id)

	get_tree().quit()


func _look_through(boss_id: StringName) -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var cave: Dungeon = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss_id)]
	)
	var hero: PlayerController = PLAYER.instantiate()
	var way: float
	var finder: PitFinder
	var found: PackedVector3Array

	cave.position = Vector3.ZERO
	add_child(cave)
	cave.gate.queue_free()
	add_child(hero)
	hero.set_physics_process(false)
	hero.set_process_input(false)
	way = signf(cave.arena_center().z)
	await get_tree().physics_frame
	await get_tree().physics_frame
	finder = PitFinder.new(get_world_3d().direct_space_state)
	found = finder.pits(
		Vector3(0.0, 0.0, way * DOOR),
		func(_x: float, z: float) -> bool: return z * way > INSIDE,
		hero
	)
	print("FENDA %s: %d em %d casas" % [boss_id, found.size(), finder.spots.size()])

	for bottom in found:
		print("FENDA %s %s" % [boss_id, bottom.snappedf(0.1)])

	cave.queue_free()
	hero.queue_free()
	await get_tree().physics_frame
