class_name CaveDungeon
extends Dungeon
## O lugar de um chefe debaixo da terra: as peças da planta dentro de uma caverna (DungeonCave, a
## constante CAVE), com os bichos e o chefe no chão dela (CaveFloor).

var cave: DungeonCave
var cave_floor: CaveFloor


func follow_sky(day_night: DayNightCycle) -> void:
	cave.air.day_night = day_night


func station_boss(hero: Node3D) -> BossFight:
	var fight: BossFight = BossFight.new()

	fight.name = "BossFight"
	fight.ground = _ground_at
	add_child(fight)
	fight.setup(boss_id, arena_center(), arena_radius, hero)

	return fight


func _build() -> void:
	cave_floor = load(_plan.CAVE["floor"])
	cave = DungeonCave.new(_plan.CAVE)
	add_child(cave)
	super()


func _pen_of(post: Dictionary) -> CreaturePen:
	var flat: CreaturePen = super(post)
	var pen: CavePen = CavePen.new()

	for kept: StringName in [&"species", &"area", &"spots", &"facings", &"roles"]:
		pen.set(kept, flat.get(kept))

	pen.cave_floor = cave_floor
	pen.origin = position
	pen.name = "Guards"
	flat.queue_free()
	add_child(pen, true)

	return pen


func _ground_at(x: float, z: float) -> float:
	return position.y + cave_floor.height_at(x - position.x, z - position.z)
