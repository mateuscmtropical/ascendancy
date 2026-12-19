class_name CreatureRingSites
extends RefCounted
## Sorteia os lugares dos bandos em volta da vila: cada espécie no seu anel
## (CreatureRings.RING_BY_SPECIES), os rebanhos e os lugares extras da noite. O resto do andar é do
## CreatureWildSites.

const HERDS_PER_SPECIES: int = 4
## Lugares a mais só da noite: a roda ao redor da vila é a mesma da espécie. Sem bandido: o
## acampamento dele é fixo (três bandidos) e a noite não o muda.
const NIGHT_SITES_BY_SPECIES: Dictionary[Creature.Species, int] = {
	Creature.Species.SLIME: 3,
	Creature.Species.WOLF: 3,
	Creature.Species.GOBLIN_RAGGED: 3,
}
## Até onde se procura um lugar: a vila tem uns 100 m de meia largura.
const TOWN_HALF_SIDE: float = 105.0
const SPOT_TRIES: int = 60

var _random: RandomNumberGenerator
var _clearing: WildsClearing
var _is_water: Callable
var _sites: Array[CreatureRings.Site] = []


func _init(random: RandomNumberGenerator, clearing: WildsClearing, is_water: Callable) -> void:
	_random = random
	_clearing = clearing
	_is_water = is_water


## Cada espécie dá a volta inteira na vila (os bandos dela espalhados por igual no ângulo, cada
## espécie girada um pouco), fora da água. Antes o ângulo vinha da posição numa lista em ordem de
## espécie e cada uma ficava num lado só (o dono não achava os javalis saindo pelo outro lado).
func place(has_nights: bool) -> Array[CreatureRings.Site]:
	var species_order: int = 0

	for species in CreatureRings.SITES_BY_SPECIES:
		var count: int = CreatureRings.SITES_BY_SPECIES[species]
		var phase: float = TAU * species_order / (CreatureRings.SITES_BY_SPECIES.size() * count)

		_place_species(species, count, phase)
		species_order += 1

	if has_nights:
		_place_night_sites()

	for species in CreatureRings.HERD_RING_BY_SPECIES:
		_place_species(species, HERDS_PER_SPECIES, _random.randf() * TAU)

	_assign_leaders()

	return _sites


func _place_species(species: Creature.Species, count: int, phase: float) -> void:
	for index in count:
		_place_site(species, phase + TAU * index / count)


## Os lugares extras da noite, girados meia volta entre os bandos do dia da espécie.
func _place_night_sites() -> void:
	for species in NIGHT_SITES_BY_SPECIES:
		var count: int = NIGHT_SITES_BY_SPECIES[species]
		var first: int = _sites.size()

		_place_species(species, count, TAU * 0.5 / count)
		_mark_night_only(first)


func _mark_night_only(first: int) -> void:
	for index in range(first, _sites.size()):
		_sites[index].is_night_only = true


## Tenta SPOT_TRIES pontos em volta do ângulo da vez; o primeiro dentro do anel e em terra fica.
func _place_site(species: Creature.Species, base_angle: float) -> void:
	var ring: Vector2 = CreatureRings.RING_BY_SPECIES.get(
		species, CreatureRings.HERD_RING_BY_SPECIES.get(species)
	)

	for attempt in SPOT_TRIES:
		var angle: float = base_angle + _random.randf_range(-0.4, 0.4)
		var radius: float = TOWN_HALF_SIDE + _random.randf_range(ring.x, ring.y + 40.0)
		var spot: Vector3 = Vector3(sin(angle), 0.0, cos(angle)) * radius
		var distance: float = (
			_clearing.distance_to_footprint(spot.x, spot.z)
			if _clearing
			else radius - TOWN_HALF_SIDE
		)
		var is_dry: bool = not _is_water.is_valid() or not _is_water.call(spot.x, spot.z)

		if distance >= ring.x and distance <= ring.y and is_dry:
			_sites.append(CreatureRings.Site.new(species, spot))

			return


## Todo lugar de espécie com líder leva um forte, exceto o mais perto da vila (primeiro contato).
func _assign_leaders() -> void:
	var nearest_by_species: Dictionary[Creature.Species, CreatureRings.Site] = {}
	var nearest_distance: Dictionary[Creature.Species, float] = {}

	for site in _sites:
		var distance: float

		if not CreatureRings.LEADER_BY_SPECIES.has(site.species):
			continue

		distance = _distance_to_village(site.spot)

		if distance < nearest_distance.get(site.species, INF):
			nearest_distance[site.species] = distance
			nearest_by_species[site.species] = site

	for site in _sites:
		if (
			CreatureRings.LEADER_BY_SPECIES.has(site.species)
			and site != nearest_by_species.get(site.species)
		):
			site.has_leader = true


func _distance_to_village(spot: Vector3) -> float:
	if _clearing != null:
		return _clearing.distance_to_footprint(spot.x, spot.z)

	return Vector2(spot.x, spot.z).length()
