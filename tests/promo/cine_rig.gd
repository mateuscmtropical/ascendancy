class_name CineRig
extends Camera3D
## Câmera de cinema dos vídeos de divulgação que acompanha um alvo vivo (o jogador de verdade,
## a Mula) sem nunca ficar parada. Cada tomada chama play(move, subject); o "move" é um
## Dictionary com "mode" e os números do enquadramento, sempre no espaço do rumo do alvo
## (frente = para onde ele anda, ou para onde o corpo olha quando parado):
## - chase: atrás ("distance", "height"), olhando o alvo; "side" desloca para o lado.
## - lead: à frente dele, de costas para o caminho (ele vem na direção da lente).
## - side: travelling lateral ("distance" para o lado; "side" negativo = lado esquerdo).
## - orbit: gira em volta ("start_deg", "deg_per_second", "distance", "height").
## - crane: vai de "from" a "to" (Vector3 no espaço do rumo, x direita, y cima, z frente) em
##   "seconds" com ease, olhando o alvo; serve para grua, dolly-in e recuo.
## - rail: pontos do mundo ("points", Catmull-Rom) em "seconds", olhando o alvo ou, com
##   "rail_look_ahead", para onde o trilho vai.
## - over_shoulder: atrás e acima do ombro, olhando o que ela vê ("look_ahead" metros à frente
##   dela); "sweep" = Vector2(graus para cada lado, segundos de um lado ao outro) passeia o olhar.
## Comuns: "look_height" (onde mira no alvo), "fov_from"/"fov_to", "roll_deg", "lag" (tempo da
## mola crítica da posição; 0 = colada), "look_lag" (o mesmo para o ponto mirado, que assim não
## treme com o balanço do corpo), "aim" (Vector3 do mundo para olhar em vez do alvo),
## "aim_from"/"aim_to" (deslocamento do ponto mirado acima do alvo, de/para, com ease: sobe das
## mãos para o céu), "clearance" (metros mínimos acima do chão, com ground_height).
## Posição e mira seguem molas criticamente amortecidas (SmoothDamp): chegam macias, sem passar
## do ponto e sem quebra de velocidade (slow-in/slow-out em tudo, inclusive na troca de modo).
## A cada quadro testa se algo do mundo fica entre a lente e o alvo e conta em occluded_seconds
## (o diretor imprime por tomada para a conferência achar tronco ou parede na frente).

const DEFAULT_LAG: float = 0.35
const DEFAULT_LOOK_LAG: float = 0.18
const DEFAULT_LOOK_HEIGHT: float = 1.3
const DEFAULT_CLEARANCE: float = 0.6
const HEADING_RATE: float = 2.2
const MOVING_SPEED: float = 0.6
const OCCLUSION_MASK: int = 1
const OCCLUSION_MARGIN: float = 0.6
## Do volume de cada bloqueador sem colisão (árvore, palmeira e poste da vila) conta só o miolo
## (o tronco e o meio da copa), para a folha fina da beirada não contar como tapado.
const BLOCKER_CORE_SHARE: float = 0.45
const SUBJECT_HEIGHT: float = 1.75
const SHAKE_DECAY: float = 2.4
const SHAKE_OFFSET: float = 0.45
const SHAKE_FREQUENCY: Vector3 = Vector3(27.0, 33.0, 21.0)

var occluded_seconds: float = 0.0
## Menor e média da altura do alvo na tela (0..1) na tomada: alvo pequeno demais some no vídeo.
var smallest_screen_share: float = 1.0
var screen_share_total: float = 0.0
var screen_share_frames: int = 0
## Menor altura da lente sobre o chão na tomada (capim e flor na frente da lente abaixo de ~1 m).
var lowest_clearance: float = INF
## Bloqueador que anda (a mula solta): a caixa é refeita a cada quadro; vazio = nenhum.
var moving_blocker: Node3D
## Segundos tapados por nome do que tapou (o corpo com colisão ou o bloqueador da vila).
var occluders: Dictionary[String, float] = {}
## Altura do chão em (x, z) para o piso da lente; vazio = sem piso.
var ground_height: Callable

var _subject: Node3D
var _move: Dictionary = {}
var _elapsed: float = 0.0
var _heading_yaw: float = 0.0
var _last_subject_position: Vector3 = Vector3.ZERO
var _shake: float = 0.0
var _shake_time: float = 0.0
var _excluded: Array[RID] = []
var _blockers: Array[AABB] = []
var _blocker_names: PackedStringArray = []
var _velocity: Vector3 = Vector3.ZERO
## Velocidade do alvo, macia: a mola mira onde ele vai estar daqui a "lag" segundos, então a lente
## não fica para trás em galope ou voo (sem isso a distância cresceria com a velocidade).
var _subject_velocity: Vector3 = Vector3.ZERO
var _look_point: Vector3 = Vector3.ZERO
var _look_velocity: Vector3 = Vector3.ZERO
var _pose_by_mode: Dictionary[String, Callable] = {
	"chase": _chase_pose,
	"lead": _lead_pose,
	"side": _side_pose,
	"orbit": _orbit_pose,
	"crane": _crane_pose,
	"rail": _rail_pose,
	"over_shoulder": _over_shoulder_pose,
}


