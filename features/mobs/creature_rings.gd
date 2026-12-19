class_name CreatureRings
extends Node3D
## Onde moram os bichos de luta do primeiro andar (o resto do mapa, CreatureWildSites): anéis em
## volta da vila, medidos da borda dela
## (WildsClearing.distance_to_footprint), do javali perto das lavouras ao goblin 2 no fim (bandos
## de slime além do mais perto levam um slime forte de líder; goblins comuns e bandidos ficam entre
## os lobos e os acampamentos de goblin 2). Cada lugar guarda um bando: nasce quando o jogador
## chega a WAKE_DISTANCE, some quando passa de SLEEP_DISTANCE e, morto inteiro, só volta
## RESPAWN_SECONDS depois, com o jogador a RESPAWN_MIN_DISTANCE ou mais. Nunca mais que MAX_ALIVE
## vivos: quem está mais perto do jogador tem a vez, e o bando mais longe dele cede o lugar.
##
## À noite há mais bicho (como o Valheim, que também engrossa os bandos ao anoitecer, e o Minecraft
## e o Terraria, onde a noite eleva o teto de monstros): os bandos nascem maiores, o teto de vivos
## sobe e acordam lugares extras que só existem de noite (NIGHT_SITES_BY_SPECIES). Tudo anda com
## night_amount(), que sobe e desce com o sol, então o anoitecer engrossa aos poucos. Nada nasce
## à vista: o bônus de noite só vale para bando que acorda a NIGHT_MIN_DISTANCE ou mais do jogador
## e os bandos extras amanhecem recolhidos longe dele (nunca somem na frente dele).


## Um lugar de bando: espécie, centro, se leva líder forte, quem está vivo e quando pode voltar.
class Site:
	var species: Creature.Species
	var spot: Vector3
	var has_leader: bool = false
	## Lugar extra que só acorda de noite.
	var is_night_only: bool = false
	var members: Array[Creature] = []
	var back_at_seconds: float = 0.0
	## Cercado da vila: os pontos em que nascem e a área de onde não saem.
	var pen: CreaturePen

	func _init(site_species: Creature.Species, site_spot: Vector3) -> void:
		species = site_species
		spot = site_spot


