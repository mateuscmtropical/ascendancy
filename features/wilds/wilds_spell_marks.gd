class_name WildsSpellMarks
extends Node
## Marcas no chão do mundo gerado das magias que não são a explosão (ela chama WildsScars direto):
## a bola de fogo que bate no chão comum abre ali um chão de cratera pequeno com cova chamuscada e
## fogo, e o corte deita a relva alta (WildsGrass.cut_along) na linha da lâmina e, onde ela entra
## numa encosta, abre um talho (CutTrench) num chão de cratera que cobre o corte inteiro. Fica no
## grupo Destruction.WORLD_IMPACT_GROUP; criado pelo WildsScars, que é quem cava.

## A bola de fogo só marca o chão se bateu até isso acima ou abaixo dele (não num tronco no alto).
const GROUND_REACH: float = 1.5
## Até onde o fogo da bola pega, pelo raio do estouro dela.
const FIRE_SHARE: float = 1.1
## De quanto em quanto (metros) o caminho da bola é olhado (open_groove).
const PATH_STEP: float = 2.0

## A lâmina deita a relva por onde passa até esta altura do chão (o vento dela). Inclinada, só o
## lado baixo dela chega lá.
const BLADE_WIND_HEIGHT: float = 1.6

var scars: WildsScars

## Chões que o sulco da bola de fogo cavou desde a última subida.
var _grooved: Dictionary[WildsScar, Rect2] = {}


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func take_world_impact(impact: Impact, context: Node3D) -> void:
	if impact.is_cut():
		_cut_grass(impact)
		_cut_slope(impact)

	if context is Fireball:
		_mark_fireball(impact, context)


## A bola de fogo baixa vai passar de start a end: abre já um chão de cratera só (MAX_SCARS) que
## cobre o caminho todo, para dig_groove cavar o sulco nele. Na cidade não há o que cavar: vale
## só o caminho fora dela, até o primeiro muro.
func open_groove(start: Vector3, end: Vector3, half_width: float) -> void:
	var steps: int = maxi(ceili(start.distance_to(end) / PATH_STEP), 1)
	var spots: Array = range(steps + 1).map(
		func(step: int) -> Vector3: return start.lerp(end, step / float(steps))
	)
	var first: int = spots.find_custom(scars.covers)

	if first == -1:
		return

	var area: Rect2 = Rect2(Vector2(spots[first].x, spots[first].z), Vector2.ZERO)

	for spot: Vector3 in spots.slice(first):
		if not scars.covers(spot):
			break

		area = area.expand(Vector2(spot.x, spot.z))

	var center: Vector2 = area.grow(half_width).get_center()
	var reach: float = maxf(area.size.x, area.size.y) * 0.5 + half_width

	scars.prepare_blast(Vector3(center.x, 0.0, center.y), reach / ExplosionSpell.FIRE_SHARE)


## Uma bola de fogo carrega em point: num chão já aberto, as chamas dela vão ficando prontas, umas
## poucas por quadro. Feitas todas na primeira célula que acendia, travavam o jogo (150 ms).
func expect_fire(point: Vector3) -> void:
	var scar: WildsScar = _scar_under(point)

	if scar != null and scar.get_parent() == scars:
		scar.fires.for_radius(FIRE_SHARE).expect_fire()


## O fogo vivo do chão de cratera (o mesmo da explosão) em point, num chão já aberto (open_groove):
## o rastro e o chão embaixo da bola carregando. Fica longe de caster e não trava a thread do fogo.
func ignite(point: Vector3, radius: float, caster: Node3D) -> void:
	scars.keep_clear_of = caster
	scars.keep_clear_radius = Fireball.CASTER_SAFE_RADIUS
	scars.ignite(point, radius, true)


## Cava o trecho from-to do sulco no chão de cratera aberto por open_groove (nada fora dele).
func dig_groove(from: Vector3, to: Vector3, half_width: float, depth: float) -> void:
	var scar: WildsScar = _scar_under((from + to) * 0.5)
	var reach: float = from.distance_to(to) * 0.5 + half_width

	if scar == null:
		return

	for slice in WildsScarArea.slices_for(scar, reach):
		scars.push(_dig_if_placed.bind(scar, from, to, half_width, depth, slice))

	# As plantas do sulco descem com ele (antes só um talho ou cratera depois as acertava).
	var dug: Rect2 = Rect2(Vector2(from.x, from.z), Vector2.ZERO).expand(Vector2(to.x, to.z))

	dug = dug.grow(half_width + WildsScars.TRENCH_PLANT_MARGIN)
	_grooved[scar] = _grooved[scar].merge(dug) if _grooved.has(scar) else dug


