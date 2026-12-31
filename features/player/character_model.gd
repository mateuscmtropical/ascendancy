class_name CharacterModel
extends Node3D
## Visual de um personagem: corpo montado (art/characters) + animações no mesmo esqueleto
## (bibliotecas UAL e os golpes de tools_src/build_combat_animations.py) + rosto animado.

## O esqueleto acabou de assentar a pose do quadro, com todas as camadas (só o jogador): quem segue
## as mãos (hand_point) lê aqui, senão fica um quadro atrasado.
signal posed
## O corpo (esqueleto e malhas) acabou de ser montado, no começo ou na troca de personagem: quem
## prende coisas no esqueleto (PlayerOutfit) prende de novo.
signal body_built
## O clipe tocado até o fim (ou até to_seconds) e que não é ciclo.
signal clip_ended(clip: StringName)

## Camada de desenho do corpo: fora da 1, que os decalques do chão (queimado, cratera) pintam.
const BODY_LAYER: int = 2
const HAIR_MATERIAL_PREFIX: String = "MI_Hair"
# Cartões de cabelo têm dupla face; rugosidade baixa reflete o céu como mechas cinza-azuladas.
const HAIR_ROUGHNESS: float = 1.0
const SKELETON_PATH: NodePath = ^"Armature/Skeleton3D"
const BODY_NODE_NAME: StringName = &"Body"
const HAND_BONES: Array[StringName] = [&"hand_l", &"hand_r"]
const ANIMATION_BLEND_SECONDS: float = 0.2
## Tempo para o tronco e os braços voltarem à animação de baixo depois de um golpe em camada.
const UPPER_BODY_RELEASE_SECONDS: float = 0.12
## As poses UAL deixam a sola ~5 cm abaixo da origem; o corpo sobe para o pé pisar no chão.
const SOLE_LIFT: float = 0.05
## Detalhe pela distância à câmera (só moradores): até aqui o rosto anima.
const FACE_DETAIL_DISTANCE: float = 12.0
const FACE_DETAIL_DISTANCE_SQ: float = FACE_DETAIL_DISTANCE * FACE_DETAIL_DISTANCE
## Daqui em diante o corpo some (corte do próprio renderizador, com esmaecer) e a animação para.
const HIDE_DISTANCE: float = 80.0
const HIDE_FADE_MARGIN: float = 8.0
const HIDE_TOTAL_SQ: float = (HIDE_DISTANCE + HIDE_FADE_MARGIN) * (HIDE_DISTANCE + HIDE_FADE_MARGIN)
## Até a distância x (m) a animação avança a cada y segundos (0 = todo quadro). Esqueleto parado
## também poupa o skinning na GPU.
const ANIMATION_STEP_BY_DISTANCE: Array[Vector2] = [
	Vector2(15.0, 0.0),
	Vector2(35.0, 1.0 / 30.0),
	Vector2(HIDE_DISTANCE + HIDE_FADE_MARGIN, 1.0 / 15.0),
]
## Descansos de pé em que o corpo faz trejeitos (BodyAccents): conversa, banco e o Saci têm
## gestos próprios no clipe.
const FIDGET_ANIMATIONS: Dictionary[StringName, bool] = {
	&"ual1/Idle": true,
	&"ual2/Idle_FoldArms": true,
}

@export_group("Transições")
@export_range(0.08, 0.15, 0.01) var stance_blend: float = 0.12
@export_range(0.08, 0.15, 0.01) var upper_release: float = UPPER_BODY_RELEASE_SECONDS
@export_range(0.08, 0.15, 0.01) var idle_blend: float = 0.15
@export_range(0.08, 0.15, 0.01) var draw_blend: float = 0.12
@export_range(0.08, 0.15, 0.01) var attack_blend: float = 0.08
@export_range(0.08, 0.15, 0.01) var first_attack_blend: float = 0.12
@export_range(0.08, 0.15, 0.01) var dash_blend: float = 0.08
@export_range(0.08, 0.15, 0.01) var hit_blend: float = 0.1
@export_group("")
@export var body_scene: PackedScene
@export var hair_color: Color = Color("4a3426")
@export var start_animation: StringName = &"ual1/Idle"
@export var start_offset_seconds: float = 0.0
## Moradores: animação, rosto e corpo perdem detalhe com a distância. O jogador fica sempre cheio.
@export var uses_distance_detail: bool = false
## Trejeitos parado: semente (cada morador no seu ritmo), espera até o primeiro e entre um e
## outro (mínimo, máximo).
@export var fidget_seed: int = 0
@export var fidget_first_seconds: float = 4.0
@export var fidget_gap_seconds: Vector2 = Vector2(4.0, 8.0)
## Os trejeitos que este corpo faz parado.
var fidget_choices: Array[IdleGestures.Gesture] = IdleGestures.GESTURES

