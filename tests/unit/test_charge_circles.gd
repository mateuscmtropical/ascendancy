extends GutTest
## A carga longa da explosão: 12 círculos que se desenham um depois do outro, cada um com a sua
## força da natureza, cada um fechado deixando a explosão mais forte.


func test_the_first_circle_takes_its_time_and_the_last_closes_the_full_charge() -> void:
	assert_eq(ChargeCircles.closed_after(ChargeCircles.FIRST_SECONDS - 0.1), 0)
	assert_eq(ChargeCircles.closed_after(ChargeCircles.FIRST_SECONDS), 1)
	assert_eq(ChargeCircles.closed_after(ChargeCircles.FULL_SECONDS - 0.1), ChargeCircles.COUNT - 1)
	assert_eq(ChargeCircles.closed_after(ChargeCircles.FULL_SECONDS), ChargeCircles.COUNT)
	assert_eq(ChargeCircles.closed_after(1000.0), ChargeCircles.COUNT)


func test_one_circle_is_drawn_at_a_time() -> void:
	for step in 45:
		var seconds: float = step * 0.5
		var shares: Array = range(ChargeCircles.COUNT).map(
			func(index: int) -> float: return ChargeCircles.drawn_share(seconds, index)
		)
		var open: Array = shares.filter(
			func(share: float) -> bool: return share > 0.001 and share < 0.999
		)

		assert_lte(open.size(), 1, "at %.1f s" % seconds)
		assert_eq(
			shares.filter(func(share: float) -> bool: return share >= 0.999).size(),
			ChargeCircles.closed_after(seconds),
			"drawn and closed agree at %.1f s" % seconds
		)


func test_each_closed_circle_makes_the_blast_stronger_and_the_gaps_do_not() -> void:
	for index in range(1, ChargeCircles.COUNT):
		var closes: float = ChargeCircles.closes_at(index)
		var before: float = ExplosionSpell.energy_for(closes - 0.1)

		assert_gt(ExplosionSpell.energy_for(closes), before)
		assert_eq(ExplosionSpell.energy_for(ChargeCircles.closes_at(index - 1)), before)

	assert_eq(ExplosionSpell.energy_for(ChargeCircles.FIRST_SECONDS), ExplosionSpell.MIN_ENERGY)
	assert_eq(ExplosionSpell.energy_for(ChargeCircles.FULL_SECONDS), ExplosionSpell.MAX_ENERGY)


## O cálculo adiantado da explosão (ExplosionSpell._foresee) só serve com o alvo parado.
func test_the_target_rests_while_a_circle_is_drawn_and_arrives_before_it_closes() -> void:
	for index in range(1, ChargeCircles.AIM_CIRCLES):
		var opens: float = ChargeCircles.closes_at(index - 1)
		var closes: float = ChargeCircles.closes_at(index)

		assert_eq(
			ChargeCircles.reach_after(opens + ChargeCircles.NEXT_SECONDS * 0.6),
			ChargeCircles.reach_after(opens + 0.01)
		)
		assert_gt(ChargeCircles.reach_after(closes), ChargeCircles.reach_after(opens))
		assert_almost_eq(
			ChargeCircles.reach_after(closes - 0.001), ChargeCircles.reach_after(closes), 0.001
		)

	for index in range(ChargeCircles.AIM_CIRCLES - 1, ChargeCircles.COUNT):
		assert_eq(
			ChargeCircles.reach_after(ChargeCircles.closes_at(index)),
			1.0,
			"the aim locks where the full blast falls"
		)


func test_every_circle_is_a_different_force_with_its_own_drawing() -> void:
	var masks: Dictionary[String, bool] = {}

	for kind in MagicCircles.EXPLOSION:
		masks[MagicCircles.MASKS[kind].resource_path] = true
		assert_eq(
			MagicCircles.material_of(kind).get_shader_parameter(&"mask"), MagicCircles.MASKS[kind]
		)

	assert_eq(MagicCircles.EXPLOSION.size(), ChargeCircles.COUNT)
	assert_eq(MagicCircleStack.LAYOUT.size(), ChargeCircles.COUNT)
	assert_eq(masks.size(), ChargeCircles.COUNT)
	assert_eq(MagicCircles.EXPLOSION[0], MagicCircles.Kind.FIRE, "it all starts with the fire")
	assert_eq(MagicCircles.MASKS.size(), MagicCircles.Kind.size())


func test_each_force_of_the_explosion_has_its_own_colour() -> void:
	var seen: Dictionary[Color, bool] = {}

	for kind in MagicCircles.EXPLOSION:
		seen[MagicCircles.material_of(kind).get_shader_parameter(&"line_color")] = true

	assert_eq(seen.size(), MagicCircles.EXPLOSION.size())


func test_a_circle_flashes_when_it_closes() -> void:
	var closes: float = ChargeCircles.closes_at(4)

	assert_eq(MagicCircleStack.seal_flare(closes - 0.1, 4), 0.0)
	assert_eq(MagicCircleStack.seal_flare(closes, 4), MagicCircleStack.SEAL_FLARE)
	assert_almost_eq(
		MagicCircleStack.seal_flare(closes + MagicCircleStack.SEAL_SECONDS, 4), 0.0, 0.0001
	)


func test_the_circles_below_flash_together_when_the_aim_locks() -> void:
	var locks_at: float = ChargeCircles.closes_at(ChargeCircles.AIM_CIRCLES - 1)

	for index in ChargeCircles.AIM_CIRCLES:
		assert_eq(MagicCircleStack.seal_flare(locks_at, index), MagicCircleStack.SEAL_FLARE)

	assert_eq(MagicCircleStack.seal_flare(locks_at, ChargeCircles.AIM_CIRCLES), 0.0)


func test_a_bell_rings_for_each_circle_higher_than_the_last() -> void:
	var spell: ExplosionSpell = ExplosionSpell.new()
	var pitches: Array[float] = []

	spell.aim_from = spell
	add_child_autofree(spell)
	spell.begin_charge()
	spell.set_physics_process(false)
	# A trava da mira tem o sino dela.
	spell.locked_target = Vector3.ZERO

	for index in ChargeCircles.COUNT:
		spell.charge_seconds = ChargeCircles.closes_at(index)
		spell._seal_circles()
		spell._seal_circles()
		pitches.append(_newest_bell().pitch_scale)

	assert_eq(_bells().size(), ChargeCircles.COUNT, "one each")

	for index in range(1, pitches.size()):
		assert_gt(pitches[index], pitches[index - 1])

	for bell in _bells():
		bell.queue_free()

	spell.cancel()


func _bells() -> Array[Node]:
	return get_tree().root.get_children().filter(
		func(node: Node) -> bool:
			return node is AudioStreamPlayer3D and node.stream == ExplosionSpell.SEAL_SOUND
	)


func _newest_bell() -> AudioStreamPlayer3D:
	return _bells()[-1]
