extends GutTest
## What the storm of the forsworn knight leaves in the air and on the floor (KnightStormWake,
## KnightBolt, KnightRoots, KnightSnare, KnightLance, KnightGhost, KnightThread): all of it comes at
## its time, follows him and goes away (owner, 2026-12-31, on the film he gave as a model).

const STEP: float = 1.0 / 60.0
const DASHES: StringName = &"storm_step"
const VERDICT: StringName = &"storm_verdict"

var _model: KnightModel


func before_each() -> void:
	var boss: Boss = Boss.new(&"boss_2")

	add_child_autofree(boss)
	boss.set_physics_process(false)
	_model = boss._boss_body()._model


## The sword is lit by the sky and the light breaks where he falls; whatever cuts it short puts it
## out too.
func test_the_blade_of_light_lives_from_the_sky_to_the_floor() -> void:
	var lit: float = KnightStormWake.LANCE[VERDICT].x

	_model._animation_player.play(VERDICT)
	_play(lit - 0.1)
	assert_null(_model._storm._lance)
	_play(0.2)
	assert_not_null(_model._storm._lance)
	assert_eq(
		_model._storm._legs.size(),
		KnightStormWake.FEET.size() * KnightStormWake.LEG_WIDTHS.size(),
		"he stands on two legs of light"
	)
	_model._animation_player.play(&"Broken")
	_play(0.05)
	assert_null(_model._storm._lance)
	assert_eq(_model._storm._legs.size(), 0)


## The storm was made faster and the floor went on breaking where its blows had been: fire burst out
## of it most of a second after he had fallen (seen in the film of 2027-01-01).
func test_the_floor_breaks_as_the_great_sword_lands() -> void:
	for clip: StringName in KnightWake.FALLS_BY_BLOW:
		var blow: Dictionary = KnightWake.FALLS_BY_BLOW[clip]
		var move: Dictionary = KnightMoves.MOVES.get(clip, {})

		if blow.has("breaks") and not move.is_empty():
			assert_almost_eq(float(blow["breaks"].x), move["strikes"][-1].x, 0.01, clip)


func test_the_dust_of_his_leap_rises_as_he_leaves_the_ground() -> void:
	for blows: Dictionary in [KnightWake.LEAPS_BY_BLOW, KnightWake.FALLS_BY_BLOW]:
		for clip: StringName in blows:
			var move: Dictionary = KnightMoves.MOVES.get(clip, {})
			var leaves: Array = move.get("steps", []).map(
				func(step: Vector3) -> float: return step.x
			)

			for point: Vector2 in move.get("flight", []):
				leaves.append(point.x if point.y == 0.0 else INF)

			if blows[clip].has("leaps"):
				var late: Array = leaves.map(
					func(moment: float) -> float: return absf(blows[clip]["leaps"] - moment)
				)

				assert_lt(late.min(), 0.06, clip)


func test_each_cut_of_the_storm_sets_one_fire_as_it_lands(
	clip: StringName = use_parameters([&"storm_onset", &"storm_fall", DASHES, VERDICT])
) -> void:
	var strikes: Array = KnightMoves.MOVES[clip]["strikes"]
	var played: float = 0.0

	_model.kindle()
	_model._animation_player.play(clip)

	for index in strikes.size():
		_play(strikes[index].x - 0.04 - played)
		assert_eq(_fires(), index, "before the cut %d" % index)
		_play(0.08)
		assert_eq(_fires(), index + 1, "after it")
		played = strikes[index].x + 0.04

	_play(_model._animation_player.get_animation(clip).length - played - STEP * 2.0)
	assert_eq(_fires(), strikes.size(), "and none later")


func test_each_dash_leaves_his_shape_behind() -> void:
	_model._animation_player.play(DASHES)
	_play(KnightMoves.MOVES[DASHES]["steps"][0].x - 0.05)
	assert_eq(_shapes().size(), 0)
	_play(0.1)
	assert_eq(_shapes().size(), 1)
	assert_eq(
		_shapes()[0].find_children("*", "MeshInstance3D", true, false).filter(
			func(part: MeshInstance3D) -> bool: return part.mesh is ImmediateMesh
		),
		[],
		"his shape and the sword's, not the light round them"
	)