## Cada bicho nasce entre 70% e 130% do tamanho da espécie (pedido do dono: mais variedade).
const SIZE_SPREAD: float = 0.3
## Faixa de distância da borda da vila, em metros.
const RING_BY_SPECIES: Dictionary[Creature.Species, Vector2] = {
	Creature.Species.BOAR: Vector2(15.0, 90.0),
	Creature.Species.SLIME: Vector2(90.0, 190.0),
	Creature.Species.WOLF: Vector2(190.0, 300.0),
	Creature.Species.GOBLIN_RAGGED: Vector2(230.0, 320.0),
	Creature.Species.GOBLIN: Vector2(300.0, 400.0),
	Creature.Species.BANDIT: Vector2(240.0, 340.0),
}
const SITES_BY_SPECIES: Dictionary[Creature.Species, int] = {
	Creature.Species.BOAR: 34,
	Creature.Species.SLIME: 12,
	Creature.Species.WOLF: 4,
	Creature.Species.GOBLIN_RAGGED: 4,
	Creature.Species.GOBLIN: 3,
	Creature.Species.BANDIT: 3,
}
## Rebanhos em volta da vila, entre os bandos: faixa de distância da borda e quantos. Postos depois
## deles, não mudam o lugar de nenhum. Números do Claude, dono não escolheu.
const HERD_RING_BY_SPECIES: Dictionary[Creature.Species, Vector2] = {
	Creature.Species.COW: Vector2(40.0, 180.0),
	Creature.Species.HORSE: Vector2(80.0, 260.0),
	Creature.Species.PIG: Vector2(40.0, 200.0),
	Creature.Species.ZEBRA: Vector2(120.0, 300.0),
}
const HERDS_PER_SPECIES: int = 4
## Tamanho do bando (mínimo, máximo).
const GROUP_BY_SPECIES: Dictionary[Creature.Species, Vector2i] = {
	Creature.Species.BOAR: Vector2i(3, 4),
	Creature.Species.SLIME: Vector2i(4, 6),
	Creature.Species.SLIME_BRUTE: Vector2i(1, 1),
	Creature.Species.WOLF: Vector2i(3, 4),
	Creature.Species.GOBLIN_RAGGED: Vector2i(2, 3),
	Creature.Species.GOBLIN: Vector2i(4, 4),
	Creature.Species.BANDIT: Vector2i(3, 3),
	Creature.Species.COW: Vector2i(2, 4),
	Creature.Species.HORSE: Vector2i(2, 4),
	Creature.Species.PIG: Vector2i(2, 4),
	Creature.Species.ZEBRA: Vector2i(3, 5),
}
## Líder mais forte que acompanha os bandos da espécie, menos no local mais perto da vila.
const LEADER_BY_SPECIES: Dictionary[Creature.Species, Creature.Species] = {
	Creature.Species.SLIME: Creature.Species.SLIME_BRUTE,
}
## Lugares a mais só da noite: a roda ao redor da vila é a mesma da espécie. Sem bandido: o
## acampamento dele é fixo (três bandidos) e a noite não o muda.
const NIGHT_SITES_BY_SPECIES: Dictionary[Creature.Species, int] = {
	Creature.Species.SLIME: 3,
	Creature.Species.WOLF: 3,
	Creature.Species.GOBLIN_RAGGED: 3,
}
## Os lugares extras só acordam com a noite pelo menos assim fechada (0 dia, 1 noite).
const NIGHT_SITE_THRESHOLD: float = 0.5
## De noite o bando cresce até esta parte do tamanho máximo a mais (arredondada) e o teto de
## vivos sobe até este valor.
const NIGHT_GROUP_BONUS: float = 0.5
const NIGHT_MAX_ALIVE: int = 60
## Bando que acorda mais perto que isto do jogador nasce do tamanho do dia, e o extra da noite
## só recolhe longe dele.
const NIGHT_MIN_DISTANCE: float = 70.0
const ARCHERS_PER_CAMP: int = 2
const GROUP_SPREAD: float = 4.0
const WAKE_DISTANCE: float = 130.0
const SLEEP_DISTANCE: float = 150.0
const RESPAWN_SECONDS: float = 60.0
## Bando morto não volta na cara do jogador. Número do Claude, dono não escolheu.
const RESPAWN_MIN_DISTANCE: float = 60.0
## Lado (m) das casas em que os lugares ficam guardados: só se olham as do jogador e as vizinhas,
## não os ~12 mil do andar. Nunca menor que WAKE_DISTANCE.
const INDEX_CELL: float = 150.0
## Mais javali perto da vila e mais slime nas flores (pedido do dono, 07/12): o teto subiu junto.
## 19/12: os bichos de rebanho entraram na mesma conta (eram até 24 à parte). Número do Claude.
const MAX_ALIVE: int = 48
const CHECK_SECONDS: float = 0.5
## Até onde se procura um lugar: a vila tem uns 100 m de meia largura.
const TOWN_HALF_SIDE: float = 105.0
const SPOT_TRIES: int = 60

## (x, z) -> altura do chão (NAN fora do carregado) e se é água.
var ground: Callable
var is_water: Callable
var clearing: WildsClearing
var prey: Node3D
## Os cercados da vila (ponha antes de place_sites).
var pens: Array[CreaturePen] = []
## O relógio do céu: sem ele é sempre dia e não há lugares só da noite (ponha antes de place_sites).
var day_night: DayNightCycle

