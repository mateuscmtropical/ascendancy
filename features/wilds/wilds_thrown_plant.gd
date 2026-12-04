class_name WildsThrownPlant
extends RefCounted
## A árvore ou a pedra que um golpe quebra e joga, só em números: o que sobra no lugar, as peças, o
## casco e como cada uma sai voando. A conta do golpe (WildsFloraSweep) deixa isso pronto na thread,
## guardado em WildsFloraHit.thrown_from, e no quadro sobra soltar os corpos
## (WildsFloraDebris.throw_plant).

var kind: WildsFlora.Kind
## Onde a planta estava (no mundo).
var placed: Transform3D
## O toco, ou nada: a que leva energia demais sai arrancada, e a que já estava deitada não tem toco.
var damage: WildsBreakables.Damage
## No fogo a copa da árvore queima na hora e só a casca voa.
var is_burning_tree: bool
var mesh: Mesh
## Onde cada peça nasce, com a escala; todas têm a mesma malha, a mesma escala e o mesmo casco.
var spots: Array[Transform3D] = []
var hull_points: PackedVector3Array
var velocities: PackedVector3Array = PackedVector3Array()


## is_lying: a árvore que um vento de antes deitou.
func _init(
	plant_kind: WildsFlora.Kind, standing: Transform3D, hit: WildsFloraHit, is_lying: bool = false
) -> void:
	var sort: WildsFloraBreaker.Sort = WildsFloraBreaker.sort_of(plant_kind)
	var is_tree: bool = sort == WildsFloraBreaker.Sort.TREE
	var energy: float = hit.energy_on(standing, WildsFloraDebris.height_of(plant_kind, standing))
	var most: float = WildsBreakables.RESISTANCE_BY_SORT[sort] * WildsBreakables.UPROOT_SHARE
	var leaves_stump: bool = is_tree and not is_lying and energy <= most

	kind = plant_kind
	placed = standing
	damage = WildsBreakables.Damage.STUMP if leaves_stump else WildsBreakables.Damage.GONE
	is_burning_tree = is_tree and hit.burns(placed.origin)
	mesh = WildsFloraBreaker.bark(kind) if is_burning_tree else WildsFloraBreaker.whole(kind)

	if is_tree:
		spots.append(placed)
	else:
		spots.assign(WildsFloraBreaker.shards(kind).map(_on_plant))

	hull_points = WildsFloraBreaker.hull_points_of(kind, mesh, spots[0])

	for spot in spots:
		velocities.append(WildsFloraDebris.velocity_of(mesh, spot, kind, hit))


## A planta em standing quebra e voa com hit? O mesmo que WildsBreakables decide para ela; a deitada
## que a lâmina pega fica para ele.
static func is_thrown(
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