## The clip playing now keeps the whole body (the fall of the dead, getting up again): while held,
## no other owner (stance, roll, landing, spell, weapon draw) swaps, paces or layers over it.
var is_held: bool = false
## Knees bent by a gesture over the landing's (WeaponHands: drawing and sheathing),
## BodyAccents.knee_dip.
var gesture_dip: float = 0.0

## Turn (rad) of the body in a blow (BlowFlourish).
var flourish_yaw: float = 0.0

var _current_animation: StringName
var _pending_animation_seconds: float = 0.0
var _body: Node3D
var _skeleton: Skeleton3D
## Só existe em quem já deu golpe andando (o jogador); nasce no primeiro uso.
var _upper_body: UpperBodyOverlay
## Força das magias por cima de tudo (o jogador); nasce no primeiro uso.
var _tension: CastTension
## Trejeitos, cabeça na curva e joelho no pouso; nasce no primeiro uso (morador: só perto da
## câmera e enquanto há trejeito).
var _accents: BodyAccents
var _gestures: IdleGestures
var _soles: SoleLevel = SoleLevel.new()
## Onde cada mão está depois de todas as camadas de animação (a pose lida por script é a de antes
## dos modificadores: andando, o gesto no tronco não aparece nela).
var _hand_anchors: Dictionary[StringName, BoneAttachment3D] = {}

@onready var _animation_player: AnimationPlayer = $AnimationPlayer
@onready var _face: FaceAnimator = $FaceAnimator


func _ready() -> void:
	_current_animation = start_animation
	_animation_player.animation_finished.connect(clip_ended.emit)
	_animation_player.animation_started.connect(_stand_on_the_ground)
	set_process(uses_distance_detail)

	if uses_distance_detail:
		_animation_player.callback_mode_process = (
			AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		)
		# Espalha os passos dos moradores por quadros diferentes.
		_pending_animation_seconds = randf() * ANIMATION_STEP_BY_DISTANCE[-1].y

	if body_scene:
		_build_body()


func _process(delta: float) -> void:
	var distance_sq: float = _distance_squared_to_camera()
	var step_seconds: float

	_face.set_detailed(distance_sq < FACE_DETAIL_DISTANCE_SQ)

	if distance_sq >= HIDE_TOTAL_SQ:
		_update_idle_accents(false)

		return

	step_seconds = animation_step_for(sqrt(distance_sq))
	_update_idle_accents(step_seconds == 0.0)
	_pending_animation_seconds += delta

	if _pending_animation_seconds < step_seconds:
		return

	# Clipe acabado: avançar não muda a pose e refaz a lista de trilhas (3,7 ms por pessoa).
	if _animation_player.is_playing():
		_animation_player.advance(_pending_animation_seconds)

	_pending_animation_seconds = 0.0


## Intervalo entre passos da animação a esta distância da câmera; INF = escondido, não anima.
static func animation_step_for(distance: float) -> float:
	for reach in ANIMATION_STEP_BY_DISTANCE:
		if distance < reach.x:
			return reach.y

	return INF


func set_body(new_body_scene: PackedScene, new_hair_color: Color) -> void:
	var old_body: Node = get_node_or_null(NodePath(BODY_NODE_NAME))

	body_scene = new_body_scene
	hair_color = new_hair_color

	# As camadas e as âncoras das mãos moram no esqueleto antigo e vão embora com ele.
	_skeleton = null
	_upper_body = null
	_tension = null
	_accents = null
	_hand_anchors.clear()

	if old_body:
		remove_child(old_body)
		old_body.queue_free()

	_build_body()


