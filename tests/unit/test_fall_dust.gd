extends GutTest
## The dust where a dying creature's body hits the ground (P3: the cow fell stiff, with no dust),
## raised at the moment the death clip lands, under the body, sized by it.


func test_the_hit_is_when_the_hips_reach_the_ground() -> void:
	var animation: Animation = Animation.new()
	var track: int = animation.add_track(Animation.TYPE_POSITION_3D)

	animation.length = 1.0
	animation.track_insert_key(track, 0.0, Vector3(0.0, 1.0, 0.0))
	animation.track_insert_key(track, 0.3, Vector3(0.0, 0.8, 0.0))
	animation.track_insert_key(track, 0.5, Vector3(0.0, 0.1, 0.0))
	animation.track_insert_key(track, 0.7, Vector3(0.0, 0.05, 0.0))
	animation.track_insert_key(track, 1.0, Vector3(0.0, 0.0, 0.0))

	assert_almost_eq(FallDust.thud_seconds(animation), 0.5, 0.001, "down at 0.5 s, not at the end")


func test_a_fall_of_turns_only_lands_when_the_body_stops_tipping() -> void:
	var animation: Animation = Animation.new()
	var still: int = animation.add_track(Animation.TYPE_POSITION_3D)
	var tip: int = animation.add_track(Animation.TYPE_ROTATION_3D)

	animation.length = 1.2
	animation.track_insert_key(still, 0.0, Vector3.ZERO)
	animation.track_insert_key(still, 1.2, Vector3.ZERO)
	animation.track_insert_key(tip, 0.0, Quaternion.IDENTITY)
	animation.track_insert_key(tip, 0.4, Quaternion(Vector3.FORWARD, 0.6))
	animation.track_insert_key(tip, 0.8, Quaternion(Vector3.FORWARD, 1.5))
	animation.track_insert_key(tip, 1.2, Quaternion(Vector3.FORWARD, 1.55))

	assert_almost_eq(FallDust.thud_seconds(animation), 0.8, 0.001)


func test_a_clip_that_tells_nothing_lands_late_in_the_clip() -> void:
	var animation: Animation = Animation.new()

	animation.length = 2.0

	assert_almost_eq(FallDust.thud_seconds(animation), 2.0 * FallDust.FALLBACK_SHARE, 0.001)


func test_a_bigger_body_throws_a_wider_ring() -> void:
	var pig: FallDust = FallDust.build(0.8)
	var cow: FallDust = FallDust.build(1.6)
	var pig_ring: CPUParticles3D = pig.get_child(0) as CPUParticles3D
	var cow_ring: CPUParticles3D = cow.get_child(0) as CPUParticles3D

	assert_gt(cow_ring.emission_ring_radius, pig_ring.emission_ring_radius)
	assert_gt(cow_ring.emission_ring_radius, 1.1, "a cow 2.3 m long does not hide its own dust")
	assert_true(cow_ring.emitting and cow_ring.one_shot)
	pig.free()
	cow.free()


## Regression (filmed 01/01): among the lamps of a hall the brown cloud of the earth stood over the
## fallen like cotton, with a ruled line for a foot.
func test_over_stone_it_is_a_low_pale_haze() -> void:
	var earth: CPUParticles3D = autofree(FallDust.build(1.8)).get_child(0)
	var stone: CPUParticles3D = autofree(FallDust.build(1.8, true)).get_child(0)

	assert_eq(stone.material_override, FallDust.STONE_HAZE)
	assert_ne(earth.material_override, FallDust.STONE_HAZE)
	assert_eq((stone.mesh as QuadMesh).size, Vector2.ONE, "its size is that of the particle")
	assert_gt(
		stone.scale_amount_max, (earth.mesh as QuadMesh).size.x * earth.scale_amount_max * 2.0
	)
	assert_gt(FallDust.STONE_LIFE_SECONDS, stone.lifetime)
	assert_lt(stone.color_ramp.sample(0.0).a, earth.color_ramp.sample(0.0).a, "the fallen show")


