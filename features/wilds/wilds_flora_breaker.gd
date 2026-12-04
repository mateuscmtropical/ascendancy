class_name WildsFloraBreaker
extends RefCounted
## As malhas e os pedaços de uma planta do mundo gerado que quebra (WildsBreakables): cada espécie
## vira um tipo (árvore, moita, pedra, miúdo de chão). Nada é partido com PlaneSlicer na hora (uma
## árvore leva até ~80 ms): a árvore que tomba é o modelo inteiro, o toco é um cilindro com a casca
## dela, a pedra estoura em oito cópias de meio tamanho (uma por oitavo da caixa dela) e a árvore
## queimada é só a casca do modelo. make_piece monta um BreakablePiece com a escala da planta na
## malha e no casco (corpo físico com escala não é estável). Malhas guardadas por espécie.

enum Sort { TREE, SHRUB, STONE, LOW }

## Altura (no modelo) do toco; o topo dele é um pouco mais fino que a base.
const STUMP_HEIGHT: float = 0.9
const STUMP_TOP_SHARE: float = 0.85
## Material do modelo que é casca (o resto é folha, flor ou fruta).
const BARK_NAMES: PackedStringArray = ["Bark", "Trunk"]
## Casco da árvore solta: raio da copa que bate no chão (o resto são folhas, que amassam) e onde.
const CROWN_HULL_SHARE: float = 0.3
const CROWN_HULL_HEIGHT: float = 0.65
const HULL_SIDES: int = 6
const FLAT_SCALE: Vector3 = Vector3(1.25, 0.3, 1.25)
const FRUIT_NAME: String = "Fruit"
const FRUIT_RADIUS: float = 0.12
const SORT_BY_KIND: Dictionary[WildsFlora.Kind, Sort] = {
	WildsFlora.Kind.GRASS: Sort.LOW,
	WildsFlora.Kind.GRASS_WISPY: Sort.LOW,
	WildsFlora.Kind.GRASS_SHORT: Sort.LOW,
	WildsFlora.Kind.FLOWER_SMALL: Sort.LOW,
	WildsFlora.Kind.FLOWER_TALL: Sort.LOW,
	WildsFlora.Kind.PEBBLE: Sort.LOW,
	WildsFlora.Kind.BUSH: Sort.SHRUB,
	WildsFlora.Kind.FLOWER_BUSH: Sort.SHRUB,
	WildsFlora.Kind.BERRY_BUSH: Sort.SHRUB,
	WildsFlora.Kind.ROCK: Sort.STONE,
	WildsFlora.Kind.SPIRE_TALL: Sort.STONE,
	WildsFlora.Kind.SPIRE_TWIN: Sort.STONE,
	WildsFlora.Kind.SPIRE_STUB: Sort.STONE,
}
const SUBSTANCE_BY_SORT: Dictionary[Sort, Destruction.Substance] = {
	Sort.TREE: Destruction.Substance.WOOD,
	Sort.SHRUB: Destruction.Substance.WOOD,
	Sort.STONE: Destruction.Substance.STONE,
	Sort.LOW: Destruction.Substance.WOOD,
}

static var _whole_by_kind: Dictionary[WildsFlora.Kind, ArrayMesh] = {}
static var _bark_by_kind: Dictionary[WildsFlora.Kind, ArrayMesh] = {}
static var _stump_by_kind: Dictionary[WildsFlora.Kind, CylinderMesh] = {}
static var _fruit_by_kind: Dictionary[WildsFlora.Kind, Mesh] = {}
static var _shards_by_kind: Dictionary[WildsFlora.Kind, Array] = {}


static func sort_of(kind: WildsFlora.Kind) -> Sort:
	return SORT_BY_KIND.get(kind, Sort.TREE)


## Deixa pronto o que a espécie usa ao quebrar (WildsBreakables faz uma por quadro no começo).
static func prepare(kind: WildsFlora.Kind) -> void:
	whole(kind)

	if sort_of(kind) == Sort.TREE:
		bark(kind)
		stump(kind)
	elif sort_of(kind) == Sort.STONE:
		shards(kind)

	fruit(kind)


## O modelo inteiro numa malha só (as peças viram superfícies com o material que a planta usa no
## pedaço, as folhas já com o shader pictórico de WildsFoliage).
static func whole(kind: WildsFlora.Kind) -> ArrayMesh:
	var mesh: ArrayMesh = _whole_by_kind.get(kind)

	if mesh != null:
		return mesh

	mesh = ArrayMesh.new()

	for piece: Mesh in WildsChunkContent.meshes_of(kind):
		_append_surfaces(mesh, piece)

	_whole_by_kind[kind] = mesh

	return mesh


