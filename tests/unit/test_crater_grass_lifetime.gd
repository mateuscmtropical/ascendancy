extends GutTest
## Cada chão temporário de Wilds desliga GrassCover: não pode deixar um nó de renderização solto
## ao sair. Um chão que pede grama continua dono da mesma cobertura até ser destruído.


func _orphan_cover_ids() -> Array[int]:
	var covers: Array[int] = []

	for id in Node.get_orphan_node_ids():
		if instance_from_id(id) is GrassCover:
			covers.append(id)
	return covers


func test_three_wilds_craters_restore_without_leaving_grass_nodes_behind() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var scars: WildsScars = WildsScars.new()
	var spawn: Vector3
	var before: Array[int]
	var leaked: Array[int]

	streamer.open_world(4242)
	scars.streamer = streamer
	add_child_autoqfree(scars)
	spawn = Wilds.find_spawn(streamer.terrain)
	streamer.load_around(spawn)
	before = _orphan_cover_ids()
	for round_index in 3:
		scars.dig_crater(
			spawn, 3.0 * ExplosionSpell.CRATER_SHARE, 3.0 * ExplosionSpell.CRATER_DEPTH_SHARE
		)
		scars.flush_jobs()
		var scar: WildsScar = scars._scar_at(spawn)
		assert_not_null(scar)
		assert_false(scar.ground.has_grass)
		assert_null(scar.ground.get_node_or_null("Grass"))
		scar.ground.restore()
		scars.flush_jobs()
		await wait_process_frames(2)
		assert_true(scars.scars().is_empty())
	leaked.assign(_orphan_cover_ids().filter(func(id: int) -> bool: return id not in before))
	assert_eq(leaked.size(), 0, "restaurar o mesmo ponto três vezes não vaza cobertura")
	# No controle negativo também não deixe as falhas deste teste contaminarem o seguinte.
	for id in leaked:
		(instance_from_id(id) as GrassCover).free()


func test_grassy_ground_owns_one_cover_through_a_blast_restore_and_exit() -> void:
	var ground: BlastGround = BlastGround.new()
	ground.size = 12.0
	ground.vertices_per_meter = 1.0
	ground.has_grass = true
	add_child(ground)
	var grass: GrassCover = ground.get_node("Grass")
	var cover_id: int = grass.get_instance_id()

	assert_gt(grass.multimesh.instance_count, 0)
	ground.dig_crater(Vector3.ZERO, 2.0, 1.5)
	ground.restore()
	assert_same(ground.get_node("Grass"), grass)
	ground.free()
	assert_false(is_instance_id_valid(cover_id), "a grama sai junto com o chão")
