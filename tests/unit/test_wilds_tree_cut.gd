extends GutTest
## A lâmina parte a árvore do mundo gerado onde passou (features/wilds/wilds_tree_cut.gd): torta se
## o risco foi torto, em toda a largura dela, e o que sobrou fica exatamente embaixo do corte.

const WORLD_SEED: int = 4242
const ROLL: float = 0.5
const ENERGY: float = 3000.0
const SLACK: float = 0.02

var _streamer: WildsStreamer
var _breakables: WildsBreakables


func test_the_halves_meet_at_the_blade_and_lose_nothing() -> void:
	var kind: WildsFlora.Kind = WildsFlora.Kind.BROADLEAF_TALL
	var blade: Plane = Plane(Vector3(0.4, 1.0, 0.1).normalized(), Vector3.UP * 2.0)
	var cut: WildsTreeCut = WildsTreeCut.new(kind, blade)
	var whole: ArrayMesh = WildsFloraBreaker.whole(kind)
	var corners_before: int = _corners(WildsTreeCut.surfaces_of(kind).to_mesh()).size()

	cut.slice()
	cut.finish()

	assert_gt(_distances(cut.loose, blade).min(), -SLACK, "o de cima fica todo em cima")
	assert_lt(_distances(cut.standing, blade).max(), SLACK, "o de baixo, todo embaixo")
	assert_almost_eq(
		_area(cut.loose, whole) + _area(cut.standing, whole),
		_area(whole, whole),
		_area(whole, whole) * 0.001,
		"nenhum pedaço da casca ou da copa some"
	)
	assert_eq(
		_corners(WildsTreeCut.surfaces_of(kind).to_mesh()).size(),
		corners_before,
		"o modelo guardado segue inteiro para a próxima árvore"
	)


func test_a_blade_over_the_tree_cuts_nothing() -> void:
	var blade: Plane = Plane(Vector3.UP, Vector3.UP * 100.0)
	var cut: WildsTreeCut = WildsTreeCut.new(WildsFlora.Kind.BROADLEAF_TALL, blade)

	cut.slice()
	cut.finish()

	assert_null(cut.loose)


## Só caía a árvore a 0,7 m do meio da lâmina, por mais larga que ela fosse.
func test_a_tilted_blade_parts_a_tree_far_to_its_side_and_the_world_comes_back() -> void:
	var plant: Vector2i
	var view: WildsChunkView
	var foot: Vector3
	var blade: Impact
	var piece: BreakablePiece
	var remnant: MeshInstance3D

	_open_world()
	view = _streamer.views_in(Rect2(Wilds.find_spawn(_streamer.terrain).x, 0.0, 0.0, 0.0))[0]
	plant = _tree_of(view)
	foot = view.chunk.origin() + view.content().base_transform(plant.x, plant.y).origin
	blade = _blade_beside(foot, 4.0)
	Destruction.strike(blade, _streamer)
	_breakables.flush_jobs()

	assert_eq(_breakables.damage_of(view.chunk.coords).get(plant), WildsBreakables.Damage.CUT)

	piece = _nearest(_breakables.get_node("Debris"), "BreakablePiece", foot)
	remnant = _nearest(view.content().remnants, "MeshInstance3D", foot)

	assert_gt(_world_distances(piece.get_child(1), blade.blade_plane()).min(), -0.1)
	assert_lt(_world_distances(remnant, blade.blade_plane()).max(), 0.1)

	Destruction.restore_world(get_tree())

	assert_eq(_breakables.damage_of(view.chunk.coords).size(), 0)
	assert_ne(
		view.content().base_transform(plant.x, plant.y), WildsChunkContent.NOTHING, "em pé de novo"
	)


func _open_world() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_breakables = _streamer.breakables
	_streamer.load_around(Wilds.find_spawn(_streamer.terrain))


func _tree_of(view: WildsChunkView) -> Vector2i:
	var keys: Array = view.chunk.flora.keys().filter(
		func(key: int) -> bool:
			return (
				WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) == WildsFloraBreaker.Sort.TREE
				and not view.chunk.flora[key].is_empty()
			)
	)

	return Vector2i(keys[0], 0)


## Lâmina torta que cruza o tronco em foot a 2 m do chão, com o meio dela a aside metros dali.
func _blade_beside(foot: Vector3, aside: float) -> Impact:
	var blade: Impact = Impact.new(foot, Vector3.FORWARD, 0.7, ENERGY, 8.0)

	blade.roll = ROLL
	blade.half_width = aside + 2.0
	blade.origin = foot + Vector3.UP * 2.0 + Vector3.BACK * 4.0 - blade.side_axis() * aside

	return blade


func _nearest(parent: Node, type: String, foot: Vector3) -> Node3D:
	var found: Array[Node] = parent.find_children("*", type, false, false)

	found.sort_custom(
		func(first: Node3D, second: Node3D) -> bool:
			return (
				first.global_position.distance_to(foot) < second.global_position.distance_to(foot)
			)
	)

	return found[0]


## Os cantos dos triângulos da malha (as metades guardam também vértices que não usam).
func _corners(mesh: Mesh, surface_limit: int = 99) -> PackedVector3Array:
	var corners: PackedVector3Array = PackedVector3Array()

	for surface in mini(mesh.get_surface_count(), surface_limit):
		corners.append_array(_surface_corners(mesh.surface_get_arrays(surface)))

	return corners


func _surface_corners(arrays: Array) -> PackedVector3Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedVector3Array = PackedVector3Array()

	for index: int in arrays[Mesh.ARRAY_INDEX]:
		corners.append(vertices[index])

	return corners


func _distances(mesh: Mesh, plane: Plane) -> Array:
	return Array(_corners(mesh)).map(plane.distance_to)


func _world_distances(view: MeshInstance3D, plane: Plane) -> Array:
	return _distances(view.mesh, view.global_transform.affine_inverse() * plane)


## Área dos triângulos das superfícies que whole também tem (sem as tampas do corte).
func _area(mesh: Mesh, whole: Mesh) -> float:
	var corners: PackedVector3Array = _corners(mesh, whole.get_surface_count())
	var area: float = 0.0

	for first in range(0, corners.size(), 3):
		var along: Vector3 = corners[first + 1] - corners[first]

		area += along.cross(corners[first + 2] - corners[first]).length() / 2.0

	return area