## Só a casca da árvore (tronco e galhos), para a árvore que queimou de pé.
static func bark(kind: WildsFlora.Kind) -> ArrayMesh:
	var mesh: ArrayMesh = _bark_by_kind.get(kind)
	var source: ArrayMesh = whole(kind)

	if mesh != null:
		return mesh

	mesh = ArrayMesh.new()

	for surface in source.get_surface_count():
		if is_bark(source.surface_get_material(surface)):
			mesh.add_surface_from_arrays(
				Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(surface)
			)
			mesh.surface_set_material(
				mesh.get_surface_count() - 1, source.surface_get_material(surface)
			)

	_bark_by_kind[kind] = mesh

	return mesh


## O toco: cilindro da grossura do tronco (WildsFlora.rules) com a casca da árvore, centrado na
## metade de STUMP_HEIGHT (stump_offset sobe ele até o chão).
static func stump(kind: WildsFlora.Kind) -> CylinderMesh:
	var mesh: CylinderMesh = _stump_by_kind.get(kind)
	var radius: float = WildsFlora.rules()[kind].trunk_radius

	if mesh != null:
		return mesh

	mesh = CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius * STUMP_TOP_SHARE
	mesh.height = STUMP_HEIGHT
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.material = _bark_material(whole(kind))
	_stump_by_kind[kind] = mesh

	return mesh


## Do pé da planta ao meio do toco (no modelo).
static func stump_offset() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3.UP * STUMP_HEIGHT * 0.5)


## Os cacos da pedra: oito cópias de meio tamanho, cada uma no meio de um oitavo da caixa dela
## (transformações no modelo, para compor com a da pedra).
static func shards(kind: WildsFlora.Kind) -> Array[Transform3D]:
	var bounds: AABB = whole(kind).get_aabb()
	var center: Vector3 = bounds.get_center()
	var parts: Array[Transform3D] = []

	if _shards_by_kind.has(kind):
		return _shards_by_kind[kind]

	for corner in 8:
		var spot: Vector3 = (bounds.get_endpoint(corner) + center) * 0.5

		parts.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.5), spot - center * 0.5))

	_shards_by_kind[kind] = parts

	return parts


## Fruta solta (bolinha com o material da fruta do modelo); null se a planta não dá fruta.
static func fruit(kind: WildsFlora.Kind) -> Mesh:
	var mesh: ArrayMesh = whole(kind)

	if _fruit_by_kind.has(kind):
		return _fruit_by_kind[kind]

	_fruit_by_kind[kind] = null

	for surface in mesh.get_surface_count():
		var material: Material = mesh.surface_get_material(surface)

		if material != null and material.resource_name.contains(FRUIT_NAME):
			_fruit_by_kind[kind] = _fruit_ball(material)

	return _fruit_by_kind[kind]


## Pedaço quebrável com a malha (do modelo) posta em placed (com a escala da planta), filho de
## parent; a escala vai na malha e no casco (hull; sem ele, a caixa), o corpo só gira e anda.
static func make_piece(
	mesh: Mesh,
	placed: Transform3D,
	substance: Destruction.Substance,
	parent: Node3D,
	hull: ConvexPolygonShape3D = null
) -> BreakablePiece:
	var piece: BreakablePiece = blank_piece()

	dress(piece, mesh, placed, substance, hull)
	parent.add_child(piece)
	piece.global_transform = Transform3D(placed.basis.orthonormalized(), placed.origin)

	return piece


## Pedaço quebrável sem malha nem forma (a colisão e a vista vazias): nada o acerta nem o vê até
## dress vestir.
static func blank_piece() -> BreakablePiece:
	var piece: BreakablePiece = BreakablePiece.new()

	piece.add_child(CollisionShape3D.new())
	piece.add_child(MeshInstance3D.new())

	return piece


## Veste o pedaço de blank_piece com a malha (do modelo) na escala de placed, o casco (hull; sem
## ele, a caixa), o material e a massa; o lugar fica com quem chama.
static func dress(
	piece: BreakablePiece,
	mesh: Mesh,
	placed: Transform3D,
	substance: Destruction.Substance,
	hull: ConvexPolygonShape3D = null
) -> void:
	var collision: CollisionShape3D = piece.get_child(0)
	var view: MeshInstance3D = piece.get_child(1)
	var scaled: AABB = scaled_bounds(mesh, placed)

	collision.shape = hull if hull != null else hull_with(_box_points(scaled))
	view.mesh = mesh
	view.scale = placed.basis.get_scale()
	piece.substance = substance
	piece.mass = maxf(scaled.size.x * scaled.size.y * scaled.size.z * BreakablePiece.DENSITY, 1.0)
	piece.set_bounds(scaled)


