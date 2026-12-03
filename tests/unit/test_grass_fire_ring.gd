extends GutTest

const INNER: float = 25.0
const OUTER: float = 50.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func test_every_flame_sits_inside_the_ring() -> void:
	var count: int = GrassFireRing.flame_count_for(OUTER, GrassFireRing.FLAME_SIZE.x)
	var layout: PackedVector2Array = GrassFireRing.layout_for(INNER, OUTER, count)

	assert_between(layout.size(), GrassFireRing.ROWS, GrassFireRing.FLAMES)

	for spot in layout:
		assert_between(spot.y, INNER, OUTER)


func test_the_flame_count_has_a_ceiling() -> void:
	assert_eq(GrassFireRing.flame_count_for(1000.0, 0.1), GrassFireRing.FLAMES)
	assert_gte(GrassFireRing.flame_count_for(0.5, 3.0), GrassFireRing.ROWS)


func test_the_fire_runs_outward_within_the_first_seconds() -> void:
	var near: float = GrassFireRing.ignite_seconds_for(INNER, OUTER)
	var far: float = GrassFireRing.ignite_seconds_for(OUTER, OUTER)

	assert_lt(near, far, "the fire runs from the blast outward")
	assert_lte(far, 2.0, "and reaches the edge in the first two seconds")
	assert_between(
		GrassFireRing.BURN_SECONDS.x, 6.0, GrassFireRing.BURN_SECONDS.y, "burns about 8 s"
	)


func test_the_same_layout_every_time() -> void:
	assert_eq(
		GrassFireRing.layout_for(INNER, OUTER, 60), GrassFireRing.layout_for(INNER, OUTER, 60)
	)


## O capim em chamas (só visual) chega perto de quem conjura na tela, mas nunca a menos de
## GRASS_FIRE_CLEARANCE m dele, em qualquer carga e distância.
func test_the_grass_fire_never_reaches_the_caster() -> void:
	var clearance: float = ExplosionSpell.GRASS_FIRE_CLEARANCE

	for step in 11:
		var seconds: float = ExplosionSpell.FULL_CHARGE_SECONDS * step / 10.0
		var energy: float = ExplosionSpell.energy_for(seconds)
		var distance: float = ExplosionSpell.nearest_for(ChargeCircles.reach_after(seconds))
		var span: Vector2 = ExplosionSpell.grass_fire_span_for(energy, distance)

		assert_lte(
			span.y, distance - clearance + 0.001, "stops short of the caster at step %d" % step
		)
		assert_lte(span.x, span.y)

	assert_eq(ExplosionSpell.grass_fire_span_for(ExplosionSpell.MAX_ENERGY, 6.0), Vector2.ZERO)
	assert_gt(clearance, ExplosionSpell.CASTER_SAFE_RADIUS)


func test_a_full_charge_runs_the_grass_fire_up_close_to_the_caster() -> void:
	var distance: float = ExplosionSpell.MAX_CAST_DISTANCE
	var span: Vector2 = ExplosionSpell.grass_fire_span_for(ExplosionSpell.MAX_ENERGY, distance)
	var game_fire: float = (
		ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY) * ExplosionSpell.FIRE_SHARE
	)

	assert_almost_eq(span.y, distance - ExplosionSpell.GRASS_FIRE_CLEARANCE, 0.01)
	assert_gt(span.y, game_fire, "runs past the gameplay fire toward the caster")
	assert_lt(span.x, game_fire, "and starts inside it, from the foot of the blast")


func test_the_burning_grass_lands_on_the_ground_and_spares_the_caster() -> void:
	var spell: ExplosionSpell = _spell()
	var effect: ExplosionEffect
	var ring: GrassFireRing
	var lit_flames: int = 0
	var closest: float = INF

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	effect = spell._effect
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.1)
	ring = effect._grass_fire

	assert_true(ring.visible)

	for spot in ring.flame_spots:
		lit_flames += 1
		closest = minf(closest, Vector2(spot.x, spot.z).length())
		assert_almost_eq(spot.y, 0.0, 0.05, "the flame stands on the ground")

	assert_gt(lit_flames, GrassFireRing.ROWS * 20)
	assert_gte(closest, ExplosionSpell.GRASS_FIRE_CLEARANCE)
	assert_lt(closest, ExplosionSpell.GRASS_FIRE_CLEARANCE + 6.0, "close enough to read on screen")


## Quem conjura na origem, olhando para +z, sobre um chão sem fim.
func _spell() -> ExplosionSpell:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var body: Node3D = Node3D.new()
	var spell: ExplosionSpell = ExplosionSpell.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)
	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


## Touceiras: o fogo sobe alto em uns pontos e fica baixo em outros, nunca uma fileira de cones
## iguais.
func test_the_flames_rise_in_clumps_not_a_row_of_equal_cones() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var lowest: float = INF
	var highest: float = 0.0
	var narrowest: float = INF
	var widest: float = 0.0

	random.seed = 7

	for index in 60:
		var around: float = index / 60.0 * TAU
		var scale: Vector3 = GrassFireRing.flame_scale_for(around, GrassFireRing.FLAME_SIZE, random)

		lowest = minf(lowest, scale.y)
		highest = maxf(highest, scale.y)
		narrowest = minf(narrowest, scale.x)
		widest = maxf(widest, scale.x)

	assert_gt(highest / lowest, 2.5, "tall clumps and low embers")
	assert_gt(widest / narrowest, 1.5, "widths vary too")
