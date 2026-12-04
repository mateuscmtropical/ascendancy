class_name WildsThrownPlant
extends RefCounted
## A árvore ou a pedra que um golpe quebra e joga, só em números: as peças dela, o casco e como cada
## uma sai voando. A conta do golpe (WildsFloraSweep) deixa isso pronto na thread, guardado em
## WildsFloraHit.thrown_from, e no quadro sobra soltar os corpos (WildsFloraDebris.throw_pieces).

var kind: WildsFlora.Kind
## Onde a planta estava (no mundo).
var placed: Transform3D
var mesh: Mesh
## Onde cada peça nasce, com a escala; todas têm a mesma malha, a mesma escala e o mesmo casco.
var spots: Array[Transform3D] = []
var hull_points: PackedVector3Array
var velocities: PackedVector3Array = PackedVector3Array()


## No fogo a copa da árvore queima na hora e só a casca voa; a pedra estoura em cacos.
func _init(plant_kind: WildsFlora.Kind, standing: Transform3D, hit: WildsFloraHit) -> void:
	var is_tree: bool = WildsFloraBreaker.sort_of(plant_kind) == WildsFloraBreaker.Sort.TREE
	var is_bare: bool = is_tree and hit.burns(standing.origin)

	kind = plant_kind
	placed = standing
	mesh = WildsFloraBreaker.bark(kind) if is_bare else WildsFloraBreaker.whole(kind)

	if is_tree:
		spots.append(placed)
	else:
		spots.assign(WildsFloraBreaker.shards(kind).map(_on_plant))

	hull_points = WildsFloraBreaker.hull_points_of(kind, mesh, spots[0])

	for spot in spots:
		velocities.append(WildsFloraDebris.velocity_of(mesh, spot, kind, hit))


## O que a conta de hit deixou pronto; a planta que mudou de lugar depois dela é contada agora.
static func of(
	plant_kind: WildsFlora.Kind, standing: Transform3D, hit: WildsFloraHit
) -> WildsThrownPlant:
	var counted: WildsThrownPlant = hit.thrown_from.get(standing)

	return counted if counted != null else WildsThrownPlant.new(plant_kind, standing, hit)


## A planta em standing deve quebrar e voar com hit? (WildsBreakables decide na vez dela.)
static func is_expected(
	plant_kind: WildsFlora.Kind, standing: Transform3D, hit: WildsFloraHit
) -> bool:
	var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(plant_kind)

	if sort == WildsFloraBreaker.Sort.TREE:
		return (
			not hit.slices(standing.origin)
			and (
				hit.beats(standing, plant_kind) or (hit.has_zones() and hit.burns(standing.origin))
			)
		)

	return sort == WildsFloraBreaker.Sort.STONE and hit.beats(standing, plant_kind)


func _on_plant(shard: Transform3D) -> Transform3D:
	return placed * shard
