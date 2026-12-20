class_name BossFog
extends MeshInstance3D
## O anel de névoa em volta da arena durante a luta. Só desenho: quem segura o herói dentro é o
## BossFight. Numa sala de pedra o anel some nas paredes e só aparece no vão da porta.

const SHADER: Shader = preload("res://features/floor/boss_fog.gdshader")
const HEIGHT: float = 5.0
## Enterrado um pouco, para o chão torto não mostrar fresta.
const SINK: float = 0.8
const FADE_SECONDS: float = 1.0
const SIDES: int = 64

static var _wisps: NoiseTexture2D

var _material: ShaderMaterial = ShaderMaterial.new()
var _tween: Tween


func _init(radius: float = 10.0) -> void:
	var wall: CylinderMesh = CylinderMesh.new()

	wall.top_radius = radius
	wall.bottom_radius = radius
	wall.height = HEIGHT
	wall.radial_segments = SIDES
	wall.rings = 1
	wall.cap_top = false
	wall.cap_bottom = false
	mesh = wall
	position.y = HEIGHT * 0.5 - SINK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	_material.set_shader_parameter(&"wisps", _wisps_texture())
	_material.set_shader_parameter(&"around", roundf(TAU * radius / HEIGHT))
	_material.set_shader_parameter(&"strength", 0.0)
	material_override = _material
	visible = false


func close_in() -> void:
	visible = true
	_fade(0.0, 1.0)


func lift() -> void:
	if not visible:
		return

	_fade(1.0, 0.0)
	_tween.tween_callback(hide)


func _fade(from: float, to: float) -> void:
	if _tween != null:
		_tween.kill()

	_tween = create_tween()
	_tween.tween_method(_set_strength, from, to, FADE_SECONDS)


func _set_strength(strength: float) -> void:
	_material.set_shader_parameter(&"strength", strength)


static func _wisps_texture() -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()

	if _wisps != null:
		return _wisps

	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_wisps = NoiseTexture2D.new()
	_wisps.width = 256
	_wisps.height = 256
	_wisps.seamless = true
	_wisps.noise = noise

	return _wisps