var _sites: Array[Site] = []
var _sites_by_cell: Dictionary[Vector2i, Array] = {}
## Os lugares com bando vivo.
var _awake: Array[Site] = []
## Quantos de _sites, do começo, são dos anéis da vila (o resto é do andar inteiro).
var _ring_site_count: int = 0
var _alive: int = 0
var _seconds: float = 0.0
var _seconds_to_check: float = 0.0


func _process(delta: float) -> void:
	_seconds += delta
	_seconds_to_check -= delta

	if _seconds_to_check > 0.0 or prey == null:
		return

	_seconds_to_check = CHECK_SECONDS

	for site: Site in _awake.duplicate():
		_retire_site(site)

	for site in _sites_near_prey():
		_wake_site(site)


## Sorteia os lugares de todos os bandos: cada espécie dá a volta inteira na vila (os bandos dela
## espalhados por igual no ângulo, cada espécie girada um pouco), fora da água. Antes o ângulo vinha
## da posição numa lista em ordem de espécie e cada uma ficava num lado só (o dono não achava os
## javalis saindo pelo outro lado).
func place_sites(world_seed: int) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var species_order: int = 0

	random.seed = world_seed
	_sites.clear()

	for species in SITES_BY_SPECIES:
		var count: int = SITES_BY_SPECIES[species]
		var phase: float = TAU * species_order / (SITES_BY_SPECIES.size() * count)

		_place_species(species, count, phase, random)
		species_order += 1

	if day_night != null:
		_place_night_sites(random)

	for species in HERD_RING_BY_SPECIES:
		_place_species(species, HERDS_PER_SPECIES, random.randf() * TAU, random)

	_assign_leaders()
	_ring_site_count = _sites.size()
	_sites.append_array(CreatureWildSites.place(FloorLayout.of_floor(1), random, _sites))
	_sites.append_array(pens.map(_site_of_pen))
	use_sites(_sites)


## Troca os lugares dos bandos por estes (os testes põem um só).
func use_sites(new_sites: Array[Site]) -> void:
	_sites = new_sites
	_sites_by_cell.clear()

	for site in _sites:
		_sites_by_cell.get_or_add(_cell_of(site.spot), []).append(site)


## Quanto é noite agora (0 dia claro, 1 noite fechada), do mesmo céu que o jogador vê.
func night_amount() -> float:
	if day_night == null:
		return 0.0

	return 1.0 - DayNightCycle.day_amount_for(SkyClock.sun_direction(day_night.time_of_day()).y)


## Quantos vivos cabem agora: o teto sobe com a noite.
func max_alive() -> int:
	return roundi(lerpf(MAX_ALIVE, NIGHT_MAX_ALIVE, night_amount()))


## O tamanho de um bando de species que acorda a distance do jogador, agora.
func group_size(species: Creature.Species, distance: float) -> int:
	var size_range: Vector2i = GROUP_BY_SPECIES[species]
	var size: int = randi_range(size_range.x, size_range.y)

	if distance < NIGHT_MIN_DISTANCE:
		return size

	return size + roundi(night_amount() * size_range.y * NIGHT_GROUP_BONUS)


func sites() -> Array[Site]:
	return _sites


## Só os bandos dos anéis em volta da vila (sem os do resto do andar, de CreatureWildSites).
func ring_sites() -> Array[Site]:
	return _sites.slice(0, _ring_site_count)


func alive_count() -> int:
	return _alive


func _site_of_pen(pen: CreaturePen) -> Site:
	var middle: Vector2 = pen.area.get_center()
	var site: Site = Site.new(pen.species, Vector3(middle.x, 0.0, middle.y))

	site.pen = pen

	return site


func _place_species(
	species: Creature.Species, count: int, phase: float, random: RandomNumberGenerator
) -> void:
	for index in count:
		_place_site(species, phase + TAU * index / count, random)


