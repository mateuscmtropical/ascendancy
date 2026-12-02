extends GutTest
## Testes de regressão para otimizações da explosão (overdraw de transparência, nós ocultos após o
## fim da animação, sombras desligadas em partículas de fogo e a luz do cogumelo em degraus).

const EXPLOSION_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")


func test_explosion_charge_glow_hides_on_blast() -> void:
	var effect: ExplosionEffect = EXPLOSION_SCENE.instantiate()

	add_child_autofree(effect)
	effect.play_charge(1.0)
	effect.play_blast(0.0)

	assert_false(effect._charge_glow.visible, "luz da carga deve sumir ao disparar")


func test_explosion_flash_hides_after_fade() -> void:
	var effect: ExplosionEffect = EXPLOSION_SCENE.instantiate()

	add_child_autofree(effect)
	effect.play_blast(0.0)

	assert_true(effect._flash.visible, "clarão começa aceso no estouro")

	await wait_seconds(ExplosionEffect.WEAK_FLASH_SECONDS + 0.15)

	assert_false(effect._flash.visible, "quad do clarão deve sumir depois do fade")


func test_mushroom_cloud_hides_cap_and_condensation_until_delay() -> void:
	var cloud: MushroomCloud = MushroomCloud.new()

	add_child_autofree(cloud)
	cloud.play(1.0)

	assert_false(cloud._body.visible, "corpo fica oculto antes do atraso")
	assert_false(cloud._cap_puffs.visible, "chapéu fica oculto antes do atraso")
	assert_false(cloud._condensation.visible, "anel de condensação aguarda o atraso")


func test_mushroom_cloud_hides_expired_parts_and_fire_light() -> void:
	var cloud: MushroomCloud = MushroomCloud.new()
	var tween: Tween

	add_child_autofree(cloud)
	cloud.show()
	cloud._radius = MushroomCloud.WEAK_FIREBALL_RADIUS
	tween = cloud.create_tween().set_parallel(true)
	cloud._flash(tween, 0.0, 0.02)
	cloud._shoot_pillar(tween, 0.04)
	cloud._open_ring(tween, cloud._shock, 0.0, MushroomCloud.SHOCK_REACH, 0.08, 0.0)
	cloud._open_ring(
		tween,
		cloud._condensation,
		MushroomCloud.CONDENSATION_HEIGHT,
		MushroomCloud.CONDENSATION_REACH,
		0.08,
		0.03
	)

	await wait_seconds(0.45)

	assert_false(cloud._fire_light.visible, "luz de fogo apaga ao fim do fade")
	assert_false(cloud._pillar.visible, "pilar oculta depois do fade")
	assert_false(cloud._shock.visible, "onda de choque oculta depois do fade")
	assert_false(cloud._condensation.visible, "anel de condensação oculta depois do fade")


func test_fire_grid_and_tree_fire_particles_disable_shadows() -> void:
	var ground: BlastGround = BlastGround.new()
	var fire: FireGrid = FireGrid.new()
	var tree_host: Node3D = Node3D.new()
	var tree_fire: WildsTreeFire
	var grid_particles: Array[Node]
	var tree_particles: Array[Node]

	ground.size = 16.0
	ground.vertices_per_meter = 2
	ground.has_grass = false
	fire.ground = ground
	fire.random_seed = 7
	add_child_autofree(ground)
	add_child_autofree(fire)
	fire.ignite(Vector3.ZERO, 4.0)
	grid_particles = fire.find_children("*", "GPUParticles3D", true, false)

	assert_gt(grid_particles.size(), 0)

	for node: Node in grid_particles:
		assert_eq(
			(node as GPUParticles3D).cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"partículas do FireGrid não devem lançar sombra"
		)

	add_child_autofree(tree_host)
	tree_fire = WildsTreeFire.light(tree_host, Vector3.ZERO, 6.0, 5.0)
	tree_particles = tree_fire.find_children("*", "GPUParticles3D", true, false)

	assert_eq(tree_particles.size(), 3)

	for node: Node in tree_particles:
		assert_eq(
			(node as GPUParticles3D).cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"partículas de árvore em chamas não devem lançar sombra"
		)


func test_the_light_that_reaches_the_whole_world_climbs_in_steps() -> void:
	var cloud: MushroomCloud = MushroomCloud.new()
	var heights: Dictionary[float, bool] = {}

	add_child_autofree(cloud)
	cloud.play(1.0)
	cloud.set_process(false)

	for frame in 600:
		cloud._growth = frame / 600.0
		cloud._process(1.0 / 60.0)
		heights[cloud._fire_light.position.y] = true

	assert_between(heights.size(), 2, 40, "the light follows the fire without moving every frame")
