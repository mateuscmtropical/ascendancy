extends GutTest

const EFFECT_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")
const FULL: float = 1.0
const WEAK: float = 0.0
## Teto de novelos de uma detonação inteira (quads transparentes, o que pesa): poucos quads grandes,
## não centenas de novelos. As pedras arremessadas são malhas opacas e têm teto próprio.
const PARTICLE_BUDGET: int = 120
const DEBRIS_BUDGET: int = 120
## Em quantos instantes de uma volta o rolar do chapéu é conferido.
const ROLL_SAMPLES: int = 8
const FLIPBOOKS: Array[String] = ["fireball", "mushroom", "smoke"]
const FLIPBOOK_PATH: String = "res://art/vfx/flipbooks/%s.png"
const FLIPBOOK_GRID: int = 8
## Pontos conferidos por lado de cada quadro do atlas e o ALPHA_FLOOR do shader.
const SAMPLES_PER_SIDE: int = 64
const EMPTY_ALPHA: float = 0.04


## A carga cheia cai a 200 m (ExplosionSpell.MAX_CAST_DISTANCE): a bola de fogo enche a tela da
## câmera de trás do ombro e o chapéu sai pelo topo dela, sem a bola chegar em quem conjura.
func test_a_full_charge_fills_the_view_from_up_close() -> void:
	assert_almost_eq(MushroomCloud.fireball_radius_for(FULL), 155.0, 5.0)
	assert_between(MushroomCloud.cap_height_for(FULL), 750.0, 950.0)
	assert_gt(MushroomCloud.cap_width_for(FULL), 450.0)
	assert_gt(MushroomCloud.smoke_reach_for(FULL), MushroomCloud.fireball_radius_for(FULL) * 0.8)


## No primeiro segundo depois do quadro de impacto a bola de fogo é uma bola inteira (~40% da
## largura da tela da câmera do ombro, como na referência), e incha até o tamanho cheio.
func test_the_fireball_is_born_smaller_and_swells_but_stays_in_view() -> void:
	var pace: float = MushroomCloud.pace_for(FULL)
	var end_share: float = MushroomCloud.FIREBALL_END_SHARE

	assert_almost_eq(MushroomCloud.fireball_share_at(0.0, pace), 0.3, 0.01, "born at 30%")
	assert_between(MushroomCloud.fireball_share_at(0.9, pace), 0.33, 0.45, "a whole ball at +0.9 s")
	assert_gt(MushroomCloud.fireball_share_at(2.5, pace), 0.38, "still swelling")
	assert_almost_eq(
		MushroomCloud.fireball_share_at(MushroomCloud.FIREBALL_GROW_SECONDS * pace, pace),
		end_share,
		0.001
	)
	assert_eq(MushroomCloud.fireball_share_at(10.0, pace), end_share, "stays at its full size")
	assert_lte(end_share, 0.5, "small enough to stay whole on the shoulder camera at 200 m")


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


## A bola de fogo cabe na frente de quem conjura e segue maior que o raio de jogo.
func test_the_closer_fireball_still_covers_the_gameplay_radius() -> void:
	var visual: float = MushroomCloud.fireball_radius_for(FULL)
	var gameplay: float = ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY)

	assert_gt(visual, gameplay, "the fireball swallows the crater")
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


## A poeira virou bolas de fumaça desenhadas, poucas e separadas (não mais uma faixa contínua no
## horizonte), opacas e com teto próprio.
func test_the_base_smoke_is_a_few_separate_balls() -> void:
	var layout: PackedColorArray = SmokeBalls.layout_table()
	var settled: float = SmokeBalls.BASE_FROM_SECONDS + SmokeBalls.ROLL_SECONDS
	var crowded_pairs: int = 0

	assert_between(SmokeBalls.BASE_BALLS, 8, 16)
	assert_eq(layout.size(), SmokeBalls.BALLS)

	for index in SmokeBalls.BASE_BALLS:
		var next: int = (index + 1) % SmokeBalls.BASE_BALLS
		var here: Vector3 = SmokeBalls.base_center_of(layout[index], settled)
		var there: Vector3 = SmokeBalls.base_center_of(layout[next], settled)
		var sizes: float = layout[index].b + layout[next].b

		crowded_pairs += int(here.distance_to(there) < sizes * 0.5)

	assert_eq(crowded_pairs, 0, "neighbours overlap a little at most: they read as separate balls")


## A fumaça do pé fica dos lados e atrás: nenhuma bola nasce na fatia virada para a câmera (o
## +X local, que play() gira para a câmera), e a bola de fogo fica inteira à vista.
func test_no_base_smoke_ball_sits_between_the_camera_and_the_fireball() -> void:
	var layout: PackedColorArray = SmokeBalls.layout_table()
	var settled: float = SmokeBalls.BASE_FROM_SECONDS + SmokeBalls.ROLL_SECONDS

	for index in SmokeBalls.BASE_BALLS:
		var center: Vector3 = SmokeBalls.base_center_of(layout[index], settled)
		var turns: float = fposmod(atan2(center.z, center.x) / TAU, 1.0)
		var from_camera: float = minf(turns, 1.0 - turns)

		assert_gte(
			from_camera, SmokeBalls.VIEW_GAP * 0.5 - 0.001, "ball %d is off to the side" % index
		)