## Os lugares extras da noite, girados meia volta entre os bandos do dia da espécie.
func _place_night_sites(random: RandomNumberGenerator) -> void:
	for species in NIGHT_SITES_BY_SPECIES:
		var count: int = NIGHT_SITES_BY_SPECIES[species]
		var first: int = _sites.size()

		_place_species(species, count, TAU * 0.5 / count, random)
		_mark_night_only(first)


func _mark_night_only(first: int) -> void:
	for index in range(first, _sites.size()):
		_sites[index].is_night_only = true


## Tenta SPOT_TRIES pontos em volta do ângulo da vez; o primeiro dentro do anel e em terra fica.
func _place_site(
	species: Creature.Species, base_angle: float, random: RandomNumberGenerator
) -> void:
	var ring: Vector2 = RING_BY_SPECIES.get(species, HERD_RING_BY_SPECIES.get(species))

	for attempt in SPOT_TRIES:
		var angle: float = base_angle + random.randf_range(-0.4, 0.4)
		var radius: float = TOWN_HALF_SIDE + random.randf_range(ring.x, ring.y + 40.0)
		var spot: Vector3 = Vector3(sin(angle), 0.0, cos(angle)) * radius
		var distance: float = clearing.distance_to_footprint(spot.x, spot.z) if clearing else radius
		var is_dry: bool = not is_water.is_valid() or not is_water.call(spot.x, spot.z)

		if distance >= ring.x and distance <= ring.y and is_dry:
			_sites.append(Site.new(species, spot))

			return


## Todo lugar de espécie com líder leva um forte, exceto o mais perto da vila (primeiro contato).
func _assign_leaders() -> void:
	var nearest_by_species: Dictionary[Creature.Species, Site] = {}
	var nearest_distance: Dictionary[Creature.Species, float] = {}

	for site in _sites:
		var distance: float

		if not LEADER_BY_SPECIES.has(site.species):
			continue

		distance = _distance_to_village(site.spot)

		if distance < nearest_distance.get(site.species, INF):
			nearest_distance[site.species] = distance
			nearest_by_species[site.species] = site

	for site in _sites:
		if LEADER_BY_SPECIES.has(site.species) and site != nearest_by_species.get(site.species):
			site.has_leader = true


func _distance_to_village(spot: Vector3) -> float:
	if clearing != null:
		return clearing.distance_to_footprint(spot.x, spot.z)

	return Vector2(spot.x, spot.z).length()


static func _cell_of(spot: Vector3) -> Vector2i:
	return Vector2i(floori(spot.x / INDEX_CELL), floori(spot.z / INDEX_CELL))


func _distance_to_prey(site: Site) -> float:
	return Vector2(prey.global_position.x, prey.global_position.z).distance_to(
		Vector2(site.spot.x, site.spot.z)
	)


## Do jogador ao vivo mais perto do bando: quem o persegue longe de casa conta onde está.
func _distance_to_group(site: Site) -> float:
	var nearest: float = _distance_to_prey(site)

	for member in site.members:
		if is_instance_valid(member):
			nearest = minf(nearest, member.global_position.distance_to(prey.global_position))

	return nearest


## Os lugares da casa do jogador e das oito vizinhas, do mais perto para o mais longe dele.
func _sites_near_prey() -> Array[Site]:
	var center: Vector2i = _cell_of(prey.global_position)
	var found: Array[Site] = []

	for index in 9:
		@warning_ignore("integer_division")
		var cell: Vector2i = center + Vector2i(index % 3 - 1, index / 3 - 1)

		found.append_array(_sites_by_cell.get(cell, []))

	found.sort_custom(
		func(one: Site, other: Site) -> bool:
			return _distance_to_prey(one) < _distance_to_prey(other)
	)

	return found


func _retire_site(site: Site) -> void:
	var distance: float = _distance_to_group(site)

	if distance > SLEEP_DISTANCE or _is_dawn_retreat(site, distance):
		_send_away(site)


