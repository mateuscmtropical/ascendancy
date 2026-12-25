class_name FarmBees
extends MultiMeshInstance3D
## As abelhas de uma casa de colmeias na lavanda (WaysidePlan, tipo bees): de dia vão e vêm dos
## cortiços às flores. Quem passa devagar, elas deixam em paz; quem corre no meio delas leva o
## enxame atrás por uns segundos, e uma ferroada de vez em quando, que nunca derruba ninguém. Os
## daqui avisam: ande devagar. Referências: as abelhas de Zelda Breath of the Wild (perseguem e
## largam) e as de Red Dead Redemption 2. Sem zumbido: som gravado depende do dono. Números do
## Claude.

signal roused

const SHADER: Shader = preload("res://art/shaders/bee.gdshader")
const COUNT: int = 110
const SIZE: float = 0.055
## As casas do voo: em volta dos cortiços, à altura das bocas e das flores.
const HOME_HALF: Vector3 = Vector3(7.0, 0.8, 3.4)
const HOME_MIDDLE: Vector3 = Vector3(0.0, 1.25, 1.2)
## Correr (a corrida do herói é 5,2 m/s, o passo 1,6) a menos de tantos metros do meio as acorda.
const RUSH: float = 3.6
const EARSHOT: float = 7.0
const CHASE_SECONDS: float = 7.0
const CHASE_REACH: float = 26.0
const CHASE_SPEED: float = 6.0
const STING_REACH: float = 1.5
const STING_EVERY: float = 1.1
## Parte da vida cheia que cada ferroada leva; abaixo de SPARES não ferroa mais.
const STING: float = 0.015
const SPARES: float = 0.3
const HOME_SPEED: float = 3.5
const CALM_PER_SECOND: float = 0.6
const LOOK_SECONDS: float = 0.1
## A que altura do herói o enxame voa.
const CHEST_HEIGHT: float = 1.4
## O que diz quem cuida delas, um par por lugar.
const SAID: Array[Array] = [
	[
		"Walk. Do not run. They think running is an opinion.",
		"Take a jar from the painted house, if your hands are slow.",
	],
	[
		"Every hive has its own picture,\nso nobody goes home to the wrong mother.",
		"When the wall throws its shadow they all come in at once.\nYou could set a bell by it.",
	],
	[
		"The straw ones are my grandmother's. The painted ones are mine.\nThey do not speak.",
		"If you ran, keep running. They tire before you do.",
	],
	[
		"I tell them the news every morning.\nIt is bad luck not to. They did not like the bridge.",
		"Wax for the tower, honey for us,\nand the sting for people in a hurry.",
	],
]

var hero: Node3D
var day_night: DayNightCycle
## 0 calmas, 1 atrás de alguém.
var anger: float = 0.0

var _look: ShaderMaterial = ShaderMaterial.new()
var _chase_left: float = 0.0
var _sting_left: float = 0.0
var _look_left: float = 0.0
var _last_seen: Vector3 = Vector3.INF


func _init(listener: Node3D, cycle: DayNightCycle) -> void:
	name = "Bees"
	hero = listener
	day_night = cycle
	position = HOME_MIDDLE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 45.0
	_look.shader = SHADER
	material_override = _look
	multimesh = _swarm()


static func said(turn: int) -> Array:
	return SAID[turn % SAID.size()]


func is_awake() -> bool:
	return day_night == null or day_night.sunlight > ButterflySwarm.MIN_SUNLIGHT


func is_chasing() -> bool:
	return _chase_left > 0.0


func _physics_process(delta: float) -> void:
	_look_left -= delta

	if _look_left <= 0.0:
		watch(LOOK_SECONDS - _look_left)
		_look_left = LOOK_SECONDS

	if anger > 0.0 or is_chasing():
		_fly(delta)


## Olha o herói, seconds depois da última olhada: correu ali perto?
func watch(seconds: float) -> void:
	visible = is_awake()

	if not visible or hero == null or not hero.is_inside_tree():
		_last_seen = Vector3.INF
		return

	var here: Vector3 = hero.global_position
	var moved: Vector3 = here - _last_seen if _last_seen.is_finite() else Vector3.ZERO
	var speed: float = Vector2(moved.x, moved.z).length() / maxf(seconds, 0.001)

	_last_seen = here

	# Quem chega de viagem aparece longe de onde estava: não é corrida.
	if speed > RUSH and speed < 40.0 and here.distance_to(_home()) < EARSHOT:
		rouse()


func rouse() -> void:
	if not is_chasing():
		_sting_left = STING_EVERY
		roused.emit()

	_chase_left = CHASE_SECONDS


func _fly(delta: float) -> void:
	var goal: Vector3 = _home()
	var speed: float = HOME_SPEED

	_chase_left = maxf(_chase_left - delta, 0.0)

	if hero == null or not hero.is_inside_tree() or not visible:
		_chase_left = 0.0
	elif hero.global_position.distance_to(_home()) > CHASE_REACH:
		_chase_left = 0.0

	if is_chasing():
		goal = hero.global_position + Vector3.UP * CHEST_HEIGHT
		speed = CHASE_SPEED
		_sting(delta, goal)

	anger = move_toward(
		anger, float(is_chasing()), CALM_PER_SECOND * delta * (4.0 if is_chasing() else 1.0)
	)
	global_position = global_position.move_toward(goal, speed * delta)
	_look.set_shader_parameter(&"anger", anger)

	if anger <= 0.0:
		position = HOME_MIDDLE


func _sting(delta: float, chest: Vector3) -> void:
	var combat: PlayerCombat

	_sting_left -= delta

	if _sting_left > 0.0 or global_position.distance_to(chest) > STING_REACH:
		return

	_sting_left = STING_EVERY
	combat = hero.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if combat != null and combat.vitals.share(Vitals.Pool.HEALTH) > SPARES:
		combat.vitals.take_damage(combat.vitals.maximum(Vitals.Pool.HEALTH) * STING)


func _home() -> Vector3:
	return (get_parent() as Node3D).to_global(HOME_MIDDLE)


func _swarm() -> MultiMesh:
	var swarm: MultiMesh = MultiMesh.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var body: QuadMesh = QuadMesh.new()

	random.seed = COUNT
	body.size = Vector2.ONE * SIZE
	body.custom_aabb = AABB(HOME_HALF * -1.4, HOME_HALF * 2.8)
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.use_custom_data = true
	swarm.mesh = body
	swarm.instance_count = COUNT

	for index in COUNT:
		var home: Vector3 = (
			Vector3(random.randf(), random.randf(), random.randf()) * 2.0 - Vector3.ONE
		)

		home *= HOME_HALF
		swarm.set_instance_transform(index, Transform3D.IDENTITY)
		swarm.set_instance_custom_data(index, Color(home.x, home.y, home.z, random.randf()))

	return swarm
