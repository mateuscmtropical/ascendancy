class_name BossGround
extends RefCounted
## O chão em volta dos lugares de chefe: o terreiro, a estrada que chega até ele, os
## morros e as valas
## em volta e a boca da caverna, aberta no terreno. Cada planta (DungeonCatalog) que
## traz a constante
## GROUND entra aqui, e as elo-torres (LinkTowers) também;
## tudo nela está nos eixos da planta (x leste, z sul), alturas a partir do zero
## dela:
## - origin, level: o zero da planta no mundo (x, z) e a altura dele;
## - reach: até onde o lugar mexe no chão (quadrado em volta do zero);
## - pits: [retângulo, altura, subida por metro fora dele]: o chão não passa disto;
## - hills: [retângulo, altura, queda por metro fora dele]: o chão não fica abaixo disto;
## - ledges: retângulo em que as encostas sobem em degraus de rocha;
## - pads: [retângulo, altura, quanto ele se mistura em volta] e, na rampa, a altura do lado sul;
## - road: [x, z, altura] da ponta da estrada do andar até o lugar;
## - dry: retângulos em que não há superfície de lago;
## - yards: terra batida; holes: retângulos sem chão (a boca), em múltiplos de 2 m do mundo.


class Site:
	var origin: Vector2
	var level: float
	var reach: float
	var plan: Dictionary

	func _init(ground: Dictionary) -> void:
		origin = ground["origin"]
		level = ground["level"]
		reach = ground["reach"]
		plan = ground

	func has(spot: Vector2) -> bool:
		return absf(spot.x) < reach and absf(spot.y) < reach

	func list(key: String) -> Array:
		return plan.get(key, [])


const ROAD_HALF: float = 2.8
const ROAD_EDGE: float = 2.4
const YARD_EDGE: float = 2.4
## Em volta da boca o terreno passa por dentro da parede da caverna: ali não nasce capim (ele
## aparecia pendurado na rocha, lá dentro). Até onde nada nasce, e onde o capim volta inteiro.
const MOUTH_BARE: Vector2 = Vector2(2.0, 3.6)
## Em quantos metros os degraus de rocha entram.
const LEDGES_FADE: float = 18.0
const LEDGES_CLEAR: Vector2 = Vector2(2.0, 9.0)
## Folga em volta do terreiro em que não nasce árvore.
const TREES: float = 3.0

## Cada amostra de chão, colisão e planta consulta o catálogo. A grade só elimina os
## lugares distantes: site.has ainda decide a borda e a ordem é a do catálogo.
const CELL_SIZE: float = 128.0
const NO_SITES: Array = []

static var _sites: Array[Site] = []
static var _cells: Dictionary[Vector2i, Array] = {}


static func shaped(x: float, z: float, ground: float) -> float:
	for site: Site in _candidates(x, z):
		var spot: Vector2 = Vector2(x, z) - site.origin

		if site.has(spot):
			return site.level + _shape(site, spot, ground - site.level)

	return ground


## Terra batida: a estrada que chega e os terreiros.
static func path_share(x: float, z: float) -> float:
	for site: Site in _candidates(x, z):
		var spot: Vector2 = Vector2(x, z) - site.origin

		if not site.has(spot):
			continue

		var share: float = 0.0

		if not site.list("road").is_empty():
			share = 1.0 - smoothstep(ROAD_HALF - 0.6, ROAD_HALF + 0.6, _road_at(site, spot).x)

		for yard: Rect2 in site.list("yards"):
			var away: float = WildsPlace.distance_to_rect(yard, spot.x, spot.y)

			share = maxf(share, 1.0 - smoothstep(0.0, YARD_EDGE, away))

		for hole: Rect2 in site.list("holes"):
			var away: float = WildsPlace.distance_to_rect(hole, spot.x, spot.y)

			share = maxf(share, 1.0 - smoothstep(MOUTH_BARE.x, MOUTH_BARE.y, away))

		return share

	return 0.0


## No terreiro, na estrada ou na boca (+ folga): ali não nasce árvore nem moita.
static func is_kept(x: float, z: float, margin: float) -> bool:
	for site: Site in _candidates(x, z):
		var spot: Vector2 = Vector2(x, z) - site.origin

		if not site.has(spot):
			continue

		for pad: Array in site.list("pads"):
			if WildsPlace.distance_to_rect(pad[0], spot.x, spot.y) < margin + TREES:
				return true

		# A moita da encosta nascia por dentro da parede, ao lado da boca.
		for hole: Rect2 in site.list("holes"):
			if WildsPlace.distance_to_rect(hole, spot.x, spot.y) < margin + MOUTH_BARE.y:
				return true

		if not site.list("road").is_empty():
			return _road_at(site, spot).x < ROAD_HALF + margin

	return false


## Onde o terreno não tem chão: a boca de uma caverna.
static func is_open(x: float, z: float) -> bool:
	for site: Site in _candidates(x, z):
		var spot: Vector2 = Vector2(x, z) - site.origin

		if site.has(spot):
			return site.list("holes").any(
				func(hole: Rect2) -> bool:
					return (
						spot.x > hole.position.x
						and spot.x < hole.end.x
						and spot.y > hole.position.y
						and spot.y < hole.end.y
					)
			)

	return false


