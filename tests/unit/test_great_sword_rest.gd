extends GutTest
## "A espada grande quando é o herói que usa deveria ficar apoiada no ombro dele quando parada,
## igual no vídeo que enviei" (owner, 2027-01-02): out of a fight, in one and round an enemy it lies
## on his right shoulder, one hand on it (tools_src/great_steps.py). "A direção da espada apoiada
## está literalmente pra trás, parece que nem tem inclinação" (the same day): from a hilt low before
## his chest it rises behind him over the shoulder, clear of his head, as in Elden Ring and Dark
## Souls 3.

const WEAPONS: Array[String] = ["espada_renegada", "tidewake"]
const TWO_HAND: WeaponPoses.Hold = WeaponPoses.Hold.TWO_HAND
const SHOULDER: StringName = &"upperarm_r"
const FISTS: Array[StringName] = [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]
const SAMPLE_SECONDS: float = 1.0 / 30.0
## Metres from the grip to where the blade lies on him, and from there to the joint of that arm.
const LYING: float = 0.44
const FROM_THE_JOINT: float = 0.19
## How steep it rises (the up of its way, 1 = straight up), and the least air (m) to his head.
const LEAST_RISE: float = 0.45
const MOST_RISE: float = 0.75
const CLEAR_OF_HEAD: float = 0.03
const BLADE: float = 1.415
## Metres between the fists with one of them loose.
const LOOSE: float = 0.33
const STILL: Array[StringName] = [&"ual1/Idle", &"combat/Fight_Idle"]
const ROUND_A_FOE: Array[StringName] = [&"ual1/Walk", &"ual1/Jog_Fwd"]

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_it_lies_on_his_shoulder_when_he_stands() -> void:
	for stance in STILL:
		for faces_foe: bool in [false, true]:
			_assert_lying(GreatPoses.stance_clip(TWO_HAND, stance, stance, faces_foe))


func test_and_as_he_walks_and_round_an_enemy() -> void:
	_assert_lying(GreatPoses.stance_clip(TWO_HAND, &"ual1/Walk", &"", false))

	for stance in ROUND_A_FOE:
		_assert_lying(GreatPoses.stance_clip(TWO_HAND, stance, stance, true))


## What a run, a dodge and a blow end in is how he stands.
func test_each_move_leaves_it_there() -> void:
	for clip: StringName in [GreatPoses.DASH, &"moves/Run_Stop_L_Great", &"moves/Run_Stop_R_Great"]:
		if _poser.has_clip(clip):
			_poser.pose(clip, _poser.length_of(clip))
			assert_between(_poser.blade_direction().y, LEAST_RISE, MOST_RISE, clip)
			assert_lt(_from_the_joint(), FROM_THE_JOINT + 0.03, clip)


## The left arm of a weapon whose second grip is elsewhere is moved to it all the time.
func test_nothing_pulls_the_loose_arm_to_the_hilt() -> void:
	for weapon in WEAPONS:
		var scene: PackedScene = load("res://art/weapons/%s.glb" % weapon)
		var held: Node3D = scene.instantiate()

		assert_false(TwoHandGrip.needs_correction(held), weapon)
		held.free()


func _from_the_joint() -> float:
	return _poser.blade_point(LYING).distance_to(_poser.bone_origin(SHOULDER))


func _air_to_the_head() -> float:
	return _poser.blade_from(MeleePoser.PARTS[0], BLADE)


func _assert_lying(clip: StringName) -> void:
	for index in floori(_poser.length_of(clip) / SAMPLE_SECONDS) + 1:
		var apart: float

		_poser.pose(clip, index * SAMPLE_SECONDS)
		apart = _poser.bone_origin(FISTS[0]).distance_to(_poser.bone_origin(FISTS[1]))

		if (
			_from_the_joint() > FROM_THE_JOINT
			or _poser.blade_point(LYING).y < _poser.bone_origin(SHOULDER).y
			or _poser.blade_direction().y < LEAST_RISE
			or _poser.blade_direction().y > MOST_RISE
			or _poser.blade_direction().z > -0.5
			or _air_to_the_head() < CLEAR_OF_HEAD
			or apart < LOOSE
		):
			fail_test("%s at %.2f s" % [clip, index * SAMPLE_SECONDS])

			return

	pass_test("%s: on the shoulder" % clip)