## No fim as bolas encolhem até sumir (sem furos que mostram o céu claro em manchas).
func test_the_smoke_shrinks_away_at_the_end() -> void:
	var row: Color = SmokeBalls.layout_table()[0]
	var middle: float = SmokeBalls.DISSOLVE_FROM_SECONDS + SmokeBalls.DISSOLVE_SECONDS * 0.5
	var settled: float = SmokeBalls.DISSOLVE_FROM_SECONDS

	assert_lt(SmokeBalls.base_size_of(row, middle), SmokeBalls.base_size_of(row, settled))
	assert_almost_eq(SmokeBalls.base_size_of(row, MushroomCloud.CLOUD_SECONDS), 0.0, 0.0001)
	assert_almost_eq(SmokeBalls.column_size_of(0, MushroomCloud.CLOUD_SECONDS), 0.0, 0.0001)


func test_the_base_smoke_rolls_out_but_stays_inside_the_fireball() -> void:
	var layout: PackedColorArray = SmokeBalls.layout_table()
	var settled: float = SmokeBalls.BASE_FROM_SECONDS + SmokeBalls.ROLL_SECONDS

	for index in SmokeBalls.BASE_BALLS:
		var start: Vector3 = SmokeBalls.base_center_of(layout[index], SmokeBalls.BASE_FROM_SECONDS)
		var end: Vector3 = SmokeBalls.base_center_of(layout[index], settled)
		var flat_end: float = Vector2(end.x, end.z).length()

		assert_gt(flat_end, Vector2(start.x, start.z).length(), "rolls outward")
		assert_gte(end.y, start.y, "and a little up")
		assert_lte(flat_end + layout[index].b, SmokeBalls.MAX_EXTENT)

	assert_lt(
		MushroomCloud.smoke_reach_for(FULL),
		ExplosionSpell.MAX_CAST_DISTANCE - ExplosionSpell.GRASS_FIRE_CLEARANCE,
		"never rolls over the caster"
	)


func test_the_dark_column_stands_under_the_cap_while_it_rises() -> void:
	var layout: PackedColorArray = SmokeBalls.layout_table()
	var radius: float = MushroomCloud.fireball_radius_for(FULL)
	var top: float = 60.0
	var highest: float = 0.0

	for column_index in SmokeBalls.COLUMN_BALLS:
		var row: Color = layout[SmokeBalls.BASE_BALLS + column_index]
		var center: Vector3 = SmokeBalls.column_center_of(row, column_index, 5.0, top, radius)

		highest = maxf(highest, center.y)
		assert_gt(SmokeBalls.column_size_of(column_index, 5.0), 0.0, "the column is up by 5 s")
		assert_eq(SmokeBalls.column_size_of(column_index, 1.0), 0.0, "not yet at 1 s")

	assert_between(highest, top * 0.7, top)
	assert_lt(
		SmokeBalls.COLUMN_HEIGHT / SmokeBalls.COLUMN_BALLS,
		SmokeBalls.COLUMN_SIZE.y * 2.0,
		"the column balls touch: one dark column, not a string of beads"
	)
	assert_eq(SmokeBalls.heat_at(SmokeBalls.BASE_FROM_SECONDS), 1.0)
	assert_eq(SmokeBalls.heat_at(SmokeBalls.BASE_FROM_SECONDS + SmokeBalls.COOL_SECONDS), 0.0)
	assert_eq(SmokeBalls.dissolve_at(MushroomCloud.CLOUD_SECONDS), 1.0, "gone with the cloud")


func test_only_a_strong_blast_cools_into_a_lava_crust() -> void:
	assert_eq(MushroomCloud.crust_strength_for(0.0), 0.0)
	assert_eq(MushroomCloud.crust_strength_for(0.45), 0.0, "no crust below half strength")
	assert_eq(MushroomCloud.crust_strength_for(FULL), 1.0)
	assert_between(MushroomCloud.crust_strength_for(0.6), 0.0, 1.0)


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
	var effect: ExplosionEffect = EFFECT_SCENE.instantiate()
	var lifetime: float = MushroomCloud.lifetime_for(WEAK)

	add_child(effect)
	Engine.time_scale = 20.0
	effect.play_blast(ExplosionSpell.MIN_ENERGY)
	await wait_seconds(lifetime * 0.5)

	assert_true(is_instance_valid(effect), "still up while the cloud lingers")

	await wait_seconds(lifetime * 0.7)
	Engine.time_scale = 1.0

	assert_false(is_instance_valid(effect))


