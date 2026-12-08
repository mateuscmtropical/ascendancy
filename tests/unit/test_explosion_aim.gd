extends GutTest
## Mira da explosão perto de quem conjura (ExplosionSpell._fits).

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


## Mira perto e mouse parado: o alvo não anda sozinho para a frente, a carga é que para.
func test_a_close_aim_holds_the_charge_instead_of_pushing_the_target() -> void:
	var spell: ExplosionSpell = _spell()

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.aim_offset = Vector2(0.0, ExplosionSpell.CAST_DISTANCE + 5.0)

	var before: Vector3 = spell.target_now()

	for frame in 240:
		spell._physics_process(1.0 / 60.0)

	assert_almost_eq(spell.target_now(), before, Vector3.ONE * 0.01, "the target stays put")
	assert_lt(
		ExplosionSpell.nearest_for(ChargeCircles.reach_after(spell.charge_seconds)),
		ExplosionSpell.CAST_DISTANCE + 5.01,
		"the charge stopped at what fits"
	)
	spell.cancel()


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
