class_name LanternHeron
extends Node3D
## A garça de lanterna do Grande Lago: pesca parada no raso, com a bolsa debaixo do bico acesa à
## noite. Quando o herói chega perto, levanta voo por cima da água e some; volta quando ele se
## afasta. Números do Claude.

const MODELS: String = "res://art/lake/%s.gltf"
const SHY: float = 8.0
const BACK_AT: float = 60.0
const FLIGHT: Vector3 = Vector3(0.0, 24.0, 90.0)
const FLIGHT_SECONDS: float = 7.0
const SEEN: float = 170.0
const GLOW_COLOR: Color = Color(1.0, 0.82, 0.5)
const GLOW: Vector2 = Vector2(1.1, 5.0)

var is_away: bool = false

var _listener: Node3D
var _day_night: DayNightCycle
var _standing: Node3D
var _flying: Node3D
var _light: OmniLight3D
var _home: Transform3D
var _clock: float = 0.0


func _init(home: Transform3D, glow_at: Vector3, day_night: DayNightCycle, who: Node3D) -> void:
	name = "LanternHeron"
	_home = home
	transform = home
	_listener = who
	_day_night = day_night
	_standing = BuiltPiece.raise(MODELS, "heron", true, SEEN)
	_flying = BuiltPiece.raise(MODELS, "heron_flying", false, SEEN)
	dress_wings(_flying)
	_flying.visible = false
	_light = BuiltPiece.lamp(glow_at, GLOW_COLOR, GLOW.x, GLOW.y)
	_clock = home.origin.x
	add_child(_standing)
	add_child(_flying)
	add_child(_light)


func _process(delta: float) -> void:
	var away: float = _listener.global_position.distance_to(_spot())
	var night: float = 0.0 if _day_night == null else _day_night.lamp_amount()

	_clock += delta
	_light.visible = night > 0.01 and visible
	_light.light_energy = GLOW.x * night

	if not is_away and away < SHY:
		take_off()
	elif is_away and away > BACK_AT and not visible:
		_come_home()

	if not _flying.visible:
		# De vez em quando ela vira a cabeça e o corpo vai junto, devagar.
		_standing.rotation.y = 0.35 * sin(_clock * 0.21) * sin(_clock * 0.13)


func take_off() -> void:
	var out: Vector3 = _spot() - _listener.global_position
	var flight: Tween

	is_away = true
	_standing.visible = false
	_flying.visible = true
	# A frente dela é -z do modelo do Blender, +z aqui.
	rotation.y = atan2(out.x, out.z)
	flight = create_tween()
	(
		flight
		. tween_property(self, "position", _home.origin + basis * FLIGHT, FLIGHT_SECONDS)
		. set_ease(Tween.EASE_IN)
		. set_trans(Tween.TRANS_SINE)
	)
	flight.tween_callback(hide)


func _come_home() -> void:
	is_away = false
	transform = _home
	_standing.visible = true
	_flying.visible = false
	show()


## Onde ela pesca, no mundo.
func _spot() -> Vector3:
	return (get_parent() as Node3D).to_global(_home.origin)


## Malhas próxima e distante têm o tecido na superfície zero. Bico e
## lanterna conservam os materiais de origem.
static func dress_wings(bird: Node3D) -> void:
	var feathers := ShaderMaterial.new()
	feathers.shader = preload("res://art/shaders/heron_flight.gdshader")
	for mesh: MeshInstance3D in bird.find_children("*", "MeshInstance3D", true, false):
		mesh.set_surface_override_material(0, feathers)
		mesh.extra_cull_margin = 0.9
