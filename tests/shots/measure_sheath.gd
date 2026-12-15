extends Node
## Measures, in the running game, how close the sheathed blade comes to the legs while the
## unarmed fighter punches and kicks (the stance and the raised knee of the kicks). Legs are
## capsules round the thigh and calf bones; prints the deepest the blade went into one, per
## gesture. Run headless with --fixed-fps 60 from the project folder.

const PLAYER_SCENE: String = "res://features/player/player.tscn"
const SETTLE_FRAMES: int = 30
## gesture, the frame of its first press and the frames between presses
const PRESSES: Array = [["punches", 30, 18, 5], ["kicks", 160, 21, 4]]
const END_FRAME: int = 300
## leg bone, the next bone down and the radius of the leg round it (m), about the character's mesh
const LEGS: Array = [
	["thigh_l", "calf_l", 0.085],
	["calf_l", "foot_l", 0.06],
	["thigh_r", "calf_r", 0.085],
	["calf_r", "foot_r", 0.06]
]
const BLADE_SHARES: Array = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]

var _hands: WeaponHands
var _model: CharacterModel
var _frame: int = 0
var _anchors: Dictionary = {}
var _deepest: Dictionary = {}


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

	if _frame == SETTLE_FRAMES - 10:
		for leg in LEGS:
			_anchor(leg[0])
			_anchor(leg[1])

	for gesture in PRESSES:
		_press_if_due(gesture)

	if _frame > SETTLE_FRAMES:
		_measure()

	if _frame >= END_FRAME:
		for gesture in _deepest:
			print(
				(
					"SHEATH %s: blade %.1f cm into the %s at frame %d"
					% [
						gesture,
						_deepest[gesture][0] * 100.0,
						_deepest[gesture][1],
						_deepest[gesture][2]
					]
				)
			)
		get_tree().quit()


func _press_if_due(gesture: Array) -> void:
	var since: int = _frame - int(gesture[1])

	if since < 0 or since % int(gesture[2]) != 0 or since / int(gesture[2]) >= int(gesture[3]):
		return

	var press: InputEventAction = InputEventAction.new()
	press.action = &"attack_kick" if gesture[0] == "kicks" else &"attack_punch"
	press.pressed = true
	_hands.take_input(press, true)


func _anchor(bone: String) -> void:
	var anchor: BoneAttachment3D = BoneAttachment3D.new()
	anchor.bone_name = bone
	_model.skeleton().add_child(anchor)
	_anchors[bone] = anchor


func _measure() -> void:
	var sheathed: Array = _model.skeleton().get_children().filter(
		func(child: Node) -> bool:
			return (
				child is BoneAttachment3D
				and child.bone_name == WeaponMounts.SHEATH_BONE
				and child.get_child_count() > 0
			)
	)
	var gesture: String = "kicks" if _frame >= int(PRESSES[1][1]) else "punches"

	if sheathed.is_empty():
		return

	var weapon: Node3D = WeaponMounts.weapon_of(sheathed[0])
	var grip: Vector3 = (
		(weapon.find_child(WeaponHands.GRIP_MARKER, true, false) as Node3D).global_position
	)
	var tip: Vector3 = (
		(weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false) as Node3D).global_position
	)

	for leg in LEGS:
		_measure_leg(gesture, leg, grip, tip)


func _measure_leg(gesture: String, leg: Array, grip: Vector3, tip: Vector3) -> void:
	var top: Vector3 = (_anchors[leg[0]] as Node3D).global_position
	var bottom: Vector3 = (_anchors[leg[1]] as Node3D).global_position
	var depths: Array = BLADE_SHARES.map(
		func(share: float) -> float:
			var point: Vector3 = grip.lerp(tip, share)
			return (
				float(leg[2])
				- point.distance_to(Geometry3D.get_closest_point_to_segment(point, top, bottom))
			)
	)
	var depth: float = depths.max()

	if depth > 0.0:
		print(
			(
				"IN %s frame %d %s %.1f cm at share %.1f"
				% [gesture, _frame, leg[0], depth * 100.0, BLADE_SHARES[depths.find(depth)]]
			)
		)

	if depth > _deepest.get(gesture, [-1.0])[0]:
		_deepest[gesture] = [depth, leg[0], _frame]
