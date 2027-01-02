class_name WildsPlace
extends RefCounted
## Um lugar construído do plano do andar (world/floors/floorN_layout.json): cidade, vila, posto
## militar, acampamento, forte de bandidos ou masmorra. `core` é o chão achatado onde se
## constrói (muro, casas, tendas); em volta dele o relevo volta ao natural em `ring` metros;
## `clear` é o chão limpo (nada de planta, rio ou bicho solto) que o dono desenhou (`size` do JSON).

enum Kind { CITY_BIG, CITY_MEDIUM, VILLAGE, POST, POST_TAKEN, CAMP, STRONGHOLD, DUNGEON }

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
## Metros fora do chão construído em que a terra batida volta a ser relva.
const EARTH_FADE: float = 5.0
const DUNGEON_EARTH_FADE: float = 2.0
## Metros sem mato em volta das paredes da masmorra.
const BARE_FOOT: float = 3.0
## Foco de bandidos com raio daqui para cima é o forte.
const STRONGHOLD_RADIUS: float = 200.0
## Acampamento e forte: em quantas direções se mede o morro em volta (a partir de +X, para +Z), a
## quantos metros do miolo, e quanto o relevo natural precisa subir ali para haver pedra daquele
## lado. Decisão do dono (23/12): pedra depende do terreno, planície não tem paredão. Os números
## são do Claude.
const HILL_WAYS: int = 24
const HILL_REACH: float = 72.0
const HILL_RISE: float = 10.0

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
## Metros que a rampa se afasta do meio do lugar, para um patamar do meio maior.
var ramp_shift: float = 0.0
## Só acampamento e forte: quanto o relevo natural sobe acima do chão em cada uma das HILL_WAYS
## direções (WildsPads.settle).
var hills: PackedFloat32Array = PackedFloat32Array()
## A planta com ruas, casas e quintais (WildsVillagePlan); null onde o gerador ainda não tem uma.
## Com planta o miolo é um patamar só, e o chão entre as casas é gramado em vez de terra batida.
var layout: WildsPlaceLayout
## Só a masmorra: o contorno das paredes dela (o chão achatado em volta segue mato) e o chefe.
var outline: Rect2 = Rect2()
var floors: Array[Rect2] = []
var boss_id: StringName
var earth_fade: float = EARTH_FADE
## Só a masmorra em dois patamares: quanto a metade sul do miolo fica acima da norte (m).
var step: float = 0.0
## Onde o chão da masmorra é terra pisada (pé dos muros); nos outros lugares, o miolo.
var trodden: Array[Rect2] = []
## Só a masmorra que tem um caminho gasto até a porta: a terra e a relva diante dela (null sem um).
var yard: WornYard


## Todos os lugares do plano, na ordem: cidades e vilas, postos, focos de bandido, masmorras.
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

	var spots: Dictionary[StringName, Vector2] = DungeonCatalog.spots(layout)

	for id: StringName in spots:
		found.append(_make_dungeon(found.size(), id, spots[id]))

	return found


func core() -> Rect2:
	return Rect2(center - Vector2.ONE * core_half, Vector2.ONE * core_half * 2.0)


## Lugar de chefe que molda o relevo em volta em vez de o achatar (BossGround).
func shapes_own_ground() -> bool:
	return kind == Kind.DUNGEON and core_half == 0.0


## O chão limpo: o `size` do plano, sempre pelo menos até o fim do anel de mistura.
func clear() -> Rect2:
	return Rect2(center - Vector2.ONE * clear_half, Vector2.ONE * clear_half * 2.0)


## O chão construído: o miolo, ou só os pisos e as paredes da masmorra (o pátio dela é relva).
func built_rects() -> Array[Rect2]:
	# Sem o tipo escrito, o literal dentro do `if` sai como Array solto e quem o recebe recusa.
	var whole: Array[Rect2] = [core()]

	return whole if floors.is_empty() else floors


## Metros do ponto ao chão construído (0 sobre ele).
func distance_to_built(x: float, z: float) -> float:
	return _distance_to_any(built_rects(), x, z)


## Metros do ponto à terra batida (0 sobre ela).
func distance_to_earth(x: float, z: float) -> float:
	return distance_to_built(x, z) if trodden.is_empty() else _distance_to_any(trodden, x, z)


static func _distance_to_any(rects: Array[Rect2], x: float, z: float) -> float:
	var nearest: float = INF

	for rect in rects:
		nearest = minf(nearest, distance_to_rect(rect, x, z))

	return nearest


## Metros do ponto ao retângulo, lado a lado (0 dentro dele).
static func distance_to_rect(rect: Rect2, x: float, z: float) -> float:
	var offset: Vector2 = (Vector2(x, z) - rect.get_center()).abs() - rect.size * 0.5

	return maxf(maxf(offset.x, offset.y), 0.0)


## O chão sem planta nenhuma: o limpo inteiro, ou só o pé das paredes da masmorra.
func bare() -> Rect2:
	return outline.grow(BARE_FOOT) if outline.has_area() else clear()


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
	var past: float = along - edge * strip - ramp_shift * signf(edge * strip - core_half)

	if count == 1:
		return levels[0]

	return lerpf(levels[edge - 1], levels[edge], smoothstep(-ramp * 0.5, ramp * 0.5, past))


## Há um morro naquela direção. Uma direção sozinha não conta: é um calombo, não um morro.
func is_hill_toward(way: Vector2) -> bool:
	var index: int = posmod(roundi(way.angle() / TAU * HILL_WAYS), HILL_WAYS)

	if hills.is_empty() or hills[index] < HILL_RISE:
		return false

	return maxf(hills[index - 1], hills[(index + 1) % HILL_WAYS]) >= HILL_RISE


static func _make_dungeon(index: int, boss: StringName, spot: Vector2) -> WildsPlace:
	var place: WildsPlace = WildsPlace.new()
	var entry: Dictionary = DungeonCatalog.BY_BOSS[boss]
	var plan: GDScript = entry["plan"]

	place.id = index
	place.kind = Kind.DUNGEON
	place.boss_id = boss
	place.center = spot
	place.core_half = entry["core_half"]
	place.step = entry.get("step", 0.0)
	place.ring = MIN_RING
	place.clear_half = place.core_half + place.ring
	place.outline = plan.OUTLINE
	place.outline.position += DungeonCatalog.origin_of(boss, spot)
	place.earth_fade = DUNGEON_EARTH_FADE

	place.floors.assign(plan.PAVED.map(_moved.bind(DungeonCatalog.origin_of(boss, spot))))
	place.trodden.assign(plan.TRODDEN.map(_moved.bind(DungeonCatalog.origin_of(boss, spot))))

	if plan == ArmorKeepPlan:
		place.yard = ArmorKeepPlan.yard(DungeonCatalog.origin_of(boss, spot))

	if place.shapes_own_ground():
		place.levels = [plan.GROUND["level"]]
		place.ring = 0.0
		place.clear_half = 0.0

	return place


static func _moved(rect: Rect2, origin: Vector2) -> Rect2:
	return Rect2(rect.position + origin, rect.size)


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