## Caixa da malha na escala de placed, no espaço da peça.
static func scaled_bounds(mesh: Mesh, placed: Transform3D) -> AABB:
	var scale: Vector3 = placed.basis.get_scale()
	var bounds: AABB = mesh.get_aabb()

	return AABB(bounds.position * scale, bounds.size * scale)


## Casco da peça solta da planta em placed; peças de malha e escala iguais podem dividir um só.
static func hull_of(kind: WildsFlora.Kind, mesh: Mesh, placed: Transform3D) -> ConvexPolygonShape3D:
	return hull_with(hull_points_of(kind, mesh, placed))


static func hull_with(points: PackedVector3Array) -> ConvexPolygonShape3D:
	var hull: ConvexPolygonShape3D = ConvexPolygonShape3D.new()

	hull.points = points

	return hull


## Os cantos do casco de hull_of, sem criar a forma (a conta pode vir de uma thread).
static func hull_points_of(
	kind: WildsFlora.Kind, mesh: Mesh, placed: Transform3D
) -> PackedVector3Array:
	return (
		_tree_points(kind, mesh, placed)
		if sort_of(kind) == Sort.TREE
		else _box_points(scaled_bounds(mesh, placed))
	)


## Casco da árvore solta: tronco fino no pé e copa amassada. Com a caixa inteira ela deitava
## apoiada na largura da copa e o tronco ficava no ar.
static func _tree_points(
	kind: WildsFlora.Kind, mesh: Mesh, placed: Transform3D
) -> PackedVector3Array:
	var size: Vector3 = size_of(kind, placed)
	var bounds: AABB = mesh.get_aabb()
	var center: Vector3 = bounds.get_center() * placed.basis.get_scale()
	var crown: float = maxf(size.y * CROWN_HULL_SHARE, size.x)
	var crown_middle: Vector3 = Vector3(center.x, size.z * CROWN_HULL_HEIGHT, center.z)
	var points: PackedVector3Array = PackedVector3Array()

	for side in HULL_SIDES:
		var outward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * side / HULL_SIDES)

		points.append(outward * size.x)
		points.append(crown_middle + outward * crown)
		points.append(Vector3(center.x, size.z * 0.95, center.z) + outward * size.x * 0.5)

	return points


## A moita em placed depois de amassada: deitada e espalhada.
static func flattened(placed: Transform3D) -> Transform3D:
	return Transform3D(placed.basis * Basis.from_scale(FLAT_SCALE), placed.origin)


## Da árvore em placed, em metros: x grossura (raio) do tronco, y raio da copa, z altura.
static func size_of(kind: WildsFlora.Kind, placed: Transform3D) -> Vector3:
	var scale: Vector3 = placed.basis.get_scale()
	var bounds: AABB = whole(kind).get_aabb()

	return Vector3(
		WildsFlora.rules()[kind].trunk_radius * scale.x,
		minf(bounds.size.x, bounds.size.z) * 0.5 * scale.x,
		bounds.end.y * scale.y
	)


static func _fruit_ball(material: Material) -> SphereMesh:
	var ball: SphereMesh = SphereMesh.new()

	ball.radius = FRUIT_RADIUS
	ball.height = FRUIT_RADIUS * 2.0
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = material

	return ball


static func _append_surfaces(target: ArrayMesh, source: Mesh) -> void:
	for surface in source.get_surface_count():
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(surface))
		target.surface_set_material(
			target.get_surface_count() - 1, source.surface_get_material(surface)
		)


static func _bark_material(mesh: Mesh) -> Material:
	for surface in mesh.get_surface_count():
		if is_bark(mesh.surface_get_material(surface)):
			return mesh.surface_get_material(surface)

	return mesh.surface_get_material(0)


static func is_bark(material: Material) -> bool:
	return (
		material != null
		and Array(BARK_NAMES).any(
			func(bark_name: String) -> bool: return material.resource_name.contains(bark_name)
		)
	)


## Casco da peça solta: os 8 cantos da caixa (encolhidos como o casco dos pedaços prontos). O casco
## da malha inteira custa centenas de ms numa árvore, e a caixa basta para o tombo e o rolar.
static func _box_points(bounds: AABB) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var center: Vector3 = bounds.get_center()

	for corner in 8:
		points.append(bounds.get_endpoint(corner).move_toward(center, BreakablePiece.HULL_SHRINK))

	return points
