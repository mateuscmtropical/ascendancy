extends GutTest
## The power of the weapons of the forsworn knight (KnightPower, KnightBlaze, KnightPyre): lightning
## on the daggers, fire on the great sword, and both on both in the last phase (owner, 2027-01-01:
## "seria legal fazer raio nas adagas e fogo na espada grande, ai na terceira fase combinar os 2").

const STEP: float = 1.0 / 60.0
const LIGHTNING: Vector2 = Vector2(0.0, 1.0)
const FIRE: Vector2 = Vector2(1.0, 0.0)

var _boss: Boss
var _model: KnightModel


func before_each() -> void:
	_boss = Boss.new(&"boss_2")
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_model = _boss._boss_body()._model


func test_the_daggers_have_lightning_and_the_great_sword_has_fire() -> void:
	assert_eq(_powers(KnightArms.DAGGERS), [LIGHTNING, LIGHTNING], "in his hands from the start")
	assert_eq(_powers(KnightArms.SWORD), [Vector2.ZERO], "on his back it does not burn")
	_model.arm(KnightArms.SWORD)

	assert_eq(_powers(KnightArms.SWORD), [FIRE])
	assert_eq(_powers(KnightArms.DAGGERS), [Vector2.ZERO, Vector2.ZERO])
	_model.arm(KnightArms.DAGGERS)

	assert_eq(_powers(KnightArms.DAGGERS), [LIGHTNING, LIGHTNING])


func test_in_the_last_phase_each_has_both() -> void:
	_model.arm(KnightArms.SWORD)
	_model.kindle()
	assert_true(_has_both(_powers(KnightArms.SWORD)[0]))
	_model.arm(KnightArms.DAGGERS)

	for power: Vector2 in _powers(KnightArms.DAGGERS):
		assert_true(_has_both(power))

	assert_eq(_powers(KnightArms.SWORD), [Vector2.ZERO], "and it still goes out on his back")


## On his throne he waits with it across his knees, and the hall is dark.
func test_nothing_burns_while_he_waits_on_his_throne() -> void:
	_model.sit()

	assert_eq(_powers(KnightArms.SWORD), [Vector2.ZERO])
	assert_eq(_powers(KnightArms.DAGGERS), [Vector2.ZERO, Vector2.ZERO])


func test_what_a_cut_leaves_in_the_air_has_the_power_of_the_blade() -> void:
	assert_eq(_cuts(KnightArms.DAGGERS), [LIGHTNING, LIGHTNING])
	assert_eq(_cuts(KnightArms.SWORD), [FIRE])
	_model.kindle()

	for power: Vector2 in _cuts(KnightArms.DAGGERS) + _cuts(KnightArms.SWORD):
		assert_true(_has_both(power))


func test_the_fire_runs_up_the_blade_and_goes_out_as_he_puts_it_away() -> void:
	var blaze: KnightBlaze = _blazes(KnightArms.SWORD)[0]

	_model.arm(KnightArms.SWORD)
	blaze._process(KnightBlaze.LIGHTS_IN * 0.5)
	assert_almost_eq(blaze._burns, 0.5, 0.01, "half way up")
	assert_true(blaze._sheet.visible)
	assert_true(blaze._light.visible, "and it lights what is around")
	blaze._process(KnightBlaze.LIGHTS_IN)
	assert_eq(blaze._burns, 1.0)
	_model.arm(KnightArms.DAGGERS)
	blaze._process(KnightBlaze.DIES_IN * 1.1)

	assert_false(blaze._sheet.visible)
	assert_false(blaze._light.visible)
	assert_false(blaze.is_processing(), "nothing left to draw")


## The blue of the armour was in the steel of the sword under its fire.
func test_the_steel_of_the_sword_is_of_fire_only_while_it_burns() -> void:
	var wisps: PowerWisps = _model.sword().find_children("*", "PowerWisps", true, false)[0]

	assert_eq(wisps.material_override, PowerWisps.MATERIAL)
	_model.arm(KnightArms.SWORD)
	assert_eq(wisps.material_override, KnightPower.FLAMES)
	_model.kindle()
	assert_eq(wisps.material_override, KnightPower.FLAMES, "not of the violet of his armour")
	_model.arm(KnightArms.DAGGERS)
	assert_eq(wisps.material_override, PowerWisps.FURY_MATERIAL)


func test_fire_bursts_out_of_the_floor_where_the_great_sword_falls() -> void:
	_model.arm(KnightArms.SWORD)
	_play(&"held_overhead")

	assert_eq(_left("KnightPyre").size(), 1)
	assert_eq(_left("KnightRoots").size(), 0, "no lightning before the last phase")
	assert_almost_eq(
		_flat(_left("KnightPyre")[0]).distance_to(_flat(_left("KnightImpact")[0])), 0.0, 0.01
	)
	_model.kindle()
	_play(&"broken_vow")

	assert_eq(_left("KnightPyre").size(), 2)
	assert_eq(_left("KnightRoots").size(), 1)