## Sobe o que o sulco cavou (dig_groove) para a GPU e a colisão.
func settle_groove() -> void:
	for scar in _grooved:
		scars.push(_settle_if_placed.bind(scar))
		scars.plants.conform_soon(scar, _grooved[scar])

	_grooved.clear()


## A explosão que a magia carrega vai cair aqui: o chão dela já vai ficando pronto.
func foresee_world_impact(impact: Impact, context: Node3D) -> void:
	var blast_radius: float = GroundBlast.radius_of(impact, context)

	if blast_radius > 0.0:
		scars.foresee_blast(impact.origin, blast_radius, context)


func _cut_grass(impact: Impact) -> void:
	var ground: float = scars.streamer.height_at(impact.origin.x, impact.origin.z)
	var reach: Vector2 = grass_reach(impact, impact.origin.y - ground)
	var start: Vector3 = impact.origin
	var half_width: float = (reach.y - reach.x) / 2.0

	if scars.grass == null or half_width <= 0.0:
		return

	start += impact.direction.cross(Vector3.UP).normalized() * (reach.x + reach.y) / 2.0
	scars.grass.cut_along(start, start + impact.direction * impact.length, half_width, impact.whole)


## O trecho que entra no chão abre o talho; o primeiro abre o chão de cratera do corte inteiro
## (whole, e as outras lâminas do risco, Impact.parts: um chão só para todas), e os seguintes usam
## o mesmo.
func _cut_slope(impact: Impact) -> void:
	var whole: Impact = impact.whole if impact.whole != null else impact
	var area: Rect2 = CutTrench.footprint(whole)

	for part in impact.parts:
		area = area.merge(CutTrench.footprint(part))

	var center: Vector2 = area.get_center()
	var reach: float = maxf(area.size.x, area.size.y) / 2.0

	if not CutTrench.bites(whole, scars.height_at):
		return

	scars.prepare_blast(Vector3(center.x, 0.0, center.y), reach / ExplosionSpell.FIRE_SHARE)
	scars.cut_trench(impact, whole)


## De onde a onde, em metros para o lado direito da linha, a lâmina que corre a clearance metros do
## chão passa baixo o bastante para deitar a relva.
static func grass_reach(impact: Impact, clearance: float) -> Vector2:
	var half_width: float = maxf(impact.half_width * cos(impact.roll), impact.radius)
	var slope: float = tan(impact.roll)
	var spare: float = BLADE_WIND_HEIGHT - clearance

	if absf(slope) < Impact.SLOPED_BLADE:
		return Vector2(-half_width, half_width) if spare >= 0.0 else Vector2.ZERO

	if slope > 0.0:
		return Vector2(-half_width, clampf(spare / slope, -half_width, half_width))

	return Vector2(clampf(spare / slope, -half_width, half_width), half_width)


## No chão de cratera que já existe quem cava é a própria bola (Fireball): aqui só o fogo.
func _mark_fireball(impact: Impact, fireball: Fireball) -> void:
	var point: Vector3 = impact.origin
	var radius: float = impact.radius
	var ground_height: float = scars.streamer.height_at(point.x, point.z)
	var spot: Vector2 = Vector2(point.x, point.z)
	var is_on_scar: bool = scars.scars().any(
		func(scar: WildsScar) -> bool: return scar.rect.has_point(spot)
	)

	if is_on_scar:
		ground_height = scars.height_at(point)

	if absf(point.y - ground_height) > GROUND_REACH:
		return

	scars.keep_clear_of = fireball.live_caster()
	scars.keep_clear_radius = Fireball.CASTER_SAFE_RADIUS

	if is_on_scar:
		scars.ignite(point, radius * FIRE_SHARE)

		return

	if not scars.opens_small(point, radius):
		return

	scars.prepare_blast(point, radius)
	scars.dig_crater(point, radius * Fireball.CRATER_SHARE, radius * Fireball.CRATER_DEPTH_SHARE)
	scars.scorch(point, radius * Fireball.SCORCH_SHARE, Fireball.SCORCH_AMOUNT)
	scars.ignite(point, radius * FIRE_SHARE)


func _scar_under(point: Vector3) -> WildsScar:
	var spot: Vector2 = Vector2(point.x, point.z)
	var under: Array[WildsScar] = scars.scars().filter(
		func(scar: WildsScar) -> bool: return scar.rect.has_point(spot)
	)

	return under[-1] if not under.is_empty() else null


func _dig_if_placed(
	scar: WildsScar, from: Vector3, to: Vector3, half_width: float, depth: float, slice: Vector2i
) -> void:
	if is_instance_valid(scar) and scar.get_parent() == scars:
		scar.ground.dig_groove(from, to, half_width, depth, slice)


func _settle_if_placed(scar: WildsScar) -> void:
	if is_instance_valid(scar) and scar.get_parent() == scars:
		scar.ground.settle_groove()
