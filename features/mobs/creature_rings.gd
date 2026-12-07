class_name CreatureRings
extends Node3D
## Onde moram os bichos de luta do primeiro andar: anéis em volta da vila, medidos da borda dela
## (WildsClearing.distance_to_footprint), do javali perto das lavouras ao goblin 2 no fim (bandos
## de slime além do mais perto levam um slime forte de líder; goblins comuns e bandidos ficam entre
## os lobos e os acampamentos de goblin 2). Cada lugar guarda um bando: nasce quando o jogador
## chega a WAKE_DISTANCE, some quando passa de SLEEP_DISTANCE e, morto inteiro, só volta
## RESPAWN_SECONDS depois. Nunca mais que MAX_ALIVE vivos.


## Um lugar de bando: espécie, centro, se leva líder forte, quem está vivo e quando pode voltar.
class Site:
	var species: Creature.Species
	var spot: Vector3
	var has_leader: bool = false
	var members: Array[Creature] = []
	var back_at_seconds: float = 0.0

	func _init(site_species: Creature.Species, site_spot: Vector3) -> void:
		species = site_species
		spot = site_spot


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
	Creature.Species.BOAR: 20,
	Creature.Species.SLIME: 6,
	Creature.Species.WOLF: 4,
	Creature.Species.GOBLIN_RAGGED: 4,
	Creature.Species.GOBLIN: 3,
	Creature.Species.BANDIT: 3,
}
## Tamanho do bando (mínimo, máximo).
const GROUP_BY_SPECIES: Dictionary[Creature.Species, Vector2i] = {
	Creature.Species.BOAR: Vector2i(2, 3),
	Creature.Species.SLIME: Vector2i(3, 5),
	Creature.Species.SLIME_BRUTE: Vector2i(1, 1),
	Creature.Species.WOLF: Vector2i(3, 4),
	Creature.Species.GOBLIN_RAGGED: Vector2i(2, 3),
	Creature.Species.GOBLIN: Vector2i(4, 4),
	Creature.Species.BANDIT: Vector2i(3, 3),
}
## Líder mais forte que acompanha os bandos da espécie, menos no local mais perto da vila.
const LEADER_BY_SPECIES: Dictionary[Creature.Species, Creature.Species] = {
	Creature.Species.SLIME: Creature.Species.SLIME_BRUTE,
}
const ARCHERS_PER_CAMP: int = 2
const GROUP_SPREAD: float = 4.0
const WAKE_DISTANCE: float = 130.0
const SLEEP_DISTANCE: float = 180.0
const RESPAWN_SECONDS: float = 90.0
const MAX_ALIVE: int = 24
const CHECK_SECONDS: float = 0.5
## Até onde se procura um lugar: a vila tem uns 100 m de meia largura.
const TOWN_HALF_SIDE: float = 105.0
const SPOT_TRIES: int = 60

## (x, z) -> altura do chão (NAN fora do carregado) e se é água.
var ground: Callable
var is_water: Callable
var clearing: WildsClearing
var prey: Node3D

var _sites: Array[Site] = []
var _alive: int = 0
var _seconds: float = 0.0
var _seconds_to_check: float = 0.0


func _process(delta: float) -> void:
	_seconds += delta
	_seconds_to_check -= delta

	if _seconds_to_check > 0.0 or prey == null:
		return

	_seconds_to_check = CHECK_SECONDS

	for site in _sites:
		_update_site(site)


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

	_assign_leaders()


func sites() -> Array[Site]:
	return _sites


func alive_count() -> int:
	return _alive


func _place_species(
	species: Creature.Species, count: int, phase: float, random: RandomNumberGenerator
) -> void:
	for index in count:
		_place_site(species, phase + TAU * index / count, random)


## Tenta SPOT_TRIES pontos em volta do ângulo da vez; o primeiro dentro do anel e em terra fica.
func _place_site(
	species: Creature.Species, base_angle: float, random: RandomNumberGenerator
) -> void:
	var ring: Vector2 = RING_BY_SPECIES[species]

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


func _update_site(site: Site) -> void:
	var distance: float = Vector2(prey.global_position.x, prey.global_position.z).distance_to(
		Vector2(site.spot.x, site.spot.z)
	)
	var is_empty: bool = site.members.is_empty()

	if not is_empty and distance > SLEEP_DISTANCE:
		_send_away(site)

		return

	if is_empty and distance <= WAKE_DISTANCE and _seconds >= site.back_at_seconds:
		_spawn_group(site)


func _spawn_group(site: Site) -> void:
	var size_range: Vector2i = GROUP_BY_SPECIES[site.species]
	var size: int = randi_range(size_range.x, size_range.y)
	var height: float = ground.call(site.spot.x, site.spot.z) if ground.is_valid() else 0.0

	if is_nan(height) or _alive + size > MAX_ALIVE:
		return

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
	creature.is_archer = member_species == Creature.Species.GOBLIN and index < ARCHERS_PER_CAMP
	creature.ground = ground
	creature.is_water = is_water
	creature.prey = prey
	creature.position = Vector3(site.spot.x, height, site.spot.z) + offset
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


func _on_died(creature: Creature, site: Site) -> void:
	_alive -= 1
	site.members.erase(creature)

	if site.members.is_empty():
		site.back_at_seconds = _seconds + RESPAWN_SECONDS
