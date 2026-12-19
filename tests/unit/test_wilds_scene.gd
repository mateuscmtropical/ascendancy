extends GutTest
## A cena jogável do mundo gerado (features/wilds/wilds.tscn): o jogador nasce e fica no chão.

const WILDS_SCENE: PackedScene = preload("res://features/wilds/wilds.tscn")
const LANDING_FRAMES: int = 90
const FEET_TOLERANCE: float = 0.25


func test_player_lands_on_the_generated_ground_and_stays() -> void:
	var wilds: Wilds = add_child_autoqfree(WILDS_SCENE.instantiate())
	var player: PlayerController = wilds.get_node("Player")
	var ground: float

	await wait_physics_frames(LANDING_FRAMES)

	ground = wilds.streamer.height_at(player.global_position.x, player.global_position.z)

	assert_true(player.is_on_floor(), "o jogador está pisando no chão gerado")
	assert_almost_eq(player.global_position.y, ground, FEET_TOLERANCE)


## Sem a vila os anéis contavam a distância do centro, não da borda dela, e quase ninguém nascia.
func test_every_species_has_its_ring_here_too() -> void:
	var wilds: Wilds = add_child_autoqfree(WILDS_SCENE.instantiate())
	var found: Array = wilds.get_node("OpenWorld/Creatures").ring_sites().map(
		func(site: CreatureRings.Site) -> Creature.Species: return site.species
	)

	for species in CreatureRings.SITES_BY_SPECIES:
		assert_has(found, species, Creature.Species.keys()[species])
