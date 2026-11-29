extends GutTest

const FULL: float = 1.0
const WEAK: float = 0.0
## Teto de partículas de uma detonação inteira: poucos quads grandes, não centenas de novelos.
const PARTICLE_BUDGET: int = 120


func test_a_full_charge_is_the_size_of_a_real_detonation() -> void:
	assert_almost_eq(MushroomCloud.fireball_radius_for(FULL), 60.0, 5.0)
	assert_between(MushroomCloud.cap_height_for(FULL), 250.0, 400.0)
	assert_gt(MushroomCloud.cap_width_for(FULL), 150.0)
	assert_gte(MushroomCloud.dust_reach_for(FULL), 300.0)


func test_a_weak_charge_is_much_smaller() -> void:
	var weak: float = MushroomCloud.cap_height_for(WEAK)
	var half: float = MushroomCloud.cap_height_for(0.5)
	var full: float = MushroomCloud.cap_height_for(FULL)

	assert_lt(weak, full / 5.0)
	assert_between(half, weak, full)
	assert_eq(MushroomCloud.fireball_radius_for(-1.0), MushroomCloud.fireball_radius_for(WEAK))
	assert_eq(MushroomCloud.fireball_radius_for(2.0), MushroomCloud.fireball_radius_for(FULL))


func test_the_cloud_lasts_long_but_not_forever() -> void:
	assert_between(MushroomCloud.lifetime_for(FULL), 20.0, 30.0)
	assert_lt(MushroomCloud.lifetime_for(WEAK), MushroomCloud.lifetime_for(FULL))
	assert_gt(MushroomCloud.lifetime_for(WEAK), 5.0)


func test_the_visual_grows_without_touching_the_damage() -> void:
	var visual: float = MushroomCloud.fireball_radius_for(FULL)
	var gameplay: float = ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY)

	assert_gt(visual, gameplay * 2.0, "the cloud dwarfs the crater")
	assert_eq(gameplay, ExplosionEffect.STRONG_RADIUS)


func test_one_detonation_stays_inside_the_particle_budget() -> void:
	var cloud: MushroomCloud = MushroomCloud.new()
	var particle_count: int = 0

	add_child_autofree(cloud)
	cloud.play(FULL)

	for emitter: GPUParticles3D in cloud.find_children("*", "GPUParticles3D", true, false):
		particle_count += emitter.amount

	assert_true(cloud.visible)
	assert_between(particle_count, 1, PARTICLE_BUDGET)


func test_the_effect_removes_itself_when_the_cloud_is_gone() -> void:
	var effect: ExplosionEffect = (
		preload("res://features/destruction/explosion_effect.tscn").instantiate()
	)
	var lifetime: float = MushroomCloud.lifetime_for(WEAK)

	add_child(effect)
	Engine.time_scale = 20.0
	effect.play_blast(ExplosionSpell.MIN_ENERGY)
	await wait_seconds(lifetime * 0.5)

	assert_true(is_instance_valid(effect), "still up while the cloud lingers")

	await wait_seconds(lifetime * 0.7)
	Engine.time_scale = 1.0

	assert_false(is_instance_valid(effect))
