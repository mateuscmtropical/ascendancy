extends GutTest
## Os fogos da masmorra fechada (hearth_kit, HallFlames). O dono: "algumas coisas ainda tem o 3D
## ruim de dentro da dungeon, tipo esqueletos e lava": a brasa dos braseiros era um laranja liso em
## facetas, a labareda flutuava acima dela e ficava rosa sobre a parede azulada.

const KITS: Array[String] = KeepHalls.KITS
const OLD_FIRES: Array[String] = ["brazier", "torch", "candles", "campfire", "oath_fire"]
const BURNERS: Array[String] = ["hall_brazier", "hall_torch", "hall_fire"]
const COALS: String = "coals"
## Triângulos de um fogo: carvão que se conta, sem pesar mais que uma criatura.
const DETAIL: Vector2 = Vector2(3000.0, 13000.0)
## Pedaços de carvão à vista num braseiro, e do mais frio ao mais quente deles.
const LUMPS: int = 60
const COLD: float = 0.1
const HOT: float = 0.8
const BIG: float = 1.6
const STEP: float = 0.05


func test_the_lava_bowls_are_gone_from_the_halls_and_the_gate() -> void:
	var placed: Array = SealedKeep.FRONT.duplicate()

	for title: String in HallsPlan.ROOMS:
		placed.append_array(HallsDressing.pieces_of(title) + HallsDressing.fixtures_of(title))

	assert_eq(placed.filter(func(one: Array) -> bool: return one[0] in OLD_FIRES), [])

	for burner in BURNERS:
		assert_true(placed.any(func(one: Array) -> bool: return one[0] == burner), burner)


func test_the_coals_are_lumps_from_black_to_hot() -> void:
	var kit: DungeonKit = DungeonKit.of(HallFlames.KIT)

	for burner in BURNERS:
		var colors: PackedColorArray = _colors_of(kit.mesh_of(burner), COALS)
		var heats: Array = Array(colors).map(func(color: Color) -> float: return color.r)

		assert_lt(heats.min(), COLD, burner)
		assert_gt(heats.max(), HOT, burner)
		assert_between(float(_triangles(kit.mesh_of(burner))), DETAIL.x, DETAIL.y, burner)

	var seeds: Dictionary[float, bool] = {}

	for color in _colors_of(kit.mesh_of("hall_brazier"), COALS):
		seeds[snappedf(color.b, 0.004)] = true

	assert_gt(seeds.size(), LUMPS)


## Cada língua nasce dentro da boca, abaixo da borda, e não acima da brasa.
func test_every_tongue_is_rooted_in_the_bowl() -> void:
	var kit: DungeonKit = DungeonKit.of(HallFlames.KIT)
	var loose: Array = BURNERS.filter(
		func(burner: String) -> bool:
			return range(HallFlames.CARDS).any(_is_loose.bind(burner, kit.mesh_of(burner)))
	)

	assert_eq(loose, [])


func _is_loose(card: int, burner: String, mesh: Mesh) -> bool:
	var coals: AABB = _box_of(mesh, COALS)
	var foot: Vector3 = HallFlames.card_of([burner, Transform3D()], card).origin

	return not coals.grow(STEP).has_point(foot)


## Os braseiros do portão têm 1,6 do tamanho, e a labareda deles era a dos pequenos.
func test_the_flame_grows_with_its_bowl() -> void:
	var small: Transform3D = HallFlames.card_of(["hall_brazier", Transform3D()], 3)
	var where: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * BIG), Vector3.RIGHT)
	var big: Transform3D = HallFlames.card_of(["hall_brazier", where], 3)

	assert_almost_eq(big.basis.get_scale().y, small.basis.get_scale().y * BIG, 0.001)
	assert_almost_eq(big.basis.get_scale().x, small.basis.get_scale().x * BIG, 0.001)
	assert_almost_eq(big.origin.y, small.origin.y * BIG, 0.001)


func test_the_flame_covers_the_wall_behind_it() -> void:
	assert_string_contains(HallFlames.SHADER.code, "blend_premul_alpha")


## O vitral que o luar desenha no chão saía pintado na labareda, e o feixe a deixava rosa.
func test_the_moon_is_painted_before_the_fire() -> void:
	var fire: Material = HallFlames._card_mesh().material

	for under: Mesh in [HallMoon._beam(), HallMoon._pane_box(HallMoon.WINDOW_PANES)]:
		assert_lt(under.surface_get_material(0).render_priority, fire.render_priority)


func test_the_light_of_a_fire_trembles_but_never_goes_out() -> void:
	var beats: Array = range(200).map(
		func(index: int) -> float: return HallFlames.tremor(index * STEP)
	)

	assert_between(beats.min(), 0.85, 0.96)
	assert_between(beats.max(), 1.04, 1.15)


func test_every_hall_with_a_fire_has_its_flames_and_lights() -> void:
	var fires: Array = [
		["hall_brazier", Transform3D()],
		["hall_candles", Transform3D(Basis(), Vector3.RIGHT * 9.0)],
		["halls_door", Transform3D(Basis(), Vector3.RIGHT * 20.0)],
	]
	var flames: HallFlames = HallFlames.kindle(fires)

	add_child_autofree(flames)
	assert_eq(flames.multimesh.instance_count, HallFlames.CARDS, "the candles bring their own")
	assert_eq(flames.find_children("*", "OmniLight3D", true, false).size(), 2)


static func _surface_of(mesh: Mesh, slot: String) -> int:
	var material: Material = DungeonSurfaces.of(slot)
	var found: Array = range(mesh.get_surface_count()).filter(
		func(surface: int) -> bool: return mesh.surface_get_material(surface) == material
	)

	return found[0]


static func _colors_of(mesh: Mesh, slot: String) -> PackedColorArray:
	return mesh.surface_get_arrays(_surface_of(mesh, slot))[Mesh.ARRAY_COLOR]


static func _box_of(mesh: Mesh, slot: String) -> AABB:
	var points: PackedVector3Array = mesh.surface_get_arrays(_surface_of(mesh, slot))[
		Mesh.ARRAY_VERTEX
	]
	var box: AABB = AABB(points[0], Vector3.ZERO)

	for point in points:
		box = box.expand(point)

	return box


static func _triangles(mesh: Mesh) -> int:
	return range(mesh.get_surface_count()).reduce(
		func(sum: int, surface: int) -> int:
			@warning_ignore("integer_division")
			return sum + (mesh as ArrayMesh).surface_get_array_index_len(surface) / 3,
		0
	)