func _wake_site(site: Site) -> void:
	var distance: float = _distance_to_prey(site)
	var is_asleep: bool = site.is_night_only and night_amount() < NIGHT_SITE_THRESHOLD
	var nearest: float = 0.0

	if not site.members.is_empty() or distance > WAKE_DISTANCE or is_asleep:
		return

	if site.is_night_only:
		nearest = NIGHT_MIN_DISTANCE
	elif site.back_at_seconds > 0.0:
		nearest = RESPAWN_MIN_DISTANCE

	if distance >= nearest and _seconds >= site.back_at_seconds:
		_spawn_group(site, distance)


## Abre vaga para size bichos a distance do jogador: recolhem os bandos mais longes que isso, fora
## da vista de perto (NIGHT_MIN_DISTANCE). false se nem assim cabem.
func _make_room(size: int, distance: float) -> bool:
	var farther: Array[Site] = _awake.filter(
		func(site: Site) -> bool:
			return _distance_to_group(site) > maxf(distance, NIGHT_MIN_DISTANCE)
	)

	farther.sort_custom(
		func(one: Site, other: Site) -> bool:
			return _distance_to_group(one) > _distance_to_group(other)
	)

	for site in farther:
		if _alive + size <= max_alive():
			break

		_send_away(site)

	return _alive + size <= max_alive()


## Amanheceu: o bando extra da noite recolhe, mas só longe do jogador (nunca some à vista dele).
func _is_dawn_retreat(site: Site, distance: float) -> bool:
	var is_day: bool = night_amount() < NIGHT_SITE_THRESHOLD

	return site.is_night_only and is_day and distance >= NIGHT_MIN_DISTANCE


func _spawn_group(site: Site, distance: float) -> void:
	var size: int = (
		group_size(site.species, distance) if site.pen == null else site.pen.spots.size()
	)
	var height: float = ground.call(site.spot.x, site.spot.z) if ground.is_valid() else 0.0

	if is_nan(height):
		return

	# Os lugares longe da vila foram sorteados sem terreno carregado: caiu na água, fica vazio.
	if is_water.is_valid() and is_water.call(site.spot.x, site.spot.z):
		site.back_at_seconds = INF

		return

	if not _make_room(size, distance):
		return

	_awake.append(site)

	for index in size:
		site.members.append(_spawn_one(site, index, height))

	for member in site.members:
		member.group = site.members


func _spawn_one(site: Site, index: int, height: float) -> Creature:
	var creature: Creature = Creature.new()
	var is_leader: bool = site.has_leader and index == 0
	var member_species: Creature.Species = (
		LEADER_BY_SPECIES[site.species] if is_leader else site.species
	)
	var offset: Vector3 = (
		Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * GROUP_SPREAD
	)

	creature.species = member_species
	creature.size = randf_range(1.0 - SIZE_SPREAD, 1.0 + SIZE_SPREAD)
	creature.is_archer = member_species == Creature.Species.GOBLIN and index < ARCHERS_PER_CAMP
	creature.ground = ground
	creature.is_water = is_water
	creature.prey = prey
	creature.position = Vector3(site.spot.x, height, site.spot.z) + offset
	creature.rotation.y = randf() * TAU

	if site.pen != null:
		var place: Vector2 = site.pen.spots[index]

		creature.pen = site.pen.area
		creature.position = Vector3(place.x, height, place.y)

	creature.died.connect(_on_died.bind(site))
	add_child(creature)
	_alive += 1

	return creature


## O jogador foi longe: o bando some sem morrer (volta igual quando ele chegar de novo).
func _send_away(site: Site) -> void:
	for member in site.members:
		if is_instance_valid(member) and not member.vitals.is_dead():
			_alive -= 1
			member.queue_free()

	site.members.clear()
	_awake.erase(site)


func _on_died(creature: Creature, site: Site) -> void:
	_alive -= 1
	site.members.erase(creature)

	if site.members.is_empty():
		site.back_at_seconds = _seconds + RESPAWN_SECONDS
		_awake.erase(site)
