class_name TavernGuest
extends Node3D
## Um freguês da taverna. Onde ele está só depende da hora (TavernSchedule.along): o caminho da
## rua até o assento é uma linha quebrada e a hora diz que fração dela já foi andada. Por isso a
## taverna cheia não guarda estado nenhum, e quem chega perto de noite já a encontra como devia
## estar. O corpo (CharacterModel, o mesmo dos moradores) só existe enquanto o jogador está perto;
## sentado, nada se mexe aqui além do ciclo da animação.

const CHARACTER_MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const WALK_ANIMATION: StringName = &"ual1/Walk"
const SIT_ENTER_ANIMATION: StringName = &"ual1/Sitting_Enter"
const WALK_SPEED: float = 1.3
## Velocidade que o passo da biblioteca cobre no ritmo 1 (a mesma do WalkingNpc).
const WALK_CLIP_SPEED: float = 1.03
const TURN_SPEED: float = 10.0
## Quem anda pela rua é visto de longe; quem já sentou, só de perto (as paredes escondem o resto).
const WALKING_SHOWN_DISTANCE: float = 110.0
const SEATED_SHOWN_DISTANCE: float = 45.0
const FIDGET_FIRST_SECONDS: float = 0.6
const FIDGET_GAP_SECONDS: Vector2 = Vector2(2.5, 6.0)

## Lugar na lista de TavernSeats: a noite chama os primeiros.
var slot: int = 0
var archetype: StringName = &"villager"
var group: StringName = &""
## O corpo (villager_male...): decide a voz que ele fala (TavernVoices).
var body: StringName = &"villager_male"
var body_scene: PackedScene
## O menestrel: o corpo nasce com um alaúde preso ao quadril e os braços nele (TavernLute).
var plays_lute: bool = false
var hair_color: Color = Color("4a3426")
var seat_animation: StringName = &"ual1/Sitting_Idle"
var seat_facing: float = 0.0
## Hora (progresso da noite, TavernSchedule) de estar sentado e de começar a sair.
var seated_at: float = TavernSchedule.SEATED_BY
var leaves_at: float = TavernSchedule.LEAVE_WINDOW.x
## Caminho da rua ao assento, no espaço do nó da taverna.
var path: PackedVector3Array = PackedVector3Array()
## Quão longe do caminho (0 a 1) ele está agora; negativo antes da primeira posição.
var along: float = -1.0

var _lengths: PackedFloat32Array = PackedFloat32Array()
var _model: CharacterModel
var _lute: TavernLute
var _was_walking: bool = false
var _is_seated: bool = false
var _poses: Dictionary[TavernSchedule.Phase, Callable] = {
	TavernSchedule.Phase.ARRIVING: _pose_walking.bind(false),
	TavernSchedule.Phase.LEAVING: _pose_walking.bind(true),
	TavernSchedule.Phase.INSIDE: _pose_seated,
}


func _ready() -> void:
	_lengths = lengths_of(path)
	visible = false


## Comprimento acumulado até cada ponto da linha quebrada (o primeiro é 0).
static func lengths_of(points: PackedVector3Array) -> PackedFloat32Array:
	var lengths: PackedFloat32Array = PackedFloat32Array([0.0])

	for index in range(1, points.size()):
		lengths.append(lengths[index - 1] + points[index - 1].distance_to(points[index]))

	return lengths


## Índice do trecho da linha onde a distância cai (o trecho vai de index a index + 1).
static func segment_at(lengths: PackedFloat32Array, distance: float) -> int:
	var index: int = lengths.bsearch(distance) - 1

	return clampi(index, 0, lengths.size() - 2)


static func point_at(
	points: PackedVector3Array, lengths: PackedFloat32Array, fraction: float
) -> Vector3:
	var distance: float = clampf(fraction, 0.0, 1.0) * lengths[-1]
	var index: int = segment_at(lengths, distance)
	var span: float = maxf(lengths[index + 1] - lengths[index], 0.001)

	return points[index].lerp(points[index + 1], (distance - lengths[index]) / span)


## Direção (giro em y) do trecho onde a fração cai, andando do começo para o fim.
static func heading_at(
	points: PackedVector3Array, lengths: PackedFloat32Array, fraction: float
) -> float:
	var index: int = segment_at(lengths, clampf(fraction, 0.0, 1.0) * lengths[-1])
	var direction: Vector3 = points[index + 1] - points[index]

	return atan2(direction.x, direction.z)


