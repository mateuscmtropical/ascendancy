class_name CreatureWildSites
extends RefCounted
## Os bandos do resto do andar (pedido do dono, 08/12: bicho no mapa todo, no campo e nas montanhas,
## e bandido em menos quantidade, mas espalhado): uma grade de CELL metros cobre o mundo limitado
## (WildsTerrain.WORLD_HALF_SIZE, sem a cordilheira da borda); cada casa tem um bando com chance
## SITE_CHANCE, num ponto sorteado dentro dela. A espécie sai da faixa de distância da vila: perto,
## javali e slime; longe, lobo e goblin. Fora as casas perto da vila (os anéis do CreatureRings
## cuidam dela) e as dentro de cidade e posto (FloorLayout). Os focos de bandido do plano ganham
## bandos de bandido fixos, e o posto tomado vira um acampamento deles. Água só se confere na hora
## de nascer (o terreno longe ainda não carregou).

const CELL: float = 240.0
const SITE_CHANCE: float = 0.75
## Até aqui da vila (centro) quem manda são os anéis do CreatureRings.
const RINGS_REACH: float = 560.0
## Peso de cada espécie por faixa de distância da vila (vale a primeira faixa que cabe).
const WEIGHTS_BY_REACH: Array = [
	[1500.0, {"BOAR": 3.0, "SLIME": 3.0, "WOLF": 2.0, "GOBLIN_RAGGED": 2.0, "BANDIT": 0.5}],
	[
		3000.0,
		{"BOAR": 1.0, "SLIME": 2.0, "WOLF": 3.0, "GOBLIN_RAGGED": 2.0, "GOBLIN": 2.0, "BANDIT": 0.6}
	],
	[INF, {"SLIME": 2.0, "WOLF": 3.0, "GOBLIN_RAGGED": 1.0, "GOBLIN": 3.0, "BANDIT": 0.7}],
]
## Bandos de bandido em cada foco do plano (pelo raio dele) e no posto tomado.
const BANDIT_GROUPS_PER_100M: float = 1.5
const TAKEN_POST_GROUPS: int = 4
const BRUTE_REACH: float = 3000.0


## Os lugares de bando do andar inteiro, menos perto da vila.
static func place(layout: FloorLayout, random: RandomNumberGenerator) -> Array[CreatureRings.Site]:
	var found: Array[CreatureRings.Site] = []
	var limit: float = WildsTerrain.WORLD_HALF_SIZE - WildsTerrain.EDGE_KEEP_OUT
	var side: int = int(limit * 2.0 / CELL)

	for cell in side * side:
		var corner: Vector2 = Vector2(cell % side, cell / side) * CELL - Vector2(limit, limit)
		var spot: Vector2 = corner + Vector2(random.randf(), random.randf()) * CELL
		var roll: float = random.randf()

		if roll < SITE_CHANCE and spot.length() > RINGS_REACH and not layout.is_settled_at(spot):
			found.append(_wild_site(spot, random))

	_place_bandits(layout, random, found)

	return found


## Espécie sorteada pelos pesos da faixa de distância da vila em que spot cai.
static func species_at(spot: Vector2, random: RandomNumberGenerator) -> Creature.Species:
	var weights: Dictionary = _weights_at(spot.length())
	var total: float = weights.values().reduce(
		func(sum: float, w: float) -> float: return sum + w, 0.0
	)
	var pick: float = random.randf() * total

	for name: String in weights:
		pick -= weights[name]

		if pick <= 0.0:
			return Creature.Species[name]

	return Creature.Species.WOLF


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


## Longe da vila (BRUTE_REACH) o bando de slime leva o slime grande; perto, só os anéis o têm.
static func _wild_site(spot: Vector2, random: RandomNumberGenerator) -> CreatureRings.Site:
	var site: CreatureRings.Site = CreatureRings.Site.new(species_at(spot, random), _flat(spot))

	site.has_leader = site.species == Creature.Species.SLIME and spot.length() > BRUTE_REACH

	return site


static func _flat(spot: Vector2) -> Vector3:
	return Vector3(spot.x, 0.0, spot.y)
