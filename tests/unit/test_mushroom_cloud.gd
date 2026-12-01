extends GutTest

const FULL: float = 1.0
const WEAK: float = 0.0
## Teto de novelos de uma detonação inteira (quads transparentes, o que pesa): poucos quads grandes,
## não centenas de novelos. As pedras arremessadas são malhas opacas e têm teto próprio.
const PARTICLE_BUDGET: int = 120
const DEBRIS_BUDGET: int = 120
## Em quantos instantes de uma volta o rolar do chapéu é conferido.
const ROLL_SAMPLES: int = 8


## A carga cheia cai a 60 m (ExplosionSpell.FULL_CAST_DISTANCE): a bola de fogo enche a tela da
## câmera de trás do ombro e o chapéu sai pelo topo dela, sem a bola chegar em quem conjura.
func test_a_full_charge_fills_the_view_from_up_close() -> void:
	assert_almost_eq(MushroomCloud.fireball_radius_for(FULL), 45.0, 3.0)
	assert_between(MushroomCloud.cap_height_for(FULL), 200.0, 300.0)
	assert_gt(MushroomCloud.cap_width_for(FULL), 120.0)
	assert_gte(MushroomCloud.dust_reach_for(FULL), 200.0)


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


## Com o alvo perto a bola de fogo encolheu para caber na frente de quem conjura, mas segue maior
## que o raio de jogo (cratera, fogo, fuligem), que não mudou.
func test_the_closer_fireball_still_covers_the_gameplay_radius() -> void:
	var visual: float = MushroomCloud.fireball_radius_for(FULL)
	var gameplay: float = ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY)

	assert_gt(visual, gameplay * 1.25, "the fireball swallows the crater")
	assert_eq(gameplay, ExplosionEffect.STRONG_RADIUS)


func test_one_detonation_stays_inside_the_particle_budget() -> void:
	var cloud: MushroomCloud = MushroomCloud.new()
	var particle_count: int = 0

	add_child_autofree(cloud)
	cloud.play(FULL)

	# O rastro das pedras (novelos pequenos) tem teto próprio: BlastDebris.TRAIL_BUDGET.
	for emitter: GPUParticles3D in cloud.find_children("*", "GPUParticles3D", true, false):
		var is_big_puff: bool = (
			emitter.draw_pass_1 is QuadMesh and not emitter.get_parent() is BlastDebris
		)

		particle_count += emitter.amount if is_big_puff else 0

	assert_true(cloud.visible)
	assert_between(particle_count + CapPuffLayout.PUFFS, 1, PARTICLE_BUDGET)
	assert_between(BlastDebris.CHUNKS, 1, DEBRIS_BUDGET)


func test_the_body_of_the_cloud_stands_on_the_ground_and_reaches_the_cap_height() -> void:
	var cloud: MushroomCloud = MushroomCloud.new()
	var body: MeshInstance3D

	add_child_autofree(cloud)
	cloud.play(FULL)
	cloud._process(0.0)
	body = cloud._body

	assert_almost_eq(body.position.y - body.scale.y * 0.5, 0.0, 0.01)
	assert_almost_eq(
		body.scale.y * MushroomCloud.BODY_TOP_SHARE.y, MushroomCloud.cap_height_for(FULL), 0.01
	)
	assert_gte(body.scale.x, body.scale.y, "the body only ever widens")


func test_the_cap_is_one_small_fixed_table_of_puffs() -> void:
	var placements: PackedColorArray = CapPuffLayout.placements()

	assert_eq(placements.size(), CapPuffLayout.PUFFS)
	assert_between(placements.size(), 1, PARTICLE_BUDGET)
	assert_eq(placements, CapPuffLayout.placements(), "same layout every time")
	assert_eq(CapPuffLayout.custom_data(), CapPuffLayout.custom_data())


func test_cap_puffs_roll_inside_the_width_of_the_cap() -> void:
	var placements: PackedColorArray = CapPuffLayout.placements()
	var custom_data: PackedColorArray = CapPuffLayout.custom_data()
	var farthest: float = 0.0
	var highest_ring_puff: float = 0.0

	for step in CapPuffLayout.RING_PUFFS * ROLL_SAMPLES:
		var index: int = step % CapPuffLayout.RING_PUFFS
		var roll: float = float(step / CapPuffLayout.RING_PUFFS) / ROLL_SAMPLES
		var center: Vector3 = CapPuffLayout.center_of(placements[index], custom_data[index], roll)

		farthest = maxf(farthest, Vector2(center.x, center.z).length())
		highest_ring_puff = maxf(highest_ring_puff, center.y)

	assert_almost_eq(farthest, CapPuffLayout.RING_RADIUS + CapPuffLayout.TUBE_RADIUS, 0.01)
	assert_lt(farthest, 0.5, "the roll stays inside half a cap width from the axis")
	assert_almost_eq(highest_ring_puff, CapPuffLayout.TUBE_RADIUS, 0.01)


func test_the_dome_of_the_cap_does_not_roll() -> void:
	var dome_index: int = CapPuffLayout.RING_PUFFS
	var placement: Color = CapPuffLayout.placements()[dome_index]
	var custom: Color = CapPuffLayout.custom_data()[dome_index]
	var still: Vector3 = CapPuffLayout.center_of(placement, custom, 0.0)
	var rolled: Vector3 = CapPuffLayout.center_of(placement, custom, 0.4)

	assert_eq(still, rolled)
	assert_gt(still.y, 0.0, "the dome closes the top of the ring")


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
