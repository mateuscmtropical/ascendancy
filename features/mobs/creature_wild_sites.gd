class_name CreatureWildSites
extends RefCounted
## Os bandos do resto do andar (pedido do dono, 08/12: bicho no mapa todo, no campo e nas montanhas,
## e bandido em menos quantidade, mas espalhado): uma grade de CELL metros cobre o mundo limitado
## (WildsTerrain.WORLD_HALF_SIZE, sem a cordilheira da borda); cada casa tem um bando com chance
## SITE_CHANCE, num ponto sorteado dentro dela. A espécie sai da faixa de distância da vila: perto,
## javali e slime; longe, lobo e goblin; em volta das aldeias dos slimes grandes, a caça deles. Fora
## as casas coladas na vila e nos bandos dos anéis dela (CreatureRings) e as dentro de cidade, posto
## e foco de bandido (FloorLayout). Os focos do plano ganham bandos de bandido fixos, e o posto
## tomado vira um acampamento deles. Água só se confere na hora de nascer (o terreno longe ainda não
## carregou).

## Um bando a cada ~75 m, como os campos de caça dos MMOs (World of Warcraft, Ragnarok), o molde do
## andar: de qualquer lugar há uns 8 bandos a CreatureRings.WAKE_DISTANCE do jogador. Com casas de
## 240 m havia 0,7 e se andava no vazio (o dono, 19/12: "o mapa inteiro deve estar repleto de
## mobs"). Números do Claude, dono não escolheu.
const CELL: float = 75.0
const SITE_CHANCE: float = 0.85
## Parte da casa que fica livre em cada beira: bandos vizinhos não nascem um em cima do outro.
const CELL_MARGIN: float = 0.2
## Até aqui da vila (centro) só há os bandos dos anéis do CreatureRings, e a partir daqui nenhum
## bando nasce a menos de RING_SITE_GAP de um deles.
const RINGS_REACH: float = 300.0
const RING_SITE_GAP: float = 60.0
## Daqui para fora (do centro da vila) não há mais bando de anel.
const RINGS_END: float = 640.0
## Peso de cada espécie por faixa de distância da vila (vale a primeira faixa que cabe).
const WEIGHTS_BY_REACH: Array = [
	[560.0, {"BOAR": 1.0, "SLIME": 3.0, "WOLF": 2.0, "GOBLIN_RAGGED": 2.0, "BANDIT": 0.5}],
	[1500.0, {"BOAR": 3.0, "SLIME": 3.0, "WOLF": 2.0, "GOBLIN_RAGGED": 2.0, "BANDIT": 0.5}],
	[
		3000.0,
		{"BOAR": 1.0, "SLIME": 2.0, "WOLF": 3.0, "GOBLIN_RAGGED": 2.0, "GOBLIN": 2.0, "BANDIT": 0.6}
	],
	[INF, {"SLIME": 2.0, "WOLF": 3.0, "GOBLIN_RAGGED": 1.0, "GOBLIN": 3.0, "BANDIT": 0.7}],
]
## Parte dos bandos que é rebanho (CreatureHerd) e o peso de cada um, em qualquer distância.
const HERD_SHARE: float = 0.3
const HERD_WEIGHTS: Dictionary = {"COW": 1.0, "HORSE": 1.0, "PIG": 1.0, "ZEBRA": 1.0}
## Bandos de bandido em cada foco do plano (pelo raio dele) e no posto tomado.
const BANDIT_GROUPS_PER_100M: float = 1.5
const TAKEN_POST_GROUPS: int = 4
## Em volta das aldeias dos slimes grandes (AlmosteadGround.HUNT): a caça deles, lobo e javali, e
## bandos de slime. Sem rebanho: já comeram.
const HUNT_WEIGHTS: Dictionary = {"BOAR": 3.0, "WOLF": 3.0, "SLIME": 2.0}


## Os lugares de bando do andar inteiro, menos perto da vila e dos bandos ring_sites dela.
static func place(
	layout: FloorLayout, random: RandomNumberGenerator, ring_sites: Array[CreatureRings.Site] = []
) -> Array[CreatureRings.Site]:
	var found: Array[CreatureRings.Site] = []
	var limit: float = WildsTerrain.WORLD_HALF_SIZE - WildsTerrain.EDGE_KEEP_OUT
	var side: int = int(limit * 2.0 / CELL)

	for cell in side * side:
		var corner: Vector2 = Vector2(cell % side, cell / side) * CELL - Vector2(limit, limit)
		var inside: Vector2 = Vector2(
			random.randf_range(CELL_MARGIN, 1.0 - CELL_MARGIN),
			random.randf_range(CELL_MARGIN, 1.0 - CELL_MARGIN)
		)
		var spot: Vector2 = corner + inside * CELL
		var roll: float = random.randf()

		if roll < SITE_CHANCE and _is_free(spot, layout, ring_sites):
			found.append(_wild_site(spot, random))

	_place_bandits(layout, random, found)

	# Depois do sorteio, para os bandos do resto do andar ficarem onde estavam.
	return found.filter(
		func(site: CreatureRings.Site) -> bool:
			return not DungeonCatalog.is_near_one(layout, Vector2(site.spot.x, site.spot.z))
	)


