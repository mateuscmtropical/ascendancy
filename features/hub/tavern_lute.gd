class_name TavernLute
extends BoneAttachment3D
## O alaúde do menestrel: preso ao osso do quadril do corpo, no colo, com o braço do alaúde para
## o lado esquerdo e para cima, como os bardos de taverna dos jogos de RPG (notas em
## docs/review/menestrel_referencias.md). Os dois braços do esqueleto seguem o instrumento por IK
## de dois ossos (TwoBoneIK3D): a mão esquerda segura o braço perto da pestana e a direita dedilha
## sobre as cordas, indo e vindo no ritmo da música, por cima do clipe de sentado que o corpo toca.
## Tudo mora dentro de um quadro (_frame) que gira com o osso mas usa os eixos do personagem
## (x = esquerda dele, y = para cima, z = para a frente), então as medidas abaixo são em metros
## a partir do quadril e não dependem de como o osso foi modelado.

const LUTE_SCENE: PackedScene = preload("res://art/props/menestrel_lute.glb")
const HIP_BONE: StringName = &"pelvis"
## Colo (tocando): onde fica o meio do tampo do alaúde (m a partir do quadril sentado, nos eixos do
## corpo), a direção do braço do alaúde (esquerda e para cima) e para onde o tampo olha.
## Costas (a pé, chegando e indo embora): o alaúde pendurado nas costas, braço para cima e para a
## direita dele, tampo para trás. Cada pose é (posição, direção do braço, direção do tampo).
const LAP_POSE: Array[Vector3] = [
	Vector3(0.02, 0.15, 0.22), Vector3(0.8, 0.5, 0.05), Vector3(0.0, 0.25, 1.0)
]
const BACK_POSE: Array[Vector3] = [
	Vector3(0.0, 0.42, -0.24), Vector3(-0.7, 0.7, 0.0), Vector3(0.0, 0.1, -1.0)
]
## O modelo (art/props/menestrel_lute.glb, 0,9 m de ponta a ponta) encolhido para o corpo do
## personagem; a madeira vem da cor de vértice do modelo.
const LUTE_SCALE: float = 0.85
const WOOD_ROUGHNESS: float = 0.55
const LEFT_HAND_MARKER: NodePath = ^"hand_left"
const RIGHT_HAND_MARKER: NodePath = ^"hand_right"
## Cotovelos: o ponto para onde cada um é puxado (mesmo quadro, m a partir do quadril).
const ELBOW_POLES: Dictionary[StringName, Vector3] = {
	&"l": Vector3(0.5, 0.45, -0.2),
	&"r": Vector3(-0.5, 0.45, -0.2),
}
const ARM_BONES: Array[StringName] = [&"upperarm", &"lowerarm", &"hand"]
## Dedilhado: batidas por segundo, vaivém ao longo e fora do plano do tampo (m).
const STRUM_HERTZ: float = 2.4
const STRUM_SWING: Vector2 = Vector2(0.03, 0.012)

var _frame: Node3D = Node3D.new()
var _lute: Node3D
var _strum: Node3D = Node3D.new()
var _ik: TwoBoneIK3D = TwoBoneIK3D.new()
var _clock: float = 0.0
var _is_playing: bool = false
## A pose tocando: no colo (sentado) ou a de quem toca de pé (BandstandBard).
var _playing_pose: Array[Vector3] = LAP_POSE


## Prende um alaúde ao esqueleto do corpo e põe os braços nele; tocando, fica em playing_pose.
static func equip(model: CharacterModel, playing_pose: Array[Vector3] = LAP_POSE) -> TavernLute:
	var skeleton: Skeleton3D = model.skeleton()
	var lute: TavernLute = TavernLute.new()

	lute.name = "TavernLute"
	lute._playing_pose = playing_pose
	skeleton.add_child(lute)
	lute.bone_name = HIP_BONE
	lute.build(skeleton)

	return lute


func _ready() -> void:
	set_process(_is_playing)


func _process(delta: float) -> void:
	_clock += delta
	_strum.position = strum_offset(_clock)


