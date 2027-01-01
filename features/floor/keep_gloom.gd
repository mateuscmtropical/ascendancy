class_name KeepGloom
extends GloomZone
## A luz de dentro da masmorra fechada: nem sol nem lua (o que clareia é o fogo e o luar das
## janelas, HallMoon), um ambiente frio e uma névoa rala que separa os planos dos salões compridos.
## A câmera só enxerga até o fim do maior deles, então o mundo lá em cima nem entra na conta.
## Cores e forças são do Claude; o dono, 31/12: "a dungeon em si achei muito escura".

const AMBIENT: Color = Color(0.52, 0.57, 0.72)
const AMBIENT_FORCE: float = 1.2
const BRIGHTNESS: float = 1.34
const HAZE: Color = Color(0.075, 0.09, 0.13)
const HAZE_DENSITY: float = 0.009
const CAMERA_FAR: float = 170.0
## Uma claridade fraca que anda com o herói: longe do fogo e das janelas, ele e quem ele enfrenta
## eram dois vultos.
const COMPANY: Color = Color(0.82, 0.87, 1.0)
const COMPANY_ENERGY: float = 0.8
const COMPANY_REACH: float = 11.0
const COMPANY_HEIGHT: float = 2.4
## Quem passou pela porta já está no escuro: a tela clareia com a luz de dentro posta.
const CROSSING_SECONDS: float = 0.05

## Lá dentro o vento, os pássaros e os grilos do mundo calam.
var soundscape: Soundscape
var hero: Node3D
var company: OmniLight3D = OmniLight3D.new()

var _outer_far: float = 0.0


func _init() -> void:
	fade_seconds = CROSSING_SECONDS
	clouds = 0.0
	light_energy = 0.0
	ambient_color = AMBIENT
	ambient_energy = AMBIENT_FORCE
	ambient_from_sky = 0.0
	fog_color = HAZE
	fog_density = HAZE_DENSITY
	exposure = BRIGHTNESS
	company.light_color = COMPANY
	company.light_energy = COMPANY_ENERGY
	company.light_specular = 0.2
	company.omni_range = COMPANY_REACH
	company.visible = false
	add_child(company)


func _process(delta: float) -> void:
	var was_inside: bool = amount > 0.0

	super(delta)
	company.visible = amount > 0.0 and hero != null

	if company.visible:
		company.global_position = hero.global_position + Vector3.UP * COMPANY_HEIGHT

	if day_night != null and day_night.sun != null and amount > 0.0:
		day_night.sun.visible = false

	if was_inside != (amount > 0.0):
		_shorten_sight(not was_inside)


func _shorten_sight(is_inside: bool) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var ears: Soundscape = get_tree().get_first_node_in_group(Soundscape.GROUP) as Soundscape

	if ears != null:
		ears.is_indoors = is_inside

	if camera == null:
		return

	if is_inside:
		_outer_far = camera.far
		camera.far = minf(camera.far, CAMERA_FAR)
	elif _outer_far > 0.0:
		camera.far = _outer_far
