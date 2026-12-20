class_name WildsPlace
extends RefCounted
## Um lugar construído do plano do andar (world/floors/floorN_layout.json): cidade, vila, posto
## militar, acampamento ou forte de bandidos. `core` é o chão achatado onde se constrói (muro,
## casas, tendas); em volta dele o relevo volta ao natural em `ring` metros; `clear` é o chão
## limpo (nada de planta, rio ou bicho solto) que o dono desenhou (`size` do JSON).

enum Kind { CITY_BIG, CITY_MEDIUM, VILLAGE, POST, POST_TAKEN, CAMP, STRONGHOLD }

## Metade do lado do miolo construído (pedido do dono, 08/12: cidade grande ~700 m, média ~450 m,
## posto ~120 m; a vila encolheu de 160 para 130 m em 20/12, quando ganhou ruas: menor e cheia,
## número do Claude). Acampamento e forte saem do raio do foco de bandidos.
const CORE_HALF_BY_KIND: Dictionary[Kind, float] = {
	Kind.CITY_BIG: 350.0,
	Kind.CITY_MEDIUM: 225.0,
	Kind.VILLAGE: 65.0,
	Kind.POST: 60.0,
	Kind.POST_TAKEN: 60.0,
}
## Parte do raio do foco de bandidos que vira miolo (o resto é o chão limpo em volta, onde os
## bandos de CreatureWildSites rondam).
const CORE_SHARE_OF_RADIUS: Dictionary[Kind, float] = {
	Kind.CAMP: 0.33,
	Kind.STRONGHOLD: 0.4,
}
## Largura mínima da faixa em que o chão volta ao relevo natural, fora do miolo, em partes da
## metade do miolo (WildsPads alarga onde o relevo pede).
const RING_SHARE: float = 0.45
const MIN_RING: float = 40.0
const KIND_BY_TOWN: Dictionary[String, Kind] = {
	"city_big": Kind.CITY_BIG,
	"city_medium": Kind.CITY_MEDIUM,
	"village": Kind.VILLAGE,
}
## Foco de bandidos com raio daqui para cima é o forte.
const STRONGHOLD_RADIUS: float = 200.0

var id: int = 0
var kind: Kind = Kind.CAMP
var name: String = ""
var center: Vector2 = Vector2.ZERO
var core_half: float = 0.0
var ring: float = 0.0
var clear_half: float = 0.0
## Altura do chão de cada patamar do miolo (WildsPads.settle): um só onde o relevo é brando, dois
## ou três em fila ao longo de `terrace_axis` onde ele passa de WildsPads.TERRACE_RELIEF.
var levels: PackedFloat32Array = PackedFloat32Array([0.0])
var terrace_axis: Vector2 = Vector2.RIGHT
## Largura da rampa entre dois patamares.
var ramp: float = 0.0
## A planta com ruas, casas e quintais (WildsVillagePlan); null onde o gerador ainda não tem uma.
## Com planta o miolo é um patamar só, e o chão entre as casas é gramado em vez de terra batida.
var layout: WildsPlaceLayout


## Todos os lugares do plano, na ordem: cidades e vilas, postos, focos de bandido.
static func all_of(layout: FloorLayout) -> Array[WildsPlace]:
	var found: Array[WildsPlace] = []

	for town: Dictionary in layout.towns:
		found.append(_make(found.size(), KIND_BY_TOWN.get(town["kind"], Kind.VILLAGE), town))

	for post: Dictionary in layout.posts:
		var taken: bool = post.get("taken_by_bandits", false)

		found.append(_make(found.size(), Kind.POST_TAKEN if taken else Kind.POST, post))

	for camp: Dictionary in layout.bandit_camps:
		var is_fort: bool = camp.get("radius", 0.0) >= STRONGHOLD_RADIUS

		found.append(_make(found.size(), Kind.STRONGHOLD if is_fort else Kind.CAMP, camp))

	return found


func core() -> Rect2:
	return Rect2(center - Vector2.ONE * core_half, Vector2.ONE * core_half * 2.0)


## O chão limpo: o `size` do plano, sempre pelo menos até o fim do anel de mistura.
func clear() -> Rect2:
	return Rect2(center - Vector2.ONE * clear_half, Vector2.ONE * clear_half * 2.0)


## Quanto o ponto (x, z) está fora do miolo, em metros (0 dentro dele).
func distance_to_core(x: float, z: float) -> float:
	return maxf(maxf(absf(x - center.x) - core_half, absf(z - center.y) - core_half), 0.0)


## Fora do chão limpo, em metros (0 dentro dele). Lado a lado, como a distância à pegada da vila.
func distance_to_clear(x: float, z: float) -> float:
	return maxf(maxf(absf(x - center.x) - clear_half, absf(z - center.y) - clear_half), 0.0)


## Altura do chão achatado em (x, z): a do patamar do ponto (o ponto do miolo mais perto, para
## quem está fora), com rampa de inclinação zero nas duas pontas entre um patamar e o seguinte.
func floor_at(x: float, z: float) -> float:
	var count: int = levels.size()
	var strip: float = core_half * 2.0 / count
	var along: float = clampf(
		(Vector2(x, z) - center).dot(terrace_axis) + core_half, 0.0, core_half * 2.0
	)
	var edge: int = clampi(roundi(along / strip), 1, maxi(count - 1, 1))
	var past: float = along - edge * strip

	if count == 1:
		return levels[0]

	return lerpf(levels[edge - 1], levels[edge], smoothstep(-ramp * 0.5, ramp * 0.5, past))


static func _make(index: int, place_kind: Kind, entry: Dictionary) -> WildsPlace:
	var place: WildsPlace = WildsPlace.new()
	var radius: float = entry.get("radius", 0.0)
	var drawn_half: float = maxf(entry.get("size", 0.0) * 0.5, radius)

	place.id = index
	place.kind = place_kind
	place.name = entry.get("name", "")
	place.center = FloorLayout.spot_of(entry)
	place.core_half = CORE_HALF_BY_KIND.get(
		place_kind, radius * CORE_SHARE_OF_RADIUS.get(place_kind, 0.0)
	)
	place.ring = maxf(place.core_half * RING_SHARE, MIN_RING)
	place.clear_half = maxf(drawn_half, place.core_half + place.ring)

	return place