## blend_seconds menor que o padrão serve para golpes, que não podem amolecer na entrada.
## from_seconds entra no meio do clipe (golpe que já vinha tocando); to_seconds acaba antes
## do fim dele (o ajoelhado que não se levanta).
func play_animation(
	animation_name: StringName,
	speed: float = 1.0,
	blend_seconds: float = ANIMATION_BLEND_SECONDS,
	from_seconds: float = 0.0,
	to_seconds: float = 0.0
) -> void:
	if is_held:
		return

	_current_animation = animation_name
	_stop_fidgets_off_rest()
	_animation_player.speed_scale = 1.0

	if to_seconds > 0.0:
		_animation_player.play_section(
			animation_name, from_seconds, to_seconds, blend_seconds, speed
		)

		return

	_animation_player.play(animation_name, blend_seconds, speed)

	if from_seconds > 0.0:
		_animation_player.seek(from_seconds)


## Entra em animation_name sem mexer no ritmo do clipe que sai: o passo que vinha freando não
## acelera durante a mistura (balançaria a cabeça para trás no fim da freada). A nova toca no
## próprio ritmo, a partir de from_seconds, e a mistura dura blend_seconds de verdade (o
## AnimationPlayer conta a mistura no ritmo do speed_scale).
func settle_into(animation_name: StringName, blend_seconds: float, from_seconds: float) -> void:
	var pace: float = maxf(_animation_player.speed_scale, 0.01)

	if is_held:
		return

	_current_animation = animation_name
	_stop_fidgets_off_rest()
	_animation_player.play(animation_name, blend_seconds * pace, 1.0 / pace)
	_animation_player.seek(from_seconds)


## Ritmo do ciclo que está tocando: a passada acompanha a velocidade real do corpo. Vale até a
## próxima troca de animação.
func pace_animation(pace: float) -> void:
	if not is_held:
		_animation_player.speed_scale = pace


## A animação que o corpo todo toca agora (ou vai tocar, depois de um trecho único).
func current_animation() -> StringName:
	return _current_animation


## Duração do clipe, em segundos de clipe.
func animation_length(animation_name: StringName) -> float:
	return _animation_player.get_animation(animation_name).length


## Toca um clipe só da cintura para cima, por cima da animação do corpo (soco andando).
## Com from_still_body o clipe parte dos braços parados onde o passo os deixou agora
## (UpperBodyOverlay.play).
func play_upper_body(
	animation_name: StringName,
	speed: float,
	blend_seconds: float,
	from_seconds: float = 0.0,
	from_still_body: bool = false
) -> void:
	var clip: Animation = _animation_player.get_animation(animation_name)

	if is_held:
		return

	if _upper_body == null:
		_upper_body = UpperBodyOverlay.new()
		_body.get_node(SKELETON_PATH).add_child(_upper_body)

	_upper_body.play(clip, speed, blend_seconds, from_seconds, from_still_body)
	_keep_layers_in_order()


## O tronco toca este clipe agora, por cima do corpo.
func is_upper_body_playing(animation_name: StringName) -> bool:
	var clip: Animation = _animation_player.get_animation(animation_name)

	return _upper_body != null and _upper_body.clip() == clip


func stop_upper_body() -> void:
	if _upper_body != null:
		_upper_body.stop(upper_release)


## Peso do corpo por cima da animação: a inclinação a partir dos pés (lean: x = para a frente,
## y = para a esquerda, em rad), a altura esticada (>0) ou amassada (<0) mantendo o volume, os
## joelhos no pouso e a cabeça na curva. Parado no descanso, os trejeitos podem tocar.
func set_sway(sway: BodySway) -> void:
	var height: float = 1.0 + sway.stretch
	var width: float = 1.0 / sqrt(height)
	var tilt: Basis = Basis.from_euler(Vector3(sway.lean.x, 0.0, -sway.lean.y) * sway.body_share)
	var accents: BodyAccents = body_accents()

	_body.basis = (
		tilt * Basis(Vector3.UP, flourish_yaw) * Basis.from_scale(Vector3(width, height, width))
	)
	accents.knee_dip = sway.dip + gesture_dip
	accents.head_lead = sway.head_turn
	accents.is_still = _is_resting() and sway.is_settled()


