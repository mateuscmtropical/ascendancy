class_name KeepOpening
extends Node
## A obra da masmorra fechada (KeepHalls) com o jogo na tela: um passo por quadro, atrás do nome do
## lugar, para quem entra pela primeira vez (KeepDoor), ou da tela de carregamento, na demo
## (KeepVisit). Cada cômodo é visto uma vez por uma câmera daqui: a placa de vídeo aprende a
## desenhá-lo agora, e não quando o herói pisa nele. De uma vez só, a tela ficava preta e parada
## enquanto ela aprendia: 23 s numa placa de dois núcleos que já conhecia tudo, minutos na primeira
## vez (01/01). Filho dos salões que ergue; sai quando acaba.

## Os olhos da câmera, acima do piso do cômodo e para dentro da ponta dele (m).
const EYES: float = 2.6
const INSET: float = 1.5
## Quadros em cada ponta: no primeiro a câmera muda, no segundo o cômodo se desenha.
const FRAMES: int = 2
## No ensaio, atrás de onde o herói entra (m).
const BEHIND: Vector3 = Vector3(0.0, 1.6, 1.5)
## Quanto se espera a placa no fim, no máximo.
const QUIET_LIMIT_SECONDS: float = 20.0
## Quanto da linha é da obra; o resto é do ensaio.
const ERECTED_SHARE: float = 0.7

var _halls: KeepHalls
## Ouve de 0 a 1 quanto já foi; pode ser vazio.
var _on_progress: Callable
## Quantos passos da obra já foram, e quantos ela tem.
var _done: int = 0
var _steps: int = (
	KeepHalls.KITS.size() + LivingArmorModel.BODY_BY_ROLE.size() + HallsPlan.ROOMS.size() + 2
)
var _eye: Camera3D = Camera3D.new()
var _usual_eye: Camera3D


## halls: já na árvore, no lugar deles, e ainda vazios.
static func of(halls: KeepHalls, on_progress: Callable) -> KeepOpening:
	var opening: KeepOpening = KeepOpening.new()

	opening.name = "Opening"
	opening._halls = halls
	opening._on_progress = on_progress
	halls.add_child(opening)

	return opening


## Das peças à porta de saída. Espera-se por ele.
func erect(day_night: DayNightCycle) -> void:
	# A penumbra é de quem olha (GloomZone): com a câmera aqui, o sol de fora não entra no reflexo
	# que cada cômodo tira de si mesmo, uma vez só.
	_halls.gloom.day_night = day_night
	_open_eye()

	for path in KeepHalls.KITS:
		DungeonKit.of(path)
		await _finish_step()

	for role: String in LivingArmorModel.BODY_BY_ROLE:
		LivingArmorModel.prepare_role_shell(role)
		await _finish_step()

	_halls.gather()

	while day_night != null and _halls.gloom.amount < 1.0:
		await get_tree().process_frame

	await _finish_step()

	for title in HallsPlan.ROOMS:
		_halls.build_room(title)
		await _look_along(title, 1.0)
		await _look_along(title, -1.0)
		_halls.rooms[title].show_while(false)
		await _finish_step()

	_halls.furnish()
	await _finish_step()


## O ensaio das lutas (KeepRehearsal), depois de o herói ser apresentado aos salões. Espera-se por
## ele: no fim a placa já sabe tudo.
func rehearse(combat: PlayerCombat) -> void:
	var stage: Node3D = KeepRehearsal.set_stage(_halls, HallsDressing.ENTRY)
	var parts: Array[Callable] = KeepRehearsal.parts_on(stage, combat)

	_halls.show_from(KeepHalls.FIRE_ROOM)
	_look(HallsDressing.ENTRY + BEHIND, HallsDressing.ENTRY + KeepHalls.LOOK_AHEAD)

	for index in parts.size():
		parts[index].call()
		_report(lerpf(ERECTED_SHARE, 1.0, float(index + 1) / parts.size()))
		await get_tree().process_frame

	await EffectPrewarm.after_drawing(get_tree())
	await EffectPrewarm.until_quiet(get_tree(), QUIET_LIMIT_SECONDS)
	# Quem entra pela primeira vez já está aqui; na demo, ele ainda está lá fora.
	_halls.show_from(_halls.here())
	_close_eye()
	queue_free()


func _finish_step() -> void:
	_done += 1
	_report(ERECTED_SHARE * _done / _steps)
	await get_tree().process_frame


func _report(share: float) -> void:
	if _on_progress.is_valid():
		_on_progress.call(share)


## De onde a câmera vê o cômodo title e para onde olha: de uma ponta à outra, pelo comprido.
static func ends_of(title: String, way: float) -> Array[Vector3]:
	var box: AABB = HallsPlan.box_of(title)
	var middle: Vector3 = box.get_center()
	var reach: Vector3 = (
		Vector3(box.size.x * 0.5 - INSET, 0.0, 0.0)
		if box.size.x > box.size.z
		else Vector3(0.0, 0.0, box.size.z * 0.5 - INSET)
	)

	middle.y = HallsPlan.ROOMS[title]["level"] + EYES

	return [middle + reach * way, middle - reach * way]


## Das duas pontas: o que está atrás da câmera não se desenha.
func _look_along(title: String, way: float) -> void:
	_look.callv(ends_of(title, way))

	for _frame in FRAMES:
		await get_tree().process_frame


## De from para at, na planta dos salões.
func _look(from: Vector3, at: Vector3) -> void:
	_eye.look_at_from_position(_halls.to_global(from), _halls.to_global(at))


## Com o alcance da câmera do herói: é dela que a penumbra se lembra ao encurtar a vista
## (KeepGloom).
func _open_eye() -> void:
	_usual_eye = get_viewport().get_camera_3d()

	if _usual_eye != null:
		_eye.far = _usual_eye.far
		_eye.fov = _usual_eye.fov

	_halls.add_child(_eye)
	_eye.make_current()


func _close_eye() -> void:
	if is_instance_valid(_usual_eye):
		_usual_eye.make_current()

	_eye.queue_free()
