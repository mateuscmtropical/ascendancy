class_name GloomZone
extends Node3D
## Um lugar com a penumbra dele: com a câmera aqui dentro o céu fecha e a luz cai para a de uma
## noite nublada, a qualquer hora do dia, e volta ao sair (Stormveil e Lothric têm a hora presa do
## mesmo jeito). O DayNightCycle escreve a luz do dia a cada quadro; este nó vem depois dele e a
## leva até a penumbra, então fora daqui nada muda. Cores e forças são do Claude.

const GROUP: StringName = &"gloom_zones"
const FADE_SECONDS: float = 3.0
## Depois do DayNightCycle e da tempestade no mesmo quadro.
const PRIORITY: int = 50
const COVER_GLOBAL: StringName = &"storm_amount"
## As plantas escurecem junto: a mata clara aparecia pelas janelas (gloom.gdshaderinc).
const PLANTS_GLOBAL: StringName = &"gloom_amount"
const CLOUDS: float = 1.0
const LIGHT_COLOR: Color = Color(0.78, 0.82, 0.92)
const LIGHT_ENERGY: float = 0.4
const AMBIENT_COLOR: Color = Color(0.5, 0.53, 0.6)
const AMBIENT_ENERGY: float = 0.7
const AMBIENT_FROM_SKY: float = 0.2
## Tão escura quanto as nuvens da noite: mais clara, as serras de longe viravam um recorte branco
## contra o céu (vistas da ameia e das janelas do castelo).
const FOG_COLOR: Color = Color(0.07, 0.08, 0.11)
## Some-se de vista a uns 500 m.
const FOG_DENSITY: float = 0.008
const EXPOSURE: float = 1.05

## No espaço deste nó.
var box: AABB = AABB()
var day_night: DayNightCycle
## 0 lá fora, 1 com a penumbra inteira.
var amount: float = 0.0
## A força da penumbra; uma caverna troca estas pelas dela (DungeonCave).
var fade_seconds: float = FADE_SECONDS
var clouds: float = CLOUDS
var light_energy: float = LIGHT_ENERGY
var ambient_color: Color = AMBIENT_COLOR
var ambient_energy: float = AMBIENT_ENERGY
var ambient_from_sky: float = AMBIENT_FROM_SKY
var fog_color: Color = FOG_COLOR
var fog_density: float = FOG_DENSITY
var exposure: float = EXPOSURE

## O quanto a névoa pega a cor do céu e do sol lá fora (WorldLook); aqui dentro, nada.
var _clear_aerial: float = 0.0
var _clear_scatter: float = 0.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_priority = PRIORITY


func _process(delta: float) -> void:
	var is_inside: bool = _is_camera_inside()
	var was_dark: bool = amount > 0.0

	if day_night == null:
		return

	if is_inside and not was_dark and day_night.world_environment != null:
		_clear_aerial = day_night.world_environment.environment.fog_aerial_perspective
		_clear_scatter = day_night.world_environment.environment.fog_sun_scatter

	amount = move_toward(amount, 1.0 if is_inside else 0.0, delta / fade_seconds)

	if amount > 0.0 or was_dark:
		_darken()


func holds_camera() -> bool:
	return _is_camera_inside()


func _is_camera_inside() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()

	return camera != null and box.has_point(to_local(camera.global_position))


func _darken() -> void:
	var environment: Environment = (
		day_night.world_environment.environment if day_night.world_environment else null
	)

	RenderingServer.global_shader_parameter_set(
		COVER_GLOBAL, maxf(day_night.storm_amount, clouds * amount)
	)

	RenderingServer.global_shader_parameter_set(PLANTS_GLOBAL, amount)

	if day_night.sun != null:
		day_night.sun.light_color = day_night.sun.light_color.lerp(LIGHT_COLOR, amount)
		day_night.sun.light_energy = lerpf(day_night.sun.light_energy, light_energy, amount)

	if environment == null:
		return

	environment.ambient_light_color = environment.ambient_light_color.lerp(ambient_color, amount)
	environment.ambient_light_energy = lerpf(
		environment.ambient_light_energy, ambient_energy, amount
	)
	environment.ambient_light_sky_contribution = lerpf(
		environment.ambient_light_sky_contribution, ambient_from_sky, amount
	)
	environment.fog_light_color = environment.fog_light_color.lerp(fog_color, amount)
	environment.fog_density = lerpf(environment.fog_density, fog_density, amount)
	environment.fog_aerial_perspective = lerpf(_clear_aerial, 0.0, amount)
	environment.fog_sun_scatter = lerpf(_clear_scatter, 0.0, amount)
	environment.tonemap_exposure = lerpf(environment.tonemap_exposure, exposure, amount)