## O esqueleto do corpo atual (troca junto com o corpo em set_body).
func skeleton() -> Skeleton3D:
	return _skeleton if _skeleton != null else _body.get_node(SKELETON_PATH) as Skeleton3D


## Os trejeitos por cima das camadas de golpe, antes da força das magias.
func body_accents() -> BodyAccents:
	if _accents != null:
		return _accents

	if _gestures == null:
		_gestures = IdleGestures.new(fidget_seed, fidget_first_seconds, fidget_gap_seconds)
		_gestures.choices = fidget_choices

	_accents = BodyAccents.new()
	_accents.gestures = _gestures
	_body.get_node(SKELETON_PATH).add_child(_accents)
	_keep_layers_in_order()

	return _accents


## Expressão do rosto; com hold_seconds ela passa e o rosto volta à de descanso.
func show_expression(expression: FaceAnimator.Mood, hold_seconds: float = 0.0) -> void:
	_face.show_expression(expression, hold_seconds)


## Expressão para onde o rosto volta sozinho (neutra na cidade, concentrada em guarda).
func rest_expression(expression: FaceAnimator.Mood) -> void:
	_face.resting_expression = expression
	_face.show_expression(expression)


## Falando, o rosto mexe a boca em sílabas até mandar parar.
func set_talking(is_talking: bool) -> void:
	_face.is_talking = is_talking


## Onde a animação atual está no próprio ciclo, em segundos.
func animation_seconds() -> float:
	return _animation_player.current_animation_position


## Onde a animação atual está no próprio ciclo, de 0 a 1.
func animation_phase() -> float:
	var length: float = _animation_player.current_animation_length

	return _animation_player.current_animation_position / maxf(length, 0.001)


## Onde a mão hand_bone está no mundo, com todas as camadas de animação (gesto no tronco andando).
func hand_point(hand_bone: StringName) -> Vector3:
	var anchor: BoneAttachment3D = _hand_anchors.get(hand_bone)

	if anchor == null:
		anchor = _add_hand_anchor(hand_bone)

	return anchor.global_position


## A força das magias no corpo (ombros, tremor, coice), sempre por cima das outras camadas.
func cast_tension() -> CastTension:
	if _tension == null:
		_tension = CastTension.new()
		_body.get_node(SKELETON_PATH).add_child(_tension)

	_keep_layers_in_order()

	return _tension


## Toca um trecho único (impulso, aterrissagem) e emenda no ciclo seguinte; next_blend_seconds,
## quando o trecho não acaba na pose em que o ciclo começa.
func play_animation_then(
	first_animation: StringName,
	next_animation: StringName,
	first_speed: float = 1.0,
	blend_seconds: float = ANIMATION_BLEND_SECONDS,
	from_seconds: float = 0.0,
	next_blend_seconds: float = 0.0
) -> void:
	if is_held:
		return

	_current_animation = next_animation
	_stop_fidgets_off_rest()
	_animation_player.speed_scale = 1.0
	_animation_player.set_blend_time(first_animation, next_animation, next_blend_seconds)
	_animation_player.play(first_animation, blend_seconds, first_speed)
	_animation_player.seek(from_seconds)
	_animation_player.queue(next_animation)


func _build_body() -> void:
	var body: Node3D = body_scene.instantiate()

	body.name = BODY_NODE_NAME
	body.position.y = _soles.lift
	add_child(body)
	_body = body
	_skeleton = body.get_node(SKELETON_PATH) as Skeleton3D

	for part: VisualInstance3D in body.find_children("*", "VisualInstance3D", true, false):
		part.layers = BODY_LAYER

	_tint_hair(_skeleton)

	if uses_distance_detail:
		_hide_from_afar(body)

	_face.bind(_skeleton)

	if not uses_distance_detail:
		for hand_bone in HAND_BONES:
			_add_hand_anchor(hand_bone)

		# Depois das âncoras: elas se movem no mesmo sinal e chegam primeiro.
		_skeleton.skeleton_updated.connect(posed.emit)

	for library in _animation_player.get_animation_library_list():
		WholeClips.complete(_animation_player.get_animation_library(library), _skeleton)

	_animation_player.clear_caches()
	_animation_player.play(_current_animation)
	_animation_player.seek(start_offset_seconds, true)
	body_built.emit()


