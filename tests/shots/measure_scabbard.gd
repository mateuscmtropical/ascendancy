extends Node
## Measures, in the running game, the scabbard on the belt against the forearms, the left upper
## arm and the left thigh, and how far it swings from its rest, phase by phase: standing, walking,
## trotting and running unarmed, the draw, the same armed, the sheathe. Prints one
## SCABBARD line per phase and an IN line per frame a limb goes into it. Run headless with
## --fixed-fps 60.

const PLAYER_SCENE: String = "res://features/player/player.tscn"
## phase, first frame, move input (forward share, 0 = still), the gait's modifier (walk, sprint or
## none: trot), toggle the weapons at the first frame
const PHASES: Array = [
	["stand", 30, 0.0, &"", false],
	["walk", 90, 1.0, &"walk", false],
	["trot", 210, 1.0, &"", false],
	["run", 330, 1.0, &"sprint", false],
	["draw", 450, 0.0, &"", true],
	["armed_stand", 520, 0.0, &"", false],
	["armed_walk", 580, 1.0, &"walk", false],
	["armed_trot", 700, 1.0, &"", false],
	["armed_run", 820, 1.0, &"sprint", false],
	["sheathe", 940, 0.0, &"", true],
]
const END_FRAME: int = 1040
## limb bone, the next bone down and the limb's radius round them (m), about the character's mesh
const LIMBS: Array = [
	["lowerarm_l", "hand_l", 0.045],
	["upperarm_l", "lowerarm_l", 0.055],
	["thigh_l", "calf_l", 0.085],
	["lowerarm_r", "hand_r", 0.045],
]
const SCABBARD_RADIUS: float = 0.03
const SHARES: Array = [0.0, 0.25, 0.5, 0.75, 1.0]
const REPORTED_DEPTH: float = 0.005
## the unarmed idle, the end of the sheathe (its last pose) and the idle after it: the wrists
## against the chest, in the model's right, forward and up, to key the clip's end where the idle
## takes over
const HAND_FRAMES: Array = [60, 995, 1038]

var _hands: WeaponHands
var _model: CharacterModel
var _frame: int = 0
var _anchors: Dictionary = {}
var _results: Dictionary = {}
var _rest_axis: Vector3 = Vector3.ZERO


func _ready() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: Node = (load(PLAYER_SCENE) as PackedScene).instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	add_child(player)
	_hands = player.get_node("WeaponHands") as WeaponHands
	_model = player.get_node("CharacterModel") as CharacterModel


func _process(_delta: float) -> void:
	_frame += 1

	if _frame == 10:
		for limb in LIMBS:
			_anchor(limb[0])
			_anchor(limb[1])

	var phase: Array = _phase()

	if _frame == int(phase[1]):
		_start(phase)

	if _frame > 20:
		_measure(phase[0])

	if HAND_FRAMES.has(_frame) and not _anchors.is_empty():
		_print_hands()

	if _frame >= END_FRAME:
		for name in _results:
			var result: Dictionary = _results[name]
			print(
				(
					"SCABBARD %s: %s, swing up to %.0f deg, left wrist %.1f cm from the hilt"
					% [name, result.limbs, result.swing, result.hilt * 100.0]
				)
			)
		get_tree().quit()


func _phase() -> Array:
	var current: Array = PHASES[0]

	for phase in PHASES:
		if _frame >= int(phase[1]):
			current = phase

	return current


func _start(phase: Array) -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	Input.action_release(&"walk")

	if float(phase[2]) > 0.0:
		Input.action_press(&"move_forward", float(phase[2]))
	if phase[3] != &"":
		Input.action_press(phase[3])
	if phase[4]:
		_hands.toggle_drawn()


func _print_hands() -> void:
	var skeleton: Skeleton3D = _model.skeleton()
	var chest: Vector3 = (
		skeleton.global_transform
		* skeleton.get_bone_global_pose(skeleton.find_bone("spine_03")).origin
	)
	var facing: Basis = _model.global_basis.orthonormalized()

	for bone in ["hand_l", "hand_r", "lowerarm_l", "lowerarm_r"]:
		var offset: Vector3 = (
			facing.inverse() * ((_anchors[bone] as Node3D).global_position - chest)
		)
		print(
			(
				"HAND frame %d %s right %.3f forward %.3f up %.3f"
				% [_frame, bone, -offset.x, offset.z, offset.y]
			)
		)


func _anchor(bone: String) -> void:
	var anchor: BoneAttachment3D = BoneAttachment3D.new()
	anchor.bone_name = bone
	_model.skeleton().add_child(anchor)
	_anchors[bone] = anchor


func _measure(phase: String) -> void:
	var scabbards: Array = _model.find_children("*", "Node3D", true, false).filter(
		func(node: Node) -> bool: return node.has_meta(WeaponMounts.SCABBARD_META)
	)

	if scabbards.is_empty() or _anchors.is_empty():
		return

	var holder: Node3D = scabbards[0]
	var top: Vector3 = (holder.find_child("scabbard_mouth", true, false) as Node3D).global_position
	var point: Vector3 = (
		(holder.find_child("scabbard_point", true, false) as Node3D).global_position
	)
	var pelvis: Transform3D = (holder.get_parent() as Node3D).global_transform
	var axis: Vector3 = pelvis.basis.inverse() * (point - top).normalized()
	var hilt_top: Vector3 = (
		(holder.find_child("scabbard_hanger", true, false) as Node3D).global_position
	)
	var result: Dictionary = _results.get(phase, {"limbs": {}, "swing": 0.0, "hilt": 1.0})

	if _rest_axis == Vector3.ZERO:
		_rest_axis = axis

	result.swing = maxf(result.swing, rad_to_deg(axis.angle_to(_rest_axis)))
	result.hilt = minf(result.hilt, _hand_to_hilt(top, hilt_top + (hilt_top - top)))

	for limb in LIMBS:
		var depth: float = _depth(limb, top, point)
		if depth * 100.0 > result.limbs.get(limb[0], 0.0):
			result.limbs[limb[0]] = snappedf(depth * 100.0, 0.1)

	_results[phase] = result


## The left hand's wrist to the sheathed hilt (from the scabbard's mouth past the grip to about the
## pommel), in m.
func _hand_to_hilt(mouth: Vector3, pommel: Vector3) -> float:
	var wrist: Vector3 = (_anchors["hand_l"] as Node3D).global_position

	return wrist.distance_to(Geometry3D.get_closest_point_to_segment(wrist, mouth, pommel))


func _depth(limb: Array, top: Vector3, point: Vector3) -> float:
	var a: Vector3 = (_anchors[limb[0]] as Node3D).global_position
	var b: Vector3 = (_anchors[limb[1]] as Node3D).global_position
	var deepest: float = 0.0

	for share in SHARES:
		var probe: Vector3 = top.lerp(point, share)
		var gap: float = probe.distance_to(Geometry3D.get_closest_point_to_segment(probe, a, b))
		deepest = maxf(deepest, float(limb[2]) + SCABBARD_RADIUS - gap)
		if float(limb[2]) + SCABBARD_RADIUS - gap > REPORTED_DEPTH:
			print(
				(
					"IN frame %d %s share %.2f %.1f cm"
					% [_frame, limb[0], share, (float(limb[2]) + SCABBARD_RADIUS - gap) * 100.0]
				)
			)

	return deepest