## Começa uma tomada (corte seco): a lente já nasce no lugar certo, parada.
func play(move: Dictionary, subject: Node3D, facing_yaw: float) -> void:
	_subject = null
	blend_to(move, subject, facing_yaw)
	occluded_seconds = 0.0
	occluders.clear()
	smallest_screen_share = 1.0
	lowest_clearance = INF
	screen_share_total = 0.0
	screen_share_frames = 0
	fov = move.get("fov_from", move.get("fov", 50.0))
	global_position = _floored(_wanted_position())
	_velocity = Vector3.ZERO
	_subject_velocity = Vector3.ZERO
	_look_point = _look_target()
	_look_velocity = Vector3.ZERO
	_look_at_point()


## Troca de movimento dentro da mesma tomada: as molas levam a lente macia até o novo; o rumo
## continua o de agora (a não ser com "keep_heading": false ou outro alvo).
func blend_to(move: Dictionary, subject: Node3D, facing_yaw: float) -> void:
	var is_new_subject: bool = subject != _subject

	_move = move
	_subject = subject
	_elapsed = 0.0
	_last_subject_position = subject.global_position

	if is_new_subject or not move.get("keep_heading", true):
		_heading_yaw = facing_yaw


## Corpos que a checagem de oclusão ignora (o próprio jogador, a Mula).
func exclude_from_occlusion(body_rids: Array[RID]) -> void:
	_excluded = body_rids


## Caixas (no mundo) do que tapa sem ter colisão: o miolo do volume desenhado de cada nó.
func add_blockers(nodes: Array[Node]) -> void:
	for node in nodes:
		var box: AABB = _drawn_box_of(node)

		if box.size.length() > 0.0:
			_blockers.append(_core_of(box))
			_blocker_names.append(node.name)


func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.0)


func advance(delta: float) -> void:
	var lag: float = _move.get("lag", DEFAULT_LAG)
	var look_lag: float = _move.get("look_lag", DEFAULT_LOOK_LAG)
	var wanted: Vector3
	var moved: PackedVector3Array
	var looked: PackedVector3Array

	if _subject == null or _move.is_empty():
		return

	_elapsed += delta
	_track_subject_velocity(delta)
	_follow_heading(delta)
	wanted = _floored(_wanted_position() + _lead_offset(lag))
	moved = _smooth_damp(global_position, wanted, _velocity, lag, delta)
	looked = _smooth_damp(
		_look_point, _look_target() + _lead_offset(look_lag), _look_velocity, look_lag, delta
	)
	# A mola atrasa a lente atrás do alvo: numa crista ela cortaria o morro sem o chão de novo aqui.
	global_position = _floored(moved[0])
	_velocity = moved[1]
	_look_point = looked[0]
	_look_velocity = looked[1]
	fov = lerpf(
		_move.get("fov_from", fov),
		_move.get("fov_to", _move.get("fov_from", fov)),
		smoothstep(0.0, 1.0, _progress())
	)
	_look_at_point()
	_apply_shake(delta)
	_count_occlusion(delta)
	_measure_screen_share()
	_measure_clearance()


## Mola criticamente amortecida (SmoothDamp, Game Programming Gems 4): segue sem passar do
## ponto e sem quebra de velocidade. Devolve [posição nova, velocidade nova]; lag 0 cola.
static func _smooth_damp(
	current: Vector3, target: Vector3, velocity: Vector3, lag: float, delta: float
) -> PackedVector3Array:
	var omega: float = 2.0 / maxf(lag, 0.001)
	var x: float = omega * delta
	var decay: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change: Vector3 = current - target
	var temp: Vector3 = (velocity + omega * change) * delta

	if lag <= 0.0:
		return PackedVector3Array([target, Vector3.ZERO])

	return PackedVector3Array([target + (change + temp) * decay, (velocity - omega * temp) * decay])


func _floored(point: Vector3) -> Vector3:
	var ground: float

	if not ground_height.is_valid():
		return point

	ground = ground_height.call(point.x, point.z)

	if not is_finite(ground):
		return point

	point.y = maxf(point.y, ground + _move.get("clearance", DEFAULT_CLEARANCE))

	return point


func _progress() -> float:
	return clampf(_elapsed / maxf(_move.get("seconds", 1.0), 0.01), 0.0, 1.0)