func _stand_on_the_ground(clip: StringName) -> void:
	_soles.follow(_body, skeleton(), clip, _animation_player.get_animation(clip))


func _add_hand_anchor(hand_bone: StringName) -> BoneAttachment3D:
	var skeleton: Skeleton3D = _body.get_node(SKELETON_PATH)
	var anchor: BoneAttachment3D = BoneAttachment3D.new()

	anchor.bone_name = hand_bone
	skeleton.add_child(anchor)
	anchor.global_transform = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(hand_bone))
	)
	_hand_anchors[hand_bone] = anchor

	return anchor


## Os modificadores do esqueleto rodam na ordem dos filhos: tronco em camada, trejeitos e por
## último a força; as pernas (HeroFeet) vêm antes de todos.
func _keep_layers_in_order() -> void:
	if _tension != null:
		_tension.get_parent().move_child(_tension, -1)

	# Logo antes da força (ou por último sem ela); já no lugar, move_child não faz nada.
	if _accents != null:
		_accents.get_parent().move_child(_accents, _tension.get_index() - 1 if _tension else -1)


## Parado no descanso de pé, sem golpe nem magia por cima.
func _is_resting() -> bool:
	var is_layered: bool = (
		(_upper_body != null and _upper_body.active) or (_tension != null and _tension.active)
	)

	return FIDGET_ANIMATIONS.has(_current_animation) and not is_layered


## Saiu do descanso (montou, voou, lançou): o trejeito sai já, sem esperar o próximo set_sway,
## que montado ou voando nem vem.
func _stop_fidgets_off_rest() -> void:
	if _accents != null and not FIDGET_ANIMATIONS.has(_current_animation):
		_accents.is_still = false


## Morador: o modificador faz o esqueleto refazer a pose todo quadro, então só existe perto da
## câmera (onde a animação já anda a cada quadro) e enquanto há descanso ou trejeito saindo.
func _update_idle_accents(is_near: bool) -> void:
	var is_idling: bool = FIDGET_ANIMATIONS.has(_current_animation)
	var is_needed: bool = (
		is_near and (is_idling or (_accents != null and not _accents.is_at_rest()))
	)

	if is_needed and _accents == null:
		body_accents()
		_gestures.rest()

	if is_needed:
		_accents.is_still = is_idling

		return

	if _accents != null:
		_accents.queue_free()
		_accents = null


func _tint_hair(skeleton: Skeleton3D) -> void:
	var hair_meshes: Array[MeshInstance3D] = []

	for child in skeleton.get_children():
		if child is MeshInstance3D and _is_hair_mesh(child):
			hair_meshes.append(child)

	for hair_mesh in hair_meshes:
		var tinted_material: StandardMaterial3D = hair_mesh.mesh.surface_get_material(0).duplicate()

		tinted_material.albedo_color = hair_color
		tinted_material.roughness = HAIR_ROUGHNESS
		hair_mesh.set_surface_override_material(0, tinted_material)


## Sem câmera (testes) conta como perto: detalhe cheio.
func _distance_squared_to_camera() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera == null:
		return 0.0

	return camera.global_position.distance_squared_to(global_position)


func _hide_from_afar(body: Node) -> void:
	var meshes: Array[Node] = body.find_children("*", "GeometryInstance3D", true, false)

	for mesh in meshes:
		hide_from_afar(mesh as GeometryInstance3D)


## Some à distância em que o corpo de um morador some (roupa e arma postas nele).
static func hide_from_afar(geometry: GeometryInstance3D) -> void:
	geometry.visibility_range_end = HIDE_DISTANCE
	geometry.visibility_range_end_margin = HIDE_FADE_MARGIN
	geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _is_hair_mesh(mesh_instance: MeshInstance3D) -> bool:
	var material: Material = mesh_instance.mesh.surface_get_material(0)

	return material.resource_name.begins_with(HAIR_MATERIAL_PREFIX)
