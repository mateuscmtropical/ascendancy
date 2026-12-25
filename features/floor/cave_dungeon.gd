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
## O gelo que cai do teto da toca (loose_ice da planta).
var ice: Array[HangingIce] = []
## O que mais do lugar espera o herói: os ralos (VENTS) e as macieiras (APPLE_TREES).
var wares: Array[Node3D] = []


## Só aqui os lugares das peças já são os do mundo.
func _ready() -> void:
	_end_with_the_rock(self)


func follow_sky(day_night: DayNightCycle) -> void:
	cave.air.day_night = day_night


func station_boss(hero: Node3D) -> BossFight:
	var fight: BossFight = BossFight.new()

	cave.air.hero = hero
	fight.name = "BossFight"
	fight.ground = _ground_at
	fight.placed.connect(_end_with_the_rock.bind(fight).unbind(1))
	add_child(fight)

	if anchor != null:
		fight.placed.connect(_tie_anchor)
		fight.won.connect(anchor.release)
		anchor.released.connect(fight.tell.bind(KingAnchor.NEWS))

	fight.setup(boss_id, arena_center(), arena_radius, hero)

	for post: ErrandPost in drums + chutes:
		post.prey = hero

	for one: Node3D in ice + wares:
		one.set(&"prey", hero)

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

	for spot: Array in constants().get("BELLS", []):
		_stand(GreatBell.make(_kit), spot)

	for spot: Array in constants().get("APPLE_TREES", []):
		wares.append(AppleTree.make(_kit, _ground_at))
		_stand(wares.back(), spot)

	for spot: Array in constants().get("VENTS", []):
		wares.append(GooVent.make(_kit, spot[2]))
		_stand(wares.back(), [spot[0], spot[1], 0.0])

	if constants().has("LEAST_DROP"):
		for row: Array in _plan.loose_ice():
			ice.append(HangingIce.make(_kit, _ground_at))
			ice.back().position = row[1]
			ice.back().rotation_degrees.y = row[2]
			add_child(ice.back(), true)

	for spot: Array in constants().get("ANCHOR", []):
		anchor = KingAnchor.make(_kit)
		_stand(anchor, spot)


## O chefe espera (de novo) no trono, e a segunda fase dele puxa a corrente.
func _tie_anchor(boss: Boss) -> void:
	anchor.hold()
	boss.phase_changed.connect(anchor.groan.unbind(1))


## O que está dentro da rocha some onde a pele dela já sumiu: sem isso a placa desenhava o miolo das
## cavernas do outro lado do mapa. O que fica do lado de fora da boca continua à vista de longe.
func _end_with_the_rock(part: Node) -> void:
	for shown: GeometryInstance3D in part.find_children("*", "GeometryInstance3D", true, false):
		if shown.visibility_range_end == 0.0 and _is_indoors(shown):
			shown.visibility_range_end = DungeonCave.SEEN
			shown.visibility_range_end_margin = FADE


func _is_indoors(shown: GeometryInstance3D) -> bool:
	var middle: Vector3 = to_local(shown.global_transform * shown.get_aabb().get_center())

	return cave.air.boxes.any(func(room: AABB) -> bool: return room.has_point(middle))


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
	pen.inward = signf(_plan.ARENA_CENTER.z)
	pen.name = "Guards"
	flat.queue_free()
	add_child(pen, true)

	return pen


func _ground_at(x: float, z: float) -> float:
	return position.y + cave_floor.height_at(x - position.x, z - position.z)