static func _is_free(
	spot: Vector2, layout: FloorLayout, ring_sites: Array[CreatureRings.Site]
) -> bool:
	var reach: float = spot.length()

	if reach <= RINGS_REACH or layout.is_settled_at(spot) or layout.is_in_camp(spot):
		return false

	if AlmosteadGround.distance_to_home(spot.x, spot.y) < AlmosteadGround.OWN:
		return false

	return reach > RINGS_END or not ring_sites.any(_is_beside.bind(spot))


static func _is_beside(site: CreatureRings.Site, spot: Vector2) -> bool:
	return Vector2(site.spot.x, site.spot.z).distance_to(spot) < RING_SITE_GAP


## Espécie sorteada pelos pesos da faixa de distância da vila em que spot cai.
static func species_at(spot: Vector2, random: RandomNumberGenerator) -> Creature.Species:
	var is_herd: bool = random.randf() < HERD_SHARE
	var weights: Dictionary = HERD_WEIGHTS if is_herd else _weights_at(spot.length())

	if is_hunted(spot):
		weights = HUNT_WEIGHTS

	var total: float = weights.values().reduce(
		func(sum: float, w: float) -> float: return sum + w, 0.0
	)
	var pick: float = random.randf() * total

	for name: String in weights:
		pick -= weights[name]

		if pick <= 0.0:
			return Creature.Species[name]

	return Creature.Species.WOLF


## Terreno de caça dos slimes grandes: só aqui um deles anda à frente de um bando de slime.
static func is_hunted(spot: Vector2) -> bool:
	return AlmosteadGround.distance_to_home(spot.x, spot.y) < AlmosteadGround.HUNT


static func _weights_at(distance: float) -> Dictionary:
	for band: Array in WEIGHTS_BY_REACH:
		if distance <= band[0]:
			return band[1]

	return WEIGHTS_BY_REACH[-1][1]


static func _place_bandits(
	layout: FloorLayout, random: RandomNumberGenerator, found: Array[CreatureRings.Site]
) -> void:
	var camps: Array = layout.bandit_camps.duplicate()

	camps.append_array(
		layout.posts.filter(
			func(post: Dictionary) -> bool: return post.get("taken_by_bandits", false)
		)
	)

	for camp: Dictionary in camps:
		var reach: float = camp.get("radius", camp.get("size", 200.0) / 2.0)
		var groups: int = (
			TAKEN_POST_GROUPS
			if camp.has("taken_by_bandits")
			else maxi(1, roundi(reach / 100.0 * BANDIT_GROUPS_PER_100M))
		)

		_ring_of_bandits(FloorLayout.spot_of(camp), reach * 0.6, groups, random, found)


static func _ring_of_bandits(
	center: Vector2,
	reach: float,
	groups: int,
	random: RandomNumberGenerator,
	found: Array[CreatureRings.Site]
) -> void:
	for index in groups:
		var angle: float = TAU * index / groups + random.randf_range(-0.3, 0.3)
		var spot: Vector2 = (
			center + Vector2.from_angle(angle) * reach * random.randf_range(0.3, 1.0)
		)

		found.append(CreatureRings.Site.new(Creature.Species.BANDIT, _flat(spot)))


## No terreno de caça das aldeias (is_hunted) o bando de slime sai com um slime grande.
static func _wild_site(spot: Vector2, random: RandomNumberGenerator) -> CreatureRings.Site:
	var site: CreatureRings.Site = CreatureRings.Site.new(species_at(spot, random), _flat(spot))

	site.has_leader = site.species == Creature.Species.SLIME and is_hunted(spot)

	return site


static func _flat(spot: Vector2) -> Vector3:
	return Vector3(spot.x, 0.0, spot.y)


## Fora de Anchorfoot, de Holdfast, das roças e dos lugares da beira da estrada, que só existem no
## andar das estradas.
static func is_free(site: CreatureRings.Site, clearing: WildsClearing) -> bool:
	if clearing == null or clearing.trails == null:
		return true

	return not (
		AnchorGround.is_kept(site.spot.x, site.spot.z, CreatureRings.GROUP_SPREAD * 3.0)
		or HoldfastGround.is_lived_in(site.spot.x, site.spot.z)
		or FarmBelts.is_kept(site.spot.x, site.spot.z, CreatureRings.GROUP_SPREAD * 4.0)
		or WaysidePlan.is_kept(site.spot.x, site.spot.z, CreatureRings.GROUP_SPREAD * 3.0)
	)