func _track_subject_velocity(delta: float) -> void:
	var travel: Vector3 = _subject.global_position - _last_subject_position
	var velocity_now: Vector3 = travel / maxf(delta, 0.0001)

	_subject_velocity = _subject_velocity.lerp(velocity_now, minf(1.0, 6.0 * delta))


## Quanto à frente do alvo mirar para a mola chegar junto (trilho é do mundo: sem avanço).
func _lead_offset(lag: float) -> Vector3:
	if _move.get("mode", "chase") == "rail":
		return Vector3.ZERO

	return _subject_velocity * lag


## Rumo do alvo: a direção em que ele anda, macia; parado, fica no último.
func _follow_heading(delta: float) -> void:
	var travel: Vector3 = _subject.global_position - _last_subject_position
	var speed: float = Vector2(travel.x, travel.z).length() / maxf(delta, 0.0001)
	var travel_yaw: float = atan2(travel.x, travel.z)

	_last_subject_position = _subject.global_position

	if speed < MOVING_SPEED or _move.get("hold_heading", false):
		return

	_heading_yaw += angle_difference(_heading_yaw, travel_yaw) * minf(1.0, HEADING_RATE * delta)


func _wanted_position() -> Vector3:
	var pose: Callable = _pose_by_mode[_move.get("mode", "chase")]

	return pose.call()


func _heading_basis() -> Basis:
	return Basis(Vector3.UP, _heading_yaw)


## Ponto no espaço do rumo do alvo (x direita, y cima, z frente) para o mundo.
func _from_heading(local: Vector3) -> Vector3:
	var right_flipped: Vector3 = Vector3(-local.x, local.y, local.z)

	return _subject.global_position + _heading_basis() * right_flipped


func _chase_pose() -> Vector3:
	var local: Vector3 = Vector3(
		_move.get("side", 0.0), _move.get("height", 2.2), -_move.get("distance", 5.0)
	)

	return _from_heading(local)


func _lead_pose() -> Vector3:
	var local: Vector3 = Vector3(
		_move.get("side", 0.0), _move.get("height", 1.6), _move.get("distance", 5.0)
	)

	return _from_heading(local)


func _side_pose() -> Vector3:
	var local: Vector3 = Vector3(
		_move.get("side", 5.0), _move.get("height", 1.4), _move.get("ahead", 0.0)
	)

	return _from_heading(local)


func _orbit_pose() -> Vector3:
	var angle: float = deg_to_rad(
		_move.get("start_deg", 0.0) + _move.get("deg_per_second", 20.0) * _elapsed
	)
	var distance: float = _move.get("distance", 5.0)
	var local: Vector3 = Vector3(
		sin(angle) * distance, _move.get("height", 1.8), -cos(angle) * distance
	)

	return _from_heading(local)


func _crane_pose() -> Vector3:
	var eased: float = smoothstep(0.0, 1.0, _progress())
	var local: Vector3 = (_move["from"] as Vector3).lerp(_move["to"] as Vector3, eased)

	return _from_heading(local)


func _over_shoulder_pose() -> Vector3:
	var local: Vector3 = Vector3(
		_move.get("side", 0.7), _move.get("height", 2.0), -_move.get("distance", 3.2)
	)

	return _from_heading(local)


func _rail_pose() -> Vector3:
	var points: Array = _move["points"]
	var spans: int = points.size() - 1
	var along: float = smoothstep(0.0, 1.0, _progress()) * spans
	var span: int = mini(int(along), spans - 1)
	var share: float = along - span
	var before: Vector3 = points[maxi(span - 1, 0)]
	var start: Vector3 = points[span]
	var end: Vector3 = points[span + 1]
	var after: Vector3 = points[mini(span + 2, spans)]

	return _catmull_rom(before, start, end, after, share)


static func _catmull_rom(
	before: Vector3, start: Vector3, end: Vector3, after: Vector3, share: float
) -> Vector3:
	var squared: float = share * share
	var cubed: float = squared * share

	return (
		0.5
		* (
			2.0 * start
			+ (end - before) * share
			+ (2.0 * before - 5.0 * start + 4.0 * end - after) * squared
			+ (3.0 * start - before - 3.0 * end + after) * cubed
		)
	)


func _look_target() -> Vector3:
	var lift: Vector3 = Vector3.UP * _move.get("look_height", DEFAULT_LOOK_HEIGHT)
	var eased: float = smoothstep(0.0, 1.0, _progress())

	if _move.has("aim_from"):
		lift = (_move["aim_from"] as Vector3).lerp(_move.get("aim_to", _move["aim_from"]), eased)
		lift = _heading_basis() * Vector3(-lift.x, lift.y, lift.z)

	if _move.has("aim"):
		return _move["aim"]

	if _move.get("mode", "") == "over_shoulder":
		return _shoulder_look_target(lift)

	if _move.get("rail_look_ahead", false):
		return global_position + (_wanted_position() - global_position).normalized() * 50.0

	return _subject.global_position + lift