func test_lightning_takes_root_where_the_daggers_slam() -> void:
	_play(&"falling_scissors")

	assert_eq(_left("KnightRoots").size(), 1)
	assert_gt(_left("KnightBolt").size(), 4, "along the two cuts and out of them")
	assert_eq(_left("KnightPyre").size(), 0, "no fire before the last phase")
	_model.kindle()
	_play(&"falling_scissors")

	assert_eq(_left("KnightPyre").size(), 1)


func test_lightning_leaps_off_each_cut_of_the_daggers_and_finds_the_floor() -> void:
	var flash: KnightFangFlash = _model._flash

	_play(&"twin_fangs")
	assert_gt(flash.find_children("*", "KnightBolt", false, false).size(), 2)

	for roots: Node3D in flash.find_children("*", "KnightRoots", false, false):
		assert_almost_eq(roots.global_position.y, _model.global_position.y, 0.2, "on the floor")


## Low flames stay along what the point of the sword scored, one every few inches however fast it
## went, and go out with it.
func test_the_furrow_burns_along_its_way() -> void:
	var furrow: KnightFurrow = KnightFurrow.new()

	add_child_autofree(furrow)

	for tick in 9:
		furrow.follow(Vector3(tick * 0.25, 0.05, 0.0), 0.0, STEP)

	assert_almost_eq(float(furrow._flames.size()), 2.0 / KnightFurrow.FLAME_STEP, 1.0)

	for flame in range(1, furrow._flames.size()):
		var way: float = furrow._flames[flame].x - furrow._flames[flame - 1].x

		assert_almost_eq(way, KnightFurrow.FLAME_STEP, 0.01)

	for tick in ceili(KnightFurrow.SECONDS / STEP) + 1:
		furrow.leave(STEP)

	assert_eq(furrow._flames.size(), 0)


func test_the_fire_on_the_floor_goes_out_by_itself() -> void:
	var world: Node3D = Node3D.new()
	var pyre: KnightPyre
	var ticks: int = 0

	add_child_autofree(world)
	pyre = KnightPyre.burst(world, Vector3.ZERO, Vector3.BACK, 4.0)

	while not pyre.is_queued_for_deletion() and ticks < 300:
		pyre._process(STEP)
		ticks += 1

	assert_between(ticks * STEP, KnightPyre.SECONDS, KnightPyre.SECONDS + KnightPyre.EMBER_SECONDS)


## When he is cut in two (EmberSplit) every mesh on him is drawn by another shader: the sheet of the
## fire would have been a grey plate as tall as he is.
func test_without_its_shader_the_fire_has_no_shape() -> void:
	for weapon: StringName in [KnightArms.SWORD, KnightArms.DAGGERS]:
		var sheet: Array = _blazes(weapon)[0]._sheet.mesh.surface_get_arrays(0)

		for corner: Vector3 in sheet[Mesh.ARRAY_VERTEX]:
			assert_eq(corner, Vector3.ZERO)


## Wider than the steel looks, the fire started away from it, with a flat bar between both; and the
## blade of a dagger is bent away from its handle.
func test_the_fire_lies_along_the_steel() -> void:
	for weapon: StringName in [KnightArms.SWORD, KnightArms.DAGGERS]:
		var blaze: KnightBlaze = _blazes(weapon)[0]
		var blade: MeshInstance3D = BladeEnergy.blade_of(blaze.get_parent())
		var steel: Vector4 = KnightBlaze.STEEL[weapon]
		var to_fire: Transform3D = (
			blaze._sheet.global_transform.affine_inverse() * blade.global_transform
		)
		var left: float = _aside(BladeEnergy.edge_of(blade.mesh, -1.0), to_fire, steel)
		var right: float = _aside(BladeEnergy.edge_of(blade.mesh, 1.0), to_fire, steel)
		var middle: float = (left + right) * 0.5
		var half_wide: float = absf(right - left) * 0.5

		assert_almost_eq(middle, 0.0, 0.012, "%s: on its middle" % weapon)
		assert_almost_eq(half_wide, steel.z, 0.008, "%s: as wide as it is" % weapon)


## As the splinters of the lightning, white where they leave, they looked like snow.
func test_the_embers_of_a_fire_are_never_white() -> void:
	var embers: KnightShards = autofree(KnightShards.new(4, 1.0, KnightPower.FIRE))
	var splinters: KnightShards = autofree(KnightShards.new(4, 1.0, KnightPower.BLUE))

	for share: float in [0.0, 0.2, 0.5, 0.9]:
		var tone: Color = embers.color_ramp.sample(share)

		assert_lt(tone.b, tone.r * 0.5)
		assert_lt(tone.g, tone.r)

	assert_gt(splinters.color_ramp.sample(0.0).r, 0.6)
	assert_lt(embers.mesh.get_aabb().size.y, splinters.mesh.get_aabb().size.y)