static func shown_distance_for(current: TavernSchedule.Phase) -> float:
	if current == TavernSchedule.Phase.INSIDE:
		return SEATED_SHOWN_DISTANCE

	return WALKING_SHOWN_DISTANCE


func walk_seconds() -> float:
	return _lengths[-1] / WALK_SPEED


## Duração de uma caminhada em fração do dia, para dias de real_seconds_per_day segundos.
func walk_span(real_seconds_per_day: float) -> float:
	return walk_seconds() / real_seconds_per_day


func has_model() -> bool:
	return _model != null


## O alaúde preso ao corpo (só o menestrel, e só com o corpo montado); sem ele, nulo.
func lute() -> TavernLute:
	return _lute


func phase(time_of_day: float, real_seconds_per_day: float) -> TavernSchedule.Phase:
	return TavernSchedule.phase_at(
		time_of_day, seated_at, leaves_at, walk_span(real_seconds_per_day)
	)


## Põe o freguês onde a hora manda. Convidado de fora (is_invited falso) ou longe do jogador
## (distance, em metros): sem corpo nenhum.
func update(
	time_of_day: float, real_seconds_per_day: float, is_invited: bool, distance: float
) -> void:
	if not is_invited:
		_leave_scene()
		return

	var progress: float = TavernSchedule.night_progress(time_of_day)
	var walked: float = TavernSchedule.along_at_progress(
		progress, seated_at, leaves_at, walk_span(real_seconds_per_day)
	)
	var current: TavernSchedule.Phase = TavernSchedule.phase_of(walked, progress > leaves_at)

	if current == TavernSchedule.Phase.AWAY or distance > shown_distance_for(current):
		_leave_scene()
		return

	if _is_seated and current == TavernSchedule.Phase.INSIDE:
		return

	along = walked
	visible = true
	_ensure_model()
	_poses[current].call(walked)


func _leave_scene() -> void:
	visible = false
	along = -1.0
	_was_walking = false
	_is_seated = false

	if _model != null:
		_model.queue_free()
		_model = null
		_lute = null


func _ensure_model() -> void:
	if _model != null:
		return

	_model = CHARACTER_MODEL_SCENE.instantiate()
	_model.fidget_seed = hash(name)
	_model.fidget_first_seconds = FIDGET_FIRST_SECONDS
	_model.fidget_gap_seconds = FIDGET_GAP_SECONDS
	_model.body_scene = body_scene
	_model.hair_color = hair_color
	_model.start_animation = seat_animation
	_model.start_offset_seconds = float(absi(hash(name)) % 100) / 10.0
	_model.uses_distance_detail = true
	add_child(_model)
	_stop_animating_off_screen()

	if plays_lute:
		_lute = TavernLute.equip(_model)


func _stop_animating_off_screen() -> void:
	var animation_culling: VisibleOnScreenEnabler3D = VisibleOnScreenEnabler3D.new()

	animation_culling.aabb = WalkingNpc.ANIMATION_CULLING_BOUNDS
	_model.add_child(animation_culling)


func _pose_walking(walked: float, is_leaving: bool) -> void:
	var heading: float = heading_at(path, _lengths, walked) + (PI if is_leaving else 0.0)
	var turn: float = TURN_SPEED * get_process_delta_time() if _was_walking else 1.0

	position = point_at(path, _lengths, walked)
	rotation.y = lerp_angle(rotation.y, heading, clampf(turn, 0.0, 1.0))

	if _lute != null:
		_lute.set_playing(false)

	if not _was_walking:
		_model.play_animation(WALK_ANIMATION)
		_model.pace_animation(WALK_SPEED / WALK_CLIP_SPEED)
		_model.set_talking(false)

	_was_walking = true
	_is_seated = false


func _pose_seated(_walked: float) -> void:
	var sits: bool = seat_animation.begins_with("ual1/Sitting")

	position = path[-1]
	rotation.y = seat_facing
	_model.set_talking(seat_animation.ends_with("Talking"))

	if _lute != null:
		_lute.set_playing(true)

	if _was_walking and sits:
		_model.play_animation_then(SIT_ENTER_ANIMATION, seat_animation)
	elif _was_walking:
		_model.play_animation(seat_animation)

	_was_walking = false
	_is_seated = true