## Deslocamento da mão direita sobre as cordas no instante t: batida forte e fraca, e o pulso
## sobe e desce um pouco fora do plano do tampo.
static func strum_offset(seconds: float) -> Vector3:
	var phase := TAU * STRUM_HERTZ * seconds
	var beat := sin(phase + 0.22 * sin(phase))
	var accent: float = 0.7 + 0.3 * sin(TAU * STRUM_HERTZ * seconds / 4.0)

	return Vector3(beat * accent * STRUM_SWING.x, 0.0, (0.5 - 0.5 * cos(phase)) * STRUM_SWING.y)


## Tocando (na pose de tocar, braços nele, dedilhando) ou não (a pé: nas costas, braços soltos).
func set_playing(is_playing: bool) -> void:
	if is_playing == _is_playing:
		return

	_is_playing = is_playing
	_ik.active = is_playing
	_lute.transform = pose_transform(_playing_pose if is_playing else BACK_POSE)
	set_process(is_playing)

	if not is_playing:
		_strum.position = Vector3.ZERO


func is_playing() -> bool:
	return _is_playing


## Pose do alaúde (posição, direção do braço, direção do tampo) como transformação no quadro.
static func pose_transform(pose: Array[Vector3]) -> Transform3D:
	var up: Vector3 = pose[1].normalized()
	var front: Vector3 = (pose[2] - up * pose[2].dot(up)).normalized()

	var turned: Basis = Basis(up.cross(front), up, front)

	return Transform3D(turned.scaled_local(Vector3.ONE * LUTE_SCALE), pose[0])


## O alaúde (a malha e os marcadores das mãos).
func instrument() -> Node3D:
	return _lute


## Onde o dedilhado está agora no mundo (a mão direita vai para lá).
func strum_point() -> Vector3:
	return _strum.global_position


func build(skeleton: Skeleton3D) -> void:
	var hip: int = skeleton.find_bone(HIP_BONE)

	_frame.name = "Frame"
	_frame.basis = skeleton.get_bone_global_rest(hip).basis.inverse()
	add_child(_frame)
	_build_lute()
	_build_arms(skeleton)


func _build_lute() -> void:
	_lute = LUTE_SCENE.instantiate()
	_lute.transform = pose_transform(BACK_POSE)
	_frame.add_child(_lute)

	for mesh: MeshInstance3D in _lute.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _wood_material()

	_strum.name = "Strum"
	_lute.get_node(RIGHT_HAND_MARKER).add_child(_strum)


func _build_arms(skeleton: Skeleton3D) -> void:
	var targets: Dictionary[StringName, Node3D] = {
		&"l": _lute.get_node(LEFT_HAND_MARKER),
		&"r": _strum,
	}

	skeleton.add_child(_ik)
	_ik.setting_count = targets.size()
	_ik.active = false

	for side in targets:
		_add_arm(side, targets[side])


func _add_arm(side: StringName, target: Node3D) -> void:
	var index: int = ELBOW_POLES.keys().find(side)
	var pole: Node3D = Node3D.new()
	var bones: Array[String] = []

	pole.name = "ElbowPole_%s" % side
	pole.position = ELBOW_POLES[side]
	_frame.add_child(pole)
	bones.assign(ARM_BONES.map(func(bone: StringName) -> String: return "%s_%s" % [bone, side]))
	_ik.set_root_bone_name(index, bones[0])
	_ik.set_middle_bone_name(index, bones[1])
	_ik.set_end_bone_name(index, bones[2])
	_ik.set_target_node(index, _ik.get_path_to(target))
	_ik.set_pole_node(index, _ik.get_path_to(pole))


## Madeira do alaúde: a cor de cada peça vem do vértice (sem textura), brilho de verniz leve.
func _wood_material() -> StandardMaterial3D:
	var wood: StandardMaterial3D = StandardMaterial3D.new()

	wood.vertex_color_use_as_albedo = true
	# folhas finas (tampo, aduelas) com a face de fora virada para qualquer lado: dos dois lados
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	wood.roughness = WOOD_ROUGHNESS

	return wood
