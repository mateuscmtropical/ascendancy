class_name CreatureStride
extends RefCounted
## O ritmo dos clipes de passo dos bichos de luta pela velocidade de verdade (relatório de
## 2026-12-09, A11: o goblin maltrapilho "desliza em pé"; ele veste o goblin escalado a 71% e o
## clipe tocava no ritmo do goblin inteiro, então o pé corria menos que o chão). Os clipes são no
## lugar: o pé de apoio corre para trás na velocidade em que o corpo andaria. Essa velocidade, no
## espaço do modelo sem escala, fica em SPEED_BY_CLIP (medida por tools_src/creature_stride.gd;
## test_creature_stride.gd confere que bate com os clipes), e o clipe toca na razão entre a
## velocidade do bicho e a do pé já na escala dele.

## Os modelos medidos: os glb de art/creatures que CreatureBody veste e o bandido.
const MODELS: Array[String] = [
	"res://art/creatures/boar/boar.glb",
	"res://art/creatures/slime/slime.glb",
	"res://art/creatures/slime_blob/slime_blob.glb",
	"res://art/creatures/wolf/wolf.glb",
	"res://art/creatures/goblin/goblin.glb",
	"res://features/mobs/bandit_model.tscn",
]
const GAIT_CLIPS: Array[StringName] = [&"Walk", &"Run", &"Guard_Walk", &"Guard_Run"]
## Velocidade do pé de apoio (m/s do modelo sem escala) por modelo e clipe, medida em 15/12/2026.
## Fora da tabela, o clipe toca no ritmo dele: a gosma pequena (slime_blob) e a corrida do slime
## grande pulam ou arrastam sem pé plantado, e a medida não diz nada (0,26 e 0,21 m/s).
const SPEED_BY_CLIP: Dictionary[String, Dictionary] = {
	"res://art/creatures/boar/boar.glb": {&"Walk": 0.999, &"Run": 6.376},
	"res://art/creatures/slime/slime.glb": {&"Walk": 1.497},
	"res://art/creatures/wolf/wolf.glb": {&"Walk": 1.397, &"Run": 7.643},
	"res://art/creatures/goblin/goblin.glb": {&"Walk": 1.291, &"Run": 4.973},
	"res://features/mobs/bandit_model.tscn":
	{&"Walk": 1.038, &"Run": 6.348, &"Guard_Walk": 1.038, &"Guard_Run": 6.348},
}
## O ritmo não sai disto: abaixo o bicho quase parado congelaria, acima o passo vira tremor.
const MIN_SPEED_SCALE: float = 0.5
const MAX_SPEED_SCALE: float = 2.0
## A medida: quadros por segundo, folga acima do pé mais baixo que ainda conta como apoio (m) e
## tamanho mínimo do passo para o clipe contar.
const SAMPLE_RATE: float = 60.0
const STANCE_HEIGHT: float = 0.03
const MIN_FOOT_SPEED: float = 0.05


## Ritmo do clipe clip do modelo model_path para o corpo andar a ground_speed com o modelo na escala
## model_scale (a do nó do modelo vezes a do bicho). Clipe sem medida toca no ritmo dele.
static func speed_scale_for(
	model_path: String, clip: StringName, ground_speed: float, model_scale: float
) -> float:
	var foot_speed: float = SPEED_BY_CLIP.get(model_path, {}).get(clip, 0.0) * model_scale

	if foot_speed <= 0.0:
		return 1.0

	return clampf(ground_speed / foot_speed, MIN_SPEED_SCALE, MAX_SPEED_SCALE)


## Mede a velocidade do pé de apoio de clip (m/s no espaço de model, sem escala): a cada quadro o
## osso de ponta (sem filhos; a raiz fica sempre no chão) mais baixo é o pé no chão; conta a
## velocidade dele no chão enquanto fica até STANCE_HEIGHT acima do mais baixo do clipe e devolve a
## mediana. 0 se o clipe não anda.
static func measure(model: Node3D, player: AnimationPlayer, clip: StringName) -> float:
	var skeleton: Skeleton3D = _skeleton_of(model)
	var length: float = player.get_animation(clip).length
	var frames: int = maxi(int(length * SAMPLE_RATE), 2)
	var lows: Array[int] = []
	var heights: PackedFloat32Array = PackedFloat32Array()
	var speeds: PackedFloat32Array = PackedFloat32Array()
	var floor_height: float = INF
	var step: float = length / frames
	var to_model: Transform3D

	if skeleton == null:
		return 0.0

	to_model = _to_model(model, skeleton)

	player.play(clip)

	for frame in frames:
		var low: int = _lowest_bone(skeleton, to_model, player, step * frame)

		lows.append(low)
		heights.append(_bone_point(skeleton, to_model, low).y)
		floor_height = minf(floor_height, heights[frame])

	# O último quadro não conta: o seguinte seria o primeiro de novo, e o laço pode não fechar.
	for frame in frames - 1:
		if heights[frame] <= floor_height + STANCE_HEIGHT:
			speeds.append(
				_ground_speed(skeleton, to_model, player, lows[frame], step * frame, step)
			)

	player.stop()

	if speeds.is_empty():
		return 0.0

	speeds.sort()

	return speeds[speeds.size() / 2] if speeds[speeds.size() / 2] > MIN_FOOT_SPEED else 0.0


static func _skeleton_of(model: Node3D) -> Skeleton3D:
	var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)

	return found[0] as Skeleton3D if not found.is_empty() else null


## Do espaço do esqueleto ao da raiz do modelo, pelos nós do meio (vale fora da árvore também).
static func _to_model(model: Node3D, skeleton: Skeleton3D) -> Transform3D:
	var to_model: Transform3D = Transform3D.IDENTITY
	var node: Node3D = skeleton

	while node != model and node != null:
		to_model = node.transform * to_model
		node = node.get_parent() as Node3D

	return to_model


static func _lowest_bone(
	skeleton: Skeleton3D, to_model: Transform3D, player: AnimationPlayer, seconds: float
) -> int:
	var low: int = -1

	_pose_at(skeleton, player, seconds)

	for bone in skeleton.get_bone_count():
		if not skeleton.get_bone_children(bone).is_empty():
			continue

		if (
			low < 0
			or _bone_point(skeleton, to_model, bone).y < _bone_point(skeleton, to_model, low).y
		):
			low = bone

	return low


static func _ground_speed(
	skeleton: Skeleton3D,
	to_model: Transform3D,
	player: AnimationPlayer,
	bone: int,
	seconds: float,
	step: float
) -> float:
	var before: Vector3
	var after: Vector3

	_pose_at(skeleton, player, seconds)
	before = _bone_point(skeleton, to_model, bone)
	_pose_at(skeleton, player, seconds + step)
	after = _bone_point(skeleton, to_model, bone)

	return Vector2(after.x - before.x, after.z - before.z).length() / step


static func _pose_at(skeleton: Skeleton3D, player: AnimationPlayer, seconds: float) -> void:
	player.seek(seconds, true)
	skeleton.force_update_all_bone_transforms()


## Ponto do osso no espaço do modelo (to_model leva do esqueleto, que pode estar dentro de nós
## girados e escalados, até a raiz do modelo).
static func _bone_point(skeleton: Skeleton3D, to_model: Transform3D, bone: int) -> Vector3:
	return to_model * skeleton.get_bone_global_pose(bone).origin
