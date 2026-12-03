extends GutTest
## A explosão cheia cai a 200 m: o mundo em volta do alvo ainda tem de estar lá.


## A cratera só abre onde o mundo está carregado: no alvo mais longe a explosão cheia inteira (com a
## folga do fogo) tem de caber nos pedaços em volta de quem joga.
func test_the_farthest_full_blast_fits_in_the_loaded_world() -> void:
	var streamer: WildsStreamer = autofree(WildsStreamer.new())
	var fire: float = ExplosionEffect.STRONG_RADIUS * ExplosionSpell.FIRE_SHARE
	var reach: float = ExplosionSpell.MAX_CAST_DISTANCE + fire + WildsScarArea.FIRE_MARGIN

	assert_lt(reach + WildsScarArea.CELL, streamer.view_radius * WildsChunk.SIZE)
	assert_lt((fire + WildsScarArea.FIRE_MARGIN) * 2.0, WildsScarArea.MAX_SIDE)


## O alvo fica longe da colisão do mundo (só há perto de quem joga): a altura vem do chão gerado.
func test_far_from_any_collision_the_target_still_lands_on_the_ground() -> void:
	var ground: BlastGround = BlastGround.new()
	var context: Node3D = add_child_autofree(Node3D.new())
	var spot: Vector3

	ground.add_to_group(&"blast_ground")
	ground.position = Vector3(0.0, 17.0, 300.0)
	add_child_autofree(ground)
	ground.get_node("Body").collision_layer = 0
	await wait_physics_frames(2)
	spot = Destruction.ground_under(Vector3(2.0, 0.0, 300.0), 100.0, context)

	assert_almost_eq(spot.y, 17.0, 0.01)
	assert_false(Destruction.ground_under(Vector3(900, 0, 900), 100.0, context).is_finite())
