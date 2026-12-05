class_name WaterStyle
extends Resource
## A cara da água de um andar: cor por absorção e faixas, refração, espuma, cáusticas e reflexo.
## O andar só escolhe um estilo (WaterStyles); o shader (water.gdshader) é um só. Cada propriedade
## tem o MESMO nome do uniform do shader que ela ajusta; apply_to os copia para o material.

## Uniforms copiados direto das propriedades de mesmo nome.
const SHADER_PARAMETERS: Array[StringName] = [
	&"absorption",
	&"band_density",
	&"band_count",
	&"deep_opacity",
	&"band_brightness",
	&"shallow_tint",
	&"refraction_strength",
	&"refraction_depth",
	&"ripple_scale",
	&"ripple_strength",
	&"flow_cycle_seconds",
	&"roughness_base",
	&"foam_color",
	&"foam_edge_color",
	&"foam_scale",
	&"shore_foam_width",
	&"shore_foam_amount",
	&"rapids_start",
	&"rapids_amount",
	&"foam_outline",
	&"caustics_strength",
	&"caustics_scale",
	&"caustics_depth",
	&"caustics_color",
	&"reflection_strength",
	&"reflection_distance",
	&"reflection_thickness",
	&"reflection_blur",
]
const RAMP_WIDTH: int = 64

@export_group("Corpo")
## Absorção por metro em cada canal (R, G, B): o vermelho some primeiro, o azul por último.
@export var absorption: Vector3 = Vector3(0.7, 0.2, 0.09)
## Quão depressa a água vira "funda" com a espessura; escolhe a faixa de cor.
@export_range(0.05, 4.0) var band_density: float = 1.25
## Faixas chapadas de cor (de raso a fundo), tiradas de band_colors.
@export_range(2.0, 6.0) var band_count: float = 4.0
@export_range(0.0, 1.0) var deep_opacity: float = 0.95
@export_range(0.2, 3.0) var band_brightness: float = 1.25
@export var shallow_tint: Color = Color(0.86, 1.0, 0.94)
@export var band_colors: Gradient
@export_range(0.0, 0.3) var refraction_strength: float = 0.07
@export_range(0.1, 4.0) var refraction_depth: float = 1.2

@export_group("Superfície")
@export var ripple_scale: float = 0.22
@export_range(0.0, 1.0) var ripple_strength: float = 0.4
@export_range(0.5, 6.0) var flow_cycle_seconds: float = 2.4
@export_range(0.0, 1.0) var roughness_base: float = 0.06

@export_group("Espuma")
@export var foam_color: Color = Color(0.96, 1.0, 1.0)
@export var foam_edge_color: Color = Color(0.22, 0.5, 0.58)
@export var foam_scale: float = 0.35
@export_range(0.05, 2.0) var shore_foam_width: float = 0.22
@export_range(0.0, 1.0) var shore_foam_amount: float = 0.6
@export_range(0.0, 1.0) var rapids_start: float = 0.42
@export_range(0.0, 1.0) var rapids_amount: float = 0.8
@export_range(0.0, 0.3) var foam_outline: float = 0.05

@export_group("Cáusticas")
@export_range(0.0, 3.0) var caustics_strength: float = 0.6
@export var caustics_scale: float = 0.42
@export_range(0.2, 6.0) var caustics_depth: float = 2.4
@export var caustics_color: Color = Color(1.0, 0.97, 0.82)

@export_group("Reflexo")
@export_range(0.0, 1.0) var reflection_strength: float = 0.85
@export_range(2.0, 80.0) var reflection_distance: float = 42.0
@export_range(0.1, 6.0) var reflection_thickness: float = 1.6
@export_range(0.0, 6.0) var reflection_blur: float = 2.2


## Copia o estilo para o material da água (o mesmo de todos os pedaços do mundo).
func apply_to(material: ShaderMaterial) -> void:
	var ramp: GradientTexture1D = GradientTexture1D.new()

	for parameter in SHADER_PARAMETERS:
		material.set_shader_parameter(parameter, get(parameter))

	ramp.gradient = band_colors
	ramp.width = RAMP_WIDTH
	material.set_shader_parameter(&"band_ramp", ramp)
