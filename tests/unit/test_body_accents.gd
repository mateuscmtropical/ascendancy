extends GutTest
## Trejeitos por cima do clipe (BodyAccents) num esqueleto de verdade: o quadril desce ou
## escorrega e os pés ficam no chão, a cabeça vira e volta ao lugar. A pose é lida por
## BoneAttachment3D (a lida por script é a de antes dos modificadores).

const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
## O clipe de descanso respira: os pés mexem um pouco por conta própria.
const FOOT_TOLERANCE: float = 0.02

var _model: CharacterModel
var _anchors: Dictionary[StringName, BoneAttachment3D] = {}


func before_each() -> void:
	var skeleton: Skeleton3D

	_model = MODEL_SCENE.instantiate()
	_model.body_scene = BODY_SCENE
	add_child_autofree(_model)
	skeleton = _model.get_node("Body/Armature/Skeleton3D")

	for bone_name in [&"pelvis", &"Head", &"foot_l", &"foot_r"]:
		var anchor: BoneAttachment3D = BoneAttachment3D.new()

		anchor.bone_name = bone_name
		skeleton.add_child(anchor)
		_anchors[bone_name] = anchor

	await wait_process_frames(5)


func test_landing_dip_lowers_the_hips_and_keeps_the_feet_planted() -> void:
	var resting: Dictionary[StringName, Vector3] = _positions()
	var dipped: Dictionary[StringName, Vector3]

	_model.body_accents().knee_dip = 1.0
	await wait_process_frames(3)
	dipped = _positions()

	assert_lt(dipped[&"pelvis"].y, resting[&"pelvis"].y - 0.04, "the hips drop")
	assert_lt(dipped[&"foot_l"].distance_to(resting[&"foot_l"]), FOOT_TOLERANCE)
	assert_lt(dipped[&"foot_r"].distance_to(resting[&"foot_r"]), FOOT_TOLERANCE)


func test_shifting_weight_slides_the_hips_over_the_left_foot_without_sliding_it() -> void:
	var resting: Dictionary[StringName, Vector3] = _positions()
	var shifted: Dictionary[StringName, Vector3]
	var accents: BodyAccents = _model.body_accents()

	accents.is_still = true
	accents.gestures.start(IdleGestures.Gesture.SHIFT_WEIGHT, 1.0)
	await wait_seconds(1.6)
	shifted = _positions()

	assert_gt(shifted[&"pelvis"].x, resting[&"pelvis"].x + 0.02, "faces +Z: left is +X")
	assert_lt(shifted[&"foot_l"].distance_to(resting[&"foot_l"]), FOOT_TOLERANCE, "standing foot")


func test_looking_around_turns_the_head_and_moving_brings_it_straight_back() -> void:
	var resting: Basis = _anchors[&"Head"].global_basis
	var accents: BodyAccents = _model.body_accents()

	accents.is_still = true
	accents.gestures.start(IdleGestures.Gesture.LOOK_AROUND, 1.0)
	await wait_seconds(1.0)

	assert_gt(_head_yaw_from(resting), 0.5, "a real look to the left")

	accents.is_still = false
	await wait_seconds(IdleGestures.RELEASE_SECONDS + 0.15)

	assert_almost_eq(_head_yaw_from(resting), 0.0, 0.05, "no drift once released")
	assert_false(accents.active, "at rest the modifier switches off")


func test_head_leads_a_left_turn() -> void:
	var resting: Basis = _anchors[&"Head"].global_basis

	_model.body_accents().head_lead = 0.5
	await wait_process_frames(3)

	assert_almost_eq(_head_yaw_from(resting), 0.5, 0.08, "turned toward +X, the body's left")


## Quanto a cabeça girou em Y (no mundo) desde resting; o personagem olha para +Z.
func _head_yaw_from(resting: Basis) -> float:
	var turn: Basis = (
		_anchors[&"Head"].global_basis.orthonormalized() * resting.orthonormalized().inverse()
	)

	return turn.get_euler().y


func _positions() -> Dictionary[StringName, Vector3]:
	var positions: Dictionary[StringName, Vector3] = {}

	for bone_name in _anchors:
		positions[bone_name] = _anchors[bone_name].global_position

	return positions
