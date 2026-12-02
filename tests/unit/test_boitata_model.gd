extends GutTest
## O modelo do Boitatá (tools_src/build_boitata.py): a pele do corpo é um tubo fechado, pintado por
## inteiro, e a crista vai da nuca ao rabo sem vão nem pedaço solto do lado. Cada um destes já foi
## defeito visível: barriga rasgada, listras pretas, labareda em pé fora das costas.

const MODEL: PackedScene = preload("res://art/mobs/boitata/boitata.gltf")
const ALBEDO_PATH: String = "res://art/mobs/boitata/textures/boitata_albedo.png"
const BODY_LENGTH: float = 12.56
const BODY: int = 0
const CREST: int = 1
## Atrás da cabeça (que é a malha original, não o tubo).
const BEHIND_HEAD: float = 1.2
const CREST_END: float = 11.0
const CREST_STEP: float = 0.25
const CREST_ASIDE: float = 0.5
## Parte da largura da textura que é a pele do corpo, e o quanto de preto chapado cabe nela.
const SKIN_SHARE: float = 0.6
const BLACK: float = 0.06
const MAX_BLACK_SHARE: float = 0.01

var _mesh: ArrayMesh


func before_all() -> void:
	var model: Node = MODEL.instantiate()
	var view: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]

	_mesh = view.mesh
	model.free()


func test_the_body_skin_is_closed_behind_the_head() -> void:
	var arrays: Array = _mesh.surface_get_arrays(BODY)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var sides_by_edge: Dictionary[String, int] = {}
	var open_edges: int = 0

	for corner in indices.size():
		@warning_ignore("integer_division")
		var next: int = corner + 1 if corner % 3 < 2 else corner - 2
		var from: Vector3 = points[indices[corner]]
		var to: Vector3 = points[indices[next]]

		if minf(_behind(from), _behind(to)) < BEHIND_HEAD:
			continue

		var ends: Array[String] = [_place_name(from), _place_name(to)]

		ends.sort()
		sides_by_edge[ends[0] + ends[1]] = sides_by_edge.get(ends[0] + ends[1], 0) + 1

	for edge in sides_by_edge:
		open_edges += int(sides_by_edge[edge] != 2)

	assert_gt(sides_by_edge.size(), 5000)
	assert_eq(open_edges, 0)


func test_the_crest_runs_down_the_whole_back_and_stays_on_it() -> void:
	var points: PackedVector3Array = _mesh.surface_get_arrays(CREST)[Mesh.ARRAY_VERTEX]
	var filled: Dictionary[int, bool] = {}
	var farthest_aside: float = 0.0

	for point in points:
		if _behind(point) < BEHIND_HEAD:
			continue

		filled[floori(_behind(point) / CREST_STEP)] = true
		farthest_aside = maxf(farthest_aside, absf(point.x))

	for step in range(ceili(BEHIND_HEAD / CREST_STEP), floori(CREST_END / CREST_STEP)):
		assert_true(filled.has(step), "crista a %.2f m da nuca" % (step * CREST_STEP))

	assert_lt(farthest_aside, CREST_ASIDE, "nenhuma labareda solta do lado do corpo")


func test_the_skin_has_no_unpainted_black_patches() -> void:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(ALBEDO_PATH))
	var black: int = 0
	var samples: int = 0

	image.resize(256, 256, Image.INTERPOLATE_BILINEAR)

	for index in 256 * 256:
		@warning_ignore("integer_division")
		var texel: Vector2i = Vector2i(index % 256, index / 256)

		if texel.x < 256.0 * SKIN_SHARE:
			samples += 1
			black += int(image.get_pixelv(texel).get_luminance() < BLACK)

	assert_lt(float(black) / samples, MAX_BLACK_SHARE)


## Metros atrás da nuca: o corpo do modelo vai para +z ou -z conforme a exportação.
func _behind(point: Vector3) -> float:
	var bounds: AABB = _mesh.get_aabb()

	return -point.z if absf(bounds.position.z) > bounds.end.z else point.z


func _place_name(point: Vector3) -> String:
	return "(%d %d %d)" % [roundi(point.x * 1e4), roundi(point.y * 1e4), roundi(point.z * 1e4)]