## O que ela vê: um ponto à frente dela, balançando para os lados com "sweep".
func _shoulder_look_target(lift: Vector3) -> Vector3:
	var ahead: float = _move.get("look_ahead", 30.0)
	var sweep: Vector2 = _move.get("sweep", Vector2.ZERO)
	var swing: float = 0.0
	var direction: Vector3

	if sweep.y > 0.0:
		swing = deg_to_rad(sweep.x) * sin(_elapsed / sweep.y * PI)

	direction = Basis(Vector3.UP, _heading_yaw + swing) * Vector3.BACK

	return _subject.global_position + lift + direction * ahead


func _look_at_point() -> void:
	var target: Vector3 = _look_point

	if global_position.distance_to(target) < 0.05:
		return

	look_at(target, Vector3.UP)
	rotate_object_local(Vector3.FORWARD, deg_to_rad(_move.get("roll_deg", 0.0)))


func _apply_shake(delta: float) -> void:
	var strength: float

	h_offset = 0.0
	v_offset = 0.0

	if _shake <= 0.0:
		return

	_shake_time += delta
	_shake = maxf(_shake - SHAKE_DECAY * delta, 0.0)
	strength = _shake * _shake * SHAKE_OFFSET
	h_offset = sin(_shake_time * SHAKE_FREQUENCY.x) * strength
	v_offset = sin(_shake_time * SHAKE_FREQUENCY.y) * strength


## Raio da lente até o peito do alvo: bater em algo do mundo antes dele conta como tapado.
func _count_occlusion(delta: float) -> void:
	var target: Vector3 = _subject.global_position + Vector3.UP * DEFAULT_LOOK_HEIGHT
	var from: Vector3 = global_position
	var direction: Vector3 = target - from
	var query: PhysicsRayQueryParameters3D
	var hit: Dictionary

	if direction.length() <= OCCLUSION_MARGIN * 2.0:
		return

	query = PhysicsRayQueryParameters3D.create(
		from, target - direction.normalized() * OCCLUSION_MARGIN, OCCLUSION_MASK, _excluded
	)
	hit = get_world_3d().direct_space_state.intersect_ray(query)

	var blocker: String = (
		str((hit["collider"] as Node).name)
		if not hit.is_empty()
		else _blocker_between(from, target - direction.normalized() * OCCLUSION_MARGIN)
	)

	if blocker.is_empty():
		return

	occluded_seconds += delta
	occluders[blocker] = occluders.get(blocker, 0.0) + delta


func _blocker_between(from: Vector3, to: Vector3) -> String:
	if (
		moving_blocker != null
		and _drawn_box_of(moving_blocker, "MeshInstance3D").intersects_segment(from, to)
	):
		return moving_blocker.name

	for index in _blockers.size():
		if _blockers[index].intersects_segment(from, to):
			return _blocker_names[index]

	return ""


## Altura dos pés à cabeça do alvo projetada na tela, em fração da altura da imagem.
func _measure_screen_share() -> void:
	var feet: Vector3 = _subject.global_position
	var head: Vector3 = feet + Vector3.UP * SUBJECT_HEIGHT
	var image_height: float = get_viewport().get_visible_rect().size.y
	var share: float

	if is_position_behind(feet) or is_position_behind(head) or image_height <= 0.0:
		return

	share = absf(unproject_position(feet).y - unproject_position(head).y) / image_height
	smallest_screen_share = minf(smallest_screen_share, share)
	screen_share_total += share
	screen_share_frames += 1


func _measure_clearance() -> void:
	if ground_height.is_valid():
		lowest_clearance = minf(
			lowest_clearance,
			global_position.y - ground_height.call(global_position.x, global_position.z)
		)


static func _drawn_box_of(node: Node, kind: String = "GeometryInstance3D") -> AABB:
	var box: AABB = AABB()
	var has_box: bool = false

	# Só geometria: a caixa de uma luz (o poste) é o alcance dela, não o que tapa.
	for visual in node.find_children("*", kind, true, false):
		var drawn: GeometryInstance3D = visual as GeometryInstance3D
		var world_box: AABB = drawn.global_transform * drawn.get_aabb()

		box = box.merge(world_box) if has_box else world_box
		has_box = true

	return box


static func _core_of(box: AABB) -> AABB:
	var center: Vector3 = box.get_center()
	var core_size: Vector3 = Vector3(
		box.size.x * BLOCKER_CORE_SHARE, box.size.y, box.size.z * BLOCKER_CORE_SHARE
	)

	return AABB(center - core_size * 0.5, core_size)
