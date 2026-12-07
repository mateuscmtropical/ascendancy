extends Node3D
## Vídeo da corrida (W) e do sprint (Shift+W), sem arma e com espada e broquel: o corpo corre de
## verdade na velocidade do jogo (PlayerController.SPEED_BY_STANCE), com o clipe no ritmo do jogo
## (ANIMATION_SPEED_BY_STANCE), e a câmera de lado acompanha; as marcas no chão mostram se o pé
## escorrega. Cada caso roda em tempo normal e depois em câmera lenta. Gravar com
## tools_src/record.sh; fecha sozinha. [--tag=<texto>] (depois de --) vai no letreiro.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const STANCES: Array[PlayerController.Stance] = [
	PlayerController.Stance.RUN,
	PlayerController.Stance.SPRINT,
]
const NAME_BY_STANCE: Dictionary[PlayerController.Stance, String] = {
	PlayerController.Stance.RUN: "Corrida (W)",
	PlayerController.Stance.SPRINT: "Sprint (Shift+W)",
}
const SKELETON_PATH: NodePath = ^"Body/Armature/Skeleton3D"
const WEAPON_PATH: String = "res://art/weapons/%s.glb"
const NORMAL_SECONDS: float = 2.6
const SLOW_SECONDS: float = 2.4
const SLOW_SCALE: float = 0.3
const CAMERA_OFFSET: Vector3 = Vector3(4.2, 1.05, 0.0)
const LOOK_HEIGHT: float = 0.95
const MARK_SPACING: float = 0.5
const MARK_COUNT: int = 400

var _cases: Array[Dictionary] = []
var _case_index: int = -1
var _case_seconds: float = 0.0
var _tag: String = ""

@onready var _runner: CharacterModel = $Runner
@onready var _camera: Camera3D = $Camera
@onready var _caption: Label = $Caption/Label


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--tag="):
			_tag = argument.trim_prefix("--tag=")

	for armed: bool in [false, true]:
		for stance in STANCES:
			_cases.append({"stance": stance, "armed": armed})

	_lay_marks()
	_next_case()


func _physics_process(delta: float) -> void:
	var stance: PlayerController.Stance = _cases[_case_index]["stance"]

	_case_seconds += delta
	_runner.position.z += PlayerController.SPEED_BY_STANCE[stance] * delta
	_camera.position = _runner.position + CAMERA_OFFSET
	_camera.look_at(_runner.position + Vector3.UP * LOOK_HEIGHT)

	if _case_seconds >= NORMAL_SECONDS and Engine.time_scale == 1.0:
		Engine.time_scale = SLOW_SCALE
		_caption.text += "  (câmera lenta)"

	if _case_seconds >= NORMAL_SECONDS + SLOW_SECONDS:
		_next_case()


func _next_case() -> void:
	var player: AnimationPlayer = _runner.get_node("AnimationPlayer") as AnimationPlayer
	var case: Dictionary
	var stance: PlayerController.Stance
	var clip: StringName

	_case_index += 1
	Engine.time_scale = 1.0

	if _case_index >= _cases.size():
		get_tree().quit()

		return

	case = _cases[_case_index]
	stance = case["stance"]
	clip = PlayerController.ANIMATION_BY_STANCE[stance]

	if case["armed"]:
		clip = WeaponHands.ARMED_ANIMATION_BY_ANIMATION[clip]

	_case_seconds = 0.0
	_runner.position = Vector3.ZERO
	_show_weapons(case["armed"])
	player.play(clip, 0.0)
	player.speed_scale = PlayerController.ANIMATION_SPEED_BY_STANCE[stance]
	_caption.text = (
		"%s %s%s — %s" % [_tag, NAME_BY_STANCE[stance], " armado" if case["armed"] else "", clip]
	)


func _show_weapons(is_armed: bool) -> void:
	var skeleton: Skeleton3D = _runner.get_node(SKELETON_PATH) as Skeleton3D

	if skeleton.has_node("MainHand"):
		skeleton.get_node("MainHand").visible = is_armed
		skeleton.get_node("OffHand").visible = is_armed

		return

	_hold(
		skeleton,
		"MainHand",
		"espada_curta",
		WeaponHands.MAIN_BONE,
		WeaponHands.MAIN_GRIP_BASIS,
		WeaponHands.MAIN_GRIP_OFFSET
	)
	_hold(
		skeleton,
		"OffHand",
		"broquel",
		WeaponHands.OFF_BONE,
		WeaponHands.OFF_GRIP_BASIS,
		WeaponHands.OFF_GRIP_OFFSET
	)
	_show_weapons(is_armed)


func _hold(
	skeleton: Skeleton3D,
	node_name: String,
	weapon_name: String,
	bone: StringName,
	grip_basis: Basis,
	offset: Vector3
) -> void:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var weapon: Node3D = (load(WEAPON_PATH % weapon_name) as PackedScene).instantiate()
	var hold: Node3D = weapon.find_child("grip_main", true, false)

	attachment.name = node_name
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	weapon.basis = grip_basis
	weapon.position = offset - weapon.basis * hold.position
	attachment.add_child(weapon)


## Faixas escuras no chão a cada MARK_SPACING: o pé plantado tem de ficar parado sobre elas.
func _lay_marks() -> void:
	var marks: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var multimesh: MultiMesh = MultiMesh.new()
	var mesh: BoxMesh = BoxMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.albedo_color = Color(0.35, 0.3, 0.26)
	mesh.size = Vector3(1.6, 0.004, 0.04)
	mesh.material = material
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = MARK_COUNT

	for index in MARK_COUNT:
		multimesh.set_instance_transform(
			index, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, index * MARK_SPACING))
		)

	marks.multimesh = multimesh
	add_child(marks)