## A scorch under a body is a decal with a tall box: it painted the dust above it.
func test_no_mark_on_the_ground_paints_the_dust() -> void:
	var scorch: ScorchMark = autofree(ScorchMark.new())

	for puffs: VisualInstance3D in (autofree(FallDust.build(1.8, true)) as Node).get_children():
		assert_eq(puffs.layers & scorch.cull_mask, 0)


func test_the_fallen_raise_the_dust_of_the_floor_they_fall_on() -> void:
	assert_eq(await _dust_of_a_fall_on(GroundSurface.Kind.STONE), FallDust.STONE_HAZE)
	assert_eq(await _dust_of_a_fall_on(GroundSurface.Kind.GRASS), FallDust.look())


## 20/12: the dust of every fall came out at the origin of the world.
func test_the_dust_comes_out_under_the_body() -> void:
	var point: Vector3 = Vector3(60.0, 2.0, -30.0)
	var places: Array[Vector3] = []

	# The engine gives off the first burst as the node enters the tree.
	child_entered_tree.connect(
		func(node: Node) -> void: places.append((node as Node3D).global_position), CONNECT_ONE_SHOT
	)
	FallDust.burst(self, point, 1.6).queue_free()

	assert_eq(places, [point] as Array[Vector3])


func test_every_modelled_death_lands_inside_its_clip() -> void:
	for species: Creature.Species in [
		Creature.Species.BOAR, Creature.Species.WOLF, Creature.Species.GOBLIN
	]:
		_assert_deaths_land_inside(_body(species), species)


func test_a_dying_creature_raises_dust_under_it_when_it_lands() -> void:
	var body: CreatureBody = _body(Creature.Species.BOAR)
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	var thud: float = FallDust.thud_seconds(player.get_animation(CreatureBody.DEATH_CLIPS[0]))
	var before: int = _dust_count()

	body.global_position = Vector3(3.0, 0.0, -2.0)
	body.die(0, func() -> void: pass)

	assert_eq(_dust_count(), before, "no dust while still falling")

	await wait_seconds(thud + 0.1)

	assert_eq(_dust_count(), before + 1, "dust when the body lands")
	assert_almost_eq(_last_dust().global_position, body.global_position, Vector3.ONE * 0.01)


func _assert_deaths_land_inside(body: CreatureBody, species: Creature.Species) -> void:
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)

	for clip: StringName in body.death_clips():
		var length: float = player.get_animation(clip).length
		var thud: float = FallDust.thud_seconds(player.get_animation(clip))

		assert_between(
			thud, 0.05, length, "%s of %d: %.2f of %.2f s" % [clip, species, thud, length]
		)


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)

	return body


func _dust_count() -> int:
	return get_tree().root.find_children("*", "FallDust", false, false).size()


func _last_dust() -> FallDust:
	var all: Array[Node] = get_tree().root.find_children("*", "FallDust", false, false)

	return all[all.size() - 1] as FallDust


## What the ring of dust is drawn with, under a body that falls on such a floor.
func _dust_of_a_fall_on(kind: GroundSurface.Kind) -> Material:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var body: Node3D = add_child_autofree(Node3D.new())
	var dust: Array[Node]
	var found: Material

	shape.shape = BoxShape3D.new()
	floor_body.add_child(shape)
	floor_body.position = Vector3(40.0, -0.5, 40.0)
	floor_body.set_meta(GroundSurface.META_NAME, kind)
	add_child(floor_body)
	body.position = Vector3(40.0, 0.0, 40.0)
	await wait_physics_frames(2)
	CreatureBodyTables.raise_dust(body, 1.8)
	dust = get_tree().root.find_children("*", "FallDust", true, false)
	assert_eq(dust.size(), 1)
	found = (dust[0].get_child(0) as CPUParticles3D).material_override
	dust[0].free()
	floor_body.free()

	return found