## Teste conservador uma vez por pedaço. A regra exata de abertura e a ordem dos
## lugares continuam em is_open; inclusive nas quatro bordas de colisão do pedaço.
static func may_have_open_ground(area: Rect2) -> bool:
	for site: Site in sites():
		for hole: Rect2 in site.list("holes"):
			var rect: Rect2 = Rect2(hole.position + site.origin, hole.size)

			if area.intersects(rect, true):
				return true

	return false


## Onde a superfície do lago não passa (dry): o corredor do templo desce por dentro da ilha, abaixo
## do nível da água. Um retângulo do mundo que toca area, ou vazio.
static func dry_in(area: Rect2) -> Rect2:
	for site in sites():
		for dry: Rect2 in site.list("dry"):
			var there: Rect2 = Rect2(dry.position + site.origin, dry.size)

			if there.intersects(area):
				return there.intersection(area)

	return Rect2()


## Lê as plantas. O relevo chama ao nascer, antes de as threads dos pedaços do mundo perguntarem.
static func settle() -> void:
	if not _sites.is_empty():
		return

	var found: Array[Site] = _read()
	var cells: Dictionary[Vector2i, Array] = {}

	for site in found:
		var radius: Vector2 = Vector2.ONE * site.reach
		var first: Vector2i = Vector2i(((site.origin - radius) / CELL_SIZE).floor())
		var last: Vector2i = Vector2i(((site.origin + radius) / CELL_SIZE).floor())

		for row in range(first.y, last.y + 1):
			for col in range(first.x, last.x + 1):
				var cell: Vector2i = Vector2i(col, row)

				cells.get_or_add(cell, []).append(site)

	_cells = cells
	_sites = found


static func _candidates(x: float, z: float) -> Array:
	settle()

	return _cells.get(Vector2i((Vector2(x, z) / CELL_SIZE).floor()), NO_SITES)


## Lidas na primeira pergunta, não ao carregar o script: conforme quem carregava primeiro, as
## plantas ainda estavam pela metade (os scripts se referem em círculo) e o mundo perdia o chão dos
## chefes.
static func sites() -> Array[Site]:
	settle()

	return _sites


static func _read() -> Array[Site]:
	var found: Array[Site] = []

	for boss: StringName in DungeonCatalog.BY_BOSS:
		var constants: Dictionary = DungeonCatalog.BY_BOSS[boss]["plan"].get_script_constant_map()

		if constants.has("GROUND"):
			found.append(Site.new(constants["GROUND"]))

	for ground in LinkTowers.grounds():
		found.append(Site.new(ground))

	found.append(Site.new(ForemanSpot.ground()))

	return found


static func _shape(site: Site, spot: Vector2, natural: float) -> float:
	var height: float = natural

	for pit: Array in site.list("pits"):
		var away: float = WildsPlace.distance_to_rect(pit[0], spot.x, spot.y)

		height = minf(height, pit[1] + away * pit[2])

	for hill: Array in site.list("hills"):
		var away: float = WildsPlace.distance_to_rect(hill[0], spot.x, spot.y)

		height = maxf(height, hill[1] - away * hill[2])

	if site.plan.has("ledges"):
		height = lerpf(
			height,
			AnchorGround.in_lifts(height, spot.x + site.origin.x, spot.y + site.origin.y),
			_ledge_share(site, spot)
		)

	for pad: Array in site.list("pads"):
		var away: float = WildsPlace.distance_to_rect(pad[0], spot.x, spot.y)

		if away < pad[2]:
			height = lerpf(_level_on(pad, spot), height, smoothstep(0.0, pad[2], away))

	if site.list("road").is_empty():
		return height

	var road: Vector2 = _road_at(site, spot)

	return lerpf(road.y, height, smoothstep(ROAD_HALF, ROAD_HALF + ROAD_EDGE, road.x))


## A altura do terreiro ali; a rampa sobe do lado norte para o sul.
static func _level_on(pad: Array, spot: Vector2) -> float:
	if pad.size() < 4:
		return pad[1]

	var rect: Rect2 = pad[0]

	return lerpf(pad[1], pad[3], clampf((spot.y - rect.position.y) / rect.size.y, 0.0, 1.0))


static func _ledge_share(site: Site, spot: Vector2) -> float:
	var clear: float = INF
	var away: float = WildsPlace.distance_to_rect(site.plan["ledges"], spot.x, spot.y)

	for pad: Array in site.list("pads"):
		clear = minf(clear, WildsPlace.distance_to_rect(pad[0], spot.x, spot.y))

	return (
		smoothstep(LEDGES_CLEAR.x, LEDGES_CLEAR.y, clear)
		* (1.0 - smoothstep(0.0, LEDGES_FADE, away))
	)


## A estrada mais perto dali: metros até o meio dela e a altura dela naquele ponto.
static func _road_at(site: Site, spot: Vector2) -> Vector2:
	var line: Array = site.list("road")
	var found: Vector2 = Vector2(INF, 0.0)

	for index in line.size() - 1:
		var from: Vector3 = line[index]
		var to: Vector3 = line[index + 1]
		var along: Vector2 = Vector2(to.x - from.x, to.y - from.y)
		var share: float = clampf(
			(spot - Vector2(from.x, from.y)).dot(along) / along.length_squared(), 0.0, 1.0
		)
		var away: float = spot.distance_to(Vector2(from.x, from.y) + along * share)

		if away < found.x:
			found = Vector2(away, lerpf(from.z, to.z, share))

	return found
