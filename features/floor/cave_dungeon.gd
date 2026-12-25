class_name CaveDungeon
extends Dungeon
## O lugar de um chefe debaixo da terra: as peças da planta dentro de uma caverna (DungeonCave, a
## constante CAVE), com os bichos e o chefe no chão dela (CaveFloor).

var cave: DungeonCave
var cave_floor: CaveFloor
## A do salão do rei goblin; nos outros lugares, nenhuma.
var anchor: KingAnchor
## Os tambores de guerra (a constante DRUMS da planta).
var drums: Array[WarDrum] = []
## A rampa dos barris (a constante CHUTES).
var chutes: Array[BarrelChute] = []


func follow_sky(day_night: DayNightCycle) -> void:
	cave.air.day_night = day_night


func station_boss(hero: Node3D) -> BossFight:
	var fight: BossFight = BossFight.new()

	fight.name = "BossFight"
	fight.ground = _ground_at
	add_child(fight)

	if anchor != null:
		fight.placed.connect(_tie_anchor)
		fight.won.connect(anchor.release)
		anchor.released.connect(fight.tell.bind(KingAnchor.NEWS))

	fight.setup(boss_id, arena_center(), arena_radius, hero)

	for post: ErrandPost in drums + chutes:
		post.prey = hero

	if anchor != null and BossLedger.is_defeated(boss_id):
		anchor.show_loose()

	return fight


func _build() -> void:
	cave_floor = load(_plan.CAVE["floor"])
	cave = DungeonCave.new(_plan.CAVE)
	add_child(cave)
	super()

	for spot: Array in constants().get("KEGS", []):
		_stand(PowderKeg.make(_kit), spot)

	for spot: Array in constants().get("LOADS", []):
		_stand(FallingLoad.make(_kit), spot)

	for row: Dictionary in constants().get("DRUMS", []):
		drums.append(WarDrum.make(row, _ground_at))
		add_child(drums.back(), true)

	for row: Dictionary in constants().get("CHUTES", []):
		chutes.append(BarrelChute.make(_kit, row, _ground_at))
		add_child(chutes.back(), true)

	for spot: Array in constants().get("ANCHOR", []):
		anchor = KingAnchor.make(_kit)
		_stand(anchor, spot)


## O chefe espera (de novo) no trono, e a segunda fase dele puxa a corrente.
func _tie_anchor(boss: Boss) -> void:
	anchor.hold()
	boss.phase_changed.connect(anchor.groan.unbind(1))


func constants() -> Dictionary:
	return _plan.get_script_constant_map()


## No chão da caverna, ou do terreiro fora dela: [x, z, giro].
func _stand(piece: Node3D, spot: Array) -> void:
	var height: float = cave_floor.height_at(spot[0], spot[1])

	piece.position = Vector3(spot[0], 0.0 if is_nan(height) else height, spot[1])
	piece.rotation_degrees.y = spot[2]
	add_child(piece, true)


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