func test_the_fire_goes_out_with_him() -> void:
	_model.arm(KnightArms.SWORD)
	_model._animation_player.play(&"Death")
	_model._process(STEP)

	assert_eq(_powers(KnightArms.SWORD), [Vector2.ZERO])


func test_death_mid_swap_leaves_the_new_weapon_unlit(
	clip: StringName = use_parameters([&"drawn_fangs", &"drawn_judgement"])
) -> void:
	var move: Dictionary = KnightMoves.MOVES[clip]

	_model.arm(move["with"])
	_model.kindle()
	_model._animation_player.play(clip)
	_model._animation_player.seek(0.35, true)
	_model._process(STEP)
	assert_eq(_model.arms().in_hand, &"", "between weapons")

	_model._animation_player.play(&"Death")
	_model._process(STEP)

	assert_eq(_model.arms().in_hand, move["draws"])
	for blaze: KnightBlaze in _blazes(KnightArms.SWORD) + _blazes(KnightArms.DAGGERS):
		assert_false(blaze.is_lit())
		blaze._process(KnightBlaze.DIES_IN + STEP)
		assert_false(blaze._sheet.visible)


func test_each_cut_sounds_of_the_power_of_the_blade() -> void:
	await wait_process_frames(2)

	assert_eq(_heard_in_a_cut(), [&"cut_daggers", &"crackle"])
	_model.arm(KnightArms.SWORD)
	assert_eq(_heard_in_a_cut(), [&"cut_sword", &"blaze"])
	_model.kindle()
	assert_eq(_heard_in_a_cut(), [&"cut_sword", &"blaze", &"crackle"])


func test_who_is_near_hears_the_sword_burn() -> void:
	var voice: KnightVoice = _boss._voice as KnightVoice

	await wait_process_frames(2)
	assert_false(voice._burning.playing)
	_model.arm(KnightArms.SWORD)
	_blazes(KnightArms.SWORD)[0]._process(KnightBlaze.LIGHTS_IN)
	voice._process(STEP)
	assert_true(voice._burning.playing)
	_model.arm(KnightArms.DAGGERS)
	voice._process(STEP)
	assert_false(voice._burning.playing)


func _has_both(power: Vector2) -> bool:
	return power.x > 0.5 and power.y > 0.5


func _pieces(weapon: StringName) -> Array:
	return _model.arms()._pieces[weapon]


func _blazes(weapon: StringName) -> Array:
	return _pieces(weapon).map(func(piece: Dictionary) -> KnightBlaze: return piece["blaze"])


func _powers(weapon: StringName) -> Array:
	return _blazes(weapon).map(func(blaze: KnightBlaze) -> Vector2: return blaze._asked)


func _cuts(weapon: StringName) -> Array:
	return _pieces(weapon).map(
		func(piece: Dictionary) -> Vector2:
			var look: ShaderMaterial = piece["trail"]._skin

			return Vector2(
				look.get_shader_parameter(&"fire_share"), look.get_shader_parameter(&"volt_share")
			)
	)


## How far from the line of the fire that edge is, in the middle of the blade.
func _aside(edge: Array[Vector3], to_fire: Transform3D, steel: Vector4) -> float:
	var sum: float = 0.0
	var count: int = 0

	for point in edge:
		var at: Vector3 = to_fire * point
		var share: float = inverse_lerp(steel.x, steel.y, at.y)

		if share > 0.35 and share < 0.72:
			sum += at.x
			count += 1

	return sum / count


func _left(kind: String) -> Array:
	return _model.wake().find_children("*", kind, false, false)


func _flat(what: Node3D) -> Vector3:
	return what.global_position * Vector3(1.0, 0.0, 1.0)


## The whole clip of the blow, frame by frame.
func _play(clip: StringName) -> void:
	_model._animation_player.play(clip)

	for tick in ceili(_model._animation_player.get_animation(clip).length / STEP) - 1:
		_model._animation_player.advance(STEP)
		_model._process(STEP)
		_model.wake()._process(STEP)


func _heard_in_a_cut() -> Array:
	var voice: KnightVoice = _boss._voice as KnightVoice
	var heard: Array

	voice._cue_players.clear()
	voice.cue(&"cut")
	heard = voice._cue_players.keys()
	heard.sort_custom(
		func(one: StringName, _other: StringName) -> bool: return one.begins_with("cut")
	)

	return heard