## As lascas de fogo crescem com a explosão na mesma proporção: com o máximo crescendo duas vezes,
## elas tinham centenas de metros, paravam no ar e cobriam a tela.
func test_the_sparks_grow_with_the_blast_by_the_same_factor() -> void:
	var effect: ExplosionEffect = EFFECT_SCENE.instantiate()
	var embers: GPUParticles3D = effect.get_node("Blast/Embers")
	var drawn: ParticleProcessMaterial = embers.process_material
	var radius: float = ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY)
	var growth: float = radius / ExplosionEffect.EMBERS_RADIUS
	var grown: ParticleProcessMaterial

	add_child_autofree(effect)
	effect.play_blast(ExplosionSpell.MAX_ENERGY)
	grown = embers.process_material

	assert_almost_eq(grown.scale_min, drawn.scale_min * growth, 0.01)
	assert_almost_eq(grown.scale_max, drawn.scale_max * growth, 0.01)
	assert_almost_eq(grown.damping_min, drawn.damping_min * radius, 0.1)
	assert_almost_eq(grown.damping_max, drawn.damping_max * radius, 0.1)


## O quad da explosão encolhe até a nuvem de cada quadro do flipbook: atlas refeito sem medir a
## folga de novo (tools_src/flipbook_margins.py) cortaria a nuvem.
func test_the_trimmed_quads_hold_the_whole_cloud() -> void:
	for flipbook in FLIPBOOKS:
		assert_eq(_cloud_outside_the_margins(flipbook), 0, flipbook)


## Pontos do atlas com nuvem que ficaram para fora da folga medida.
func _cloud_outside_the_margins(flipbook: String) -> int:
	var atlas: Image = _readable_image(FLIPBOOK_PATH % flipbook)
	var margins: Image = _readable_image(FLIPBOOK_PATH % (flipbook + "_margins"))
	var side: int = FLIPBOOK_GRID * SAMPLES_PER_SIDE
	var outside: int = 0

	for index in side * side:
		@warning_ignore("integer_division")
		var point: Vector2i = Vector2i(index % side, index / side)
		var frame: Vector2i = point / SAMPLES_PER_SIDE
		var margin: Color = margins.get_pixel(frame.y * FLIPBOOK_GRID + frame.x, 0)
		var place: Vector2 = Vector2(point % SAMPLES_PER_SIDE) / SAMPLES_PER_SIDE
		var kept: Rect2 = Rect2(margin.r, margin.g, 0.0, 0.0)
		var texel: Vector2i = point * atlas.get_width() / side

		kept.end = Vector2(1.0 - margin.b, 1.0 - margin.a)

		if atlas.get_pixelv(texel).a > EMPTY_ALPHA and not kept.has_point(place):
			outside += 1

	return outside


## O atlas importado vem comprimido para a placa; a folga é medida nos pontos do arquivo de origem.
func _readable_image(path: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(path))


## Uma chamada por bola e outra por dado eram 30 envios à placa por quadro enquanto a nuvem dura;
## as linhas de todas vão juntas, cada bola no mesmo lugar, tamanho e calor de antes.
func test_the_smoke_balls_reach_the_card_in_one_buffer() -> void:
	var balls: SmokeBalls = add_child_autofree(SmokeBalls.new())
	var radius: float = 40.0
	var seconds: float = 6.0
	var column: int = SmokeBalls.BASE_BALLS + 2
	var base_row: Color = balls.layout[3]
	var rows: PackedFloat32Array

	balls.play(radius, 1.0)
	balls.place_balls(seconds, 300.0)
	rows = balls.ball_rows()

	assert_eq(rows.size(), SmokeBalls.BALLS * SmokeBalls.ROW_FLOATS)
	assert_eq(balls.multimesh.instance_count, SmokeBalls.BALLS)
	_assert_ball(
		rows,
		3,
		SmokeBalls.base_center_of(base_row, seconds) * radius,
		SmokeBalls.base_size_of(base_row, seconds) * radius,
		Color(
			base_row.r * 7.0,
			SmokeBalls.heat_at(seconds),
			SmokeBalls.dissolve_at(seconds),
			SmokeBalls.BASE_DARKNESS
		)
	)
	_assert_ball(
		rows,
		column,
		SmokeBalls.column_center_of(balls.layout[column], 2, seconds, 300.0, radius),
		SmokeBalls.column_size_of(2, seconds) * radius,
		Color(
			balls.layout[column].r * 7.0,
			SmokeBalls.heat_at(seconds) * SmokeBalls.COLUMN_HEAT_SHARE,
			SmokeBalls.dissolve_at(seconds),
			SmokeBalls.COLUMN_DARKNESS
		)
	)


func _assert_ball(
	rows: PackedFloat32Array, index: int, center: Vector3, size: float, custom: Color
) -> void:
	var at: int = index * SmokeBalls.ROW_FLOATS
	var placed: Transform3D = WildsChunk.read_transform(rows, at)
	var sent: Color = Color(rows[at + 12], rows[at + 13], rows[at + 14], rows[at + 15])

	assert_gt(size, 0.0, "a bola %d já apareceu" % index)
	assert_almost_eq(placed.origin, center, Vector3.ONE * 0.001)
	assert_almost_eq(placed.basis.get_scale(), Vector3.ONE * size, Vector3.ONE * 0.001)
	assert_almost_eq(sent.r, custom.r, 0.0001)
	assert_almost_eq(sent.g, custom.g, 0.0001)
	assert_almost_eq(sent.b, custom.b, 0.0001)
	assert_almost_eq(sent.a, custom.a, 0.0001)
