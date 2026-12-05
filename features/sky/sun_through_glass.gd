class_name SunThroughGlass
extends SpotLight3D
## Sol atravessando um vitral: a spot fica no vitral e aponta para onde a luz do sol viaja, então a
## mancha colorida (projetor = desenho do vitral) anda pelo piso com a hora do dia. Acende só com o
## sol acima do horizonte e do lado de fora do vitral; de noite e no eclipse apaga. Com a câmera
## longe demais para a mancha se ver, fica como está e acerta de uma vez quando ela volta: a vila
## inteira não paga por ela a cada quadro lá fora no mundo.

## Quanto a luz precisa entrar de frente no vitral (cosseno): de rasante a franca.
const FACING_FADE: Vector2 = Vector2(0.05, 0.35)
const MIN_VISIBLE_ENERGY: float = 0.01
const NEAR_VERTICAL: float = 0.99
## Daqui para longe (m) a mancha no piso, dentro da igreja, não se vê: o sol anda 0,25 grau por
## segundo, e a luz parada nesse meio-tempo não muda nada na tela.
const REST_DISTANCE: float = 250.0

@export var day_night: DayNightCycle
## Normal do vitral apontando para dentro da igreja (mundo).
@export var inward_normal: Vector3 = Vector3.FORWARD
@export var base_energy: float = 2.0

var _last_sun_direction: Vector3 = Vector3.ZERO
var _last_sunlight: float = -1.0


func _ready() -> void:
	set_process(day_night != null)
	visible = false


func _process(_delta: float) -> void:
	var light_travel: Vector3
	var strength: float
	var up: Vector3

	if is_out_of_sight(get_viewport().get_camera_3d()):
		return

	if day_night.sunlight <= MIN_VISIBLE_ENERGY:
		visible = false
		_last_sunlight = day_night.sunlight

		return

	if (
		_last_sunlight >= 0.0
		and day_night.sun_direction_now.is_equal_approx(_last_sun_direction)
		and is_equal_approx(day_night.sunlight, _last_sunlight)
	):
		return

	_last_sun_direction = day_night.sun_direction_now
	_last_sunlight = day_night.sunlight
	light_travel = -day_night.sun_direction_now
	strength = day_night.sunlight * entry_strength(light_travel, inward_normal)
	visible = strength > MIN_VISIBLE_ENERGY

	if not visible:
		return

	up = Vector3.FORWARD if absf(light_travel.y) > NEAR_VERTICAL else Vector3.UP
	light_energy = base_energy * strength
	look_at(global_position + light_travel, up)


## A câmera está longe demais para ver a mancha desta luz? Sem câmera, vale como perto.
func is_out_of_sight(camera: Camera3D) -> bool:
	if camera == null:
		return false

	return (
		camera.global_position.distance_squared_to(global_position) > REST_DISTANCE * REST_DISTANCE
	)


## Quanto da luz entra pelo vitral: zero com o sol do lado de dentro ou rasante na parede.
static func entry_strength(light_travel: Vector3, inward: Vector3) -> float:
	var facing: float = light_travel.normalized().dot(inward.normalized())

	return smoothstep(FACING_FADE.x, FACING_FADE.y, facing)