## With few frames the point of the sword goes a metre from one to the next, and the line behind it
## was a polygon (seen in the film of 2026-12-31).
func test_the_line_of_the_point_bends_as_its_way_does() -> void:
	const RADIUS: float = 2.4
	const TURN: float = 1.0
	var thread: KnightThread = KnightThread.new(Color.PURPLE)

	add_child_autofree(thread)

	for frame in 8:
		thread.follow(Vector3(sin(frame * TURN), 0.0, cos(frame * TURN)) * RADIUS, true, 1.0 / 30.0)

	for index in range(2, thread._points.size() - 1):
		for piece in KnightThread.MOST_JOINTS:
			var joint: Vector3 = thread._joint(index, piece, KnightThread.MOST_JOINTS)
			var away: float = absf(Vector2(joint.x, joint.z).length() - RADIUS)

			assert_lt(away, 0.16, "a straight way from one to the next is 0.29 off")


## A strip of one joint is two corners, and the card refuses it (the log of the film of 2026-12-31).
func test_the_line_has_a_joint_at_each_end_from_its_second_frame() -> void:
	var thread: KnightThread = KnightThread.new(Color.PURPLE)

	add_child_autofree(thread)
	thread.follow(Vector3.ZERO, true, STEP)
	assert_eq(thread.mesh.get_surface_count(), 0)
	thread.follow(Vector3(0.01, 0.0, 0.0), true, STEP)
	assert_eq(thread.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), 4)


## Six corners of the crescent were no number, and so was the box of the whole of it: whether it was
## in sight could not be told (2027-01-01).
func test_every_corner_of_his_powers_is_somewhere() -> void:
	var hero: Node3D = Node3D.new()

	add_child_autofree(hero)
	KnightStorm.warm(hero)

	for part: VisualInstance3D in hero.find_children("*", "VisualInstance3D", true, false):
		assert_true(part.get_aabb().is_finite(), "%s: %s" % [part, part.get_aabb()])


## The first bolt of the fight would stop the game while the card learns its look.
func test_its_looks_are_drawn_once_under_the_hero_as_the_place_loads() -> void:
	var hero: Node3D = Node3D.new()

	add_child_autofree(hero)
	KnightStorm.warm(hero)
	KnightStorm.warm(hero)

	assert_eq(hero.get_child_count(), 1)

	var shaders: Array = hero.find_children("*", "MeshInstance3D", true, false).map(
		func(part: MeshInstance3D) -> Shader: return _shader_of(part)
	)

	for look: Shader in [
		KnightBolt.LOOK,
		KnightRoots.LOOK,
		KnightSnare.LOOK,
		KnightLance.LOOK,
		KnightGhost.LOOK,
		KnightPyre.LOOK,
		KnightImpact.GROUND,
		KnightImpact.COLUMN,
		KnightCrescent.LOOK,
		KnightArms.CUT,
		KnightBlaze.LOOK,
		WaveRing.FLAMES,
	]:
		assert_has(shaders, look)


func test_all_the_storm_leaves_goes_away() -> void:
	var world: Node3D = Node3D.new()
	var seconds: float = 0.0
	var lance: KnightLance = KnightLance.kindle(_model.sword(), Color.PURPLE)
	var snare: KnightSnare = KnightSnare.new(
		[Vector3.ZERO, Vector3(4.0, 0.0, 0.0), Vector3(0.0, 0.0, 4.0)], Color.PURPLE
	)

	add_child_autofree(world)
	KnightBolt.strike(world, Vector3.ZERO, Vector3.ONE, 0.1, 0.3, Color.PURPLE)
	KnightBolt.from_sky(world, Vector3.ZERO, Color.PURPLE)
	KnightBolt.flash(world, Vector3.ZERO, Color.PURPLE)
	KnightRoots.spread(world, Vector3.ZERO, 2.0, Color.PURPLE)
	KnightCrater.open(world, Vector3.ZERO, 1.5)
	KnightLance.plant(world, _model.sword(), Transform3D.IDENTITY, Color.PURPLE)
	world.add_child(snare)

	for corner in 3:
		snare.plant(0.1)

	snare.burst()
	lance.shatter(world)
	assert_gt(world.get_child_count(), 7)

	while world.get_child_count() > 0 and seconds < 6.0:
		await wait_seconds(0.25)
		seconds += 0.25

	assert_eq(world.get_child_count(), 0, "after %.2f s" % seconds)
	assert_false(is_instance_valid(lance))


func _play(seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		_model._animation_player.advance(STEP)
		_model._process(STEP)
		_model.wake()._process(STEP)


func _fires() -> int:
	return (
		_model._storm.find_children("*", "KnightPyre", false, false).size()
		+ _model.wake().find_children("*", "KnightPyre", false, false).size()
	)


func _shapes() -> Array:
	return _model._storm.find_children("*", "KnightGhost", false, false)


func _shader_of(part: MeshInstance3D) -> Shader:
	var look: ShaderMaterial = part.get_active_material(0) as ShaderMaterial

	return null if look == null else look.shader
