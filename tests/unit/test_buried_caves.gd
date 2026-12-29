extends GutTest
## As cavernas dos chefes ficam debaixo da terra: o chão do mundo passa por cima do teto delas em
## toda parte, menos na boca. Onde ele desce, a encosta atravessa a sala por dentro.

## Da boca para dentro até aqui (m) a rocha da boca fica de fora mesmo.
const MOUTH: float = 9.0
## Terra que tem de sobrar em cima do teto.
const COVER: float = 0.3
const CELL: float = 6.0


func test_the_ground_never_cuts_through_a_cave() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)

	for boss: StringName in DungeonCatalog.BY_BOSS:
		var plan: Dictionary = DungeonCatalog.BY_BOSS[boss]["plan"].get_script_constant_map()

		if plan.has("CAVE") and plan.has("GROUND"):
			assert_eq(_bare_spots(terrain, plan), {}, "%s: [x, z] and how far it sticks out" % boss)


## Pedaço de 6 m (na planta) -> quanto a rocha passa do chão do mundo ali.
func _bare_spots(terrain: WildsTerrain, plan: Dictionary) -> Dictionary:
	var ground: Dictionary = plan["GROUND"]
	var inward: float = signf(plan["ARENA_CENTER"].z)
	var skin: Node = load(plan["CAVE"]["skin"]).instantiate()
	var found: Dictionary = {}

	for piece: MeshInstance3D in skin.find_children("*", "MeshInstance3D", true, false):
		for spot in piece.mesh.get_faces():
			if spot.z * inward < MOUTH:
				continue

			var over: float = (
				spot.y
				+ COVER
				+ ground["level"]
				- terrain.height_at(ground["origin"].x + spot.x, ground["origin"].y + spot.z)
			)
			var cell: Vector2 = (Vector2(spot.x, spot.z) / CELL).round() * CELL

			if over > found.get(cell, 0.0):
				found[cell] = snappedf(over, 0.1)

	skin.free()

	return found


## O capim em volta da boca crescia por dentro da parede da caverna.
func test_nothing_grows_around_the_mouth_of_a_cave() -> void:
	for site in BossGround.sites():
		for hole: Rect2 in site.list("holes"):
			var side: Vector2 = Vector2(hole.end.x + 1.5, hole.get_center().y) + site.origin

			var inside: Vector2 = Vector2(hole.get_center().x, hole.end.y + 2.0) + site.origin

			assert_almost_eq(BossGround.path_share(side.x, side.y), 1.0, 0.01, str(site.origin))
			assert_true(BossGround.is_kept(side.x, side.y, 0.0), "no bush either")
			assert_true(BossGround.is_kept(inside.x, inside.y, 0.0))


## A grade pula os lugares distantes, sem mudar quem atende o ponto nas bordas do
## alcance nem nas divisas da grade (inclusive nas coordenadas negativas).
func test_ground_sample_index_keeps_the_same_sites_in_catalog_order() -> void:
	var missed: Array[Vector2] = []
	var covered: int = 0
	var offsets: Array[float] = [-1.0, -0.99999, -0.5, 0.0, 0.5, 0.99999, 1.0]

	for site in BossGround.sites():
		for step_x in offsets:
			for step_z in offsets:
				var point: Vector2 = site.origin + site.reach * Vector2(step_x, step_z)

				if not _ground_index_matches(point):
					missed.append(point)

				covered += 1

		var edge: Vector2 = (site.origin / BossGround.CELL_SIZE).round() * BossGround.CELL_SIZE

		for delta in [Vector2.ZERO, Vector2.ONE * 0.001, -Vector2.ONE * 0.001]:
			var point: Vector2 = edge + delta

			if not _ground_index_matches(point):
				missed.append(point)

	assert_gt(covered, 0)
	assert_eq(missed, [])
	assert_true(BossGround._candidates(0.0, -13.0).is_empty(), "a vila não varre o catálogo")


func _ground_index_matches(point: Vector2) -> bool:
	var matches := func(site: BossGround.Site) -> bool: return site.has(point - site.origin)

	return (
		BossGround._candidates(point.x, point.y).filter(matches)
		== BossGround.sites().filter(matches)
	)
