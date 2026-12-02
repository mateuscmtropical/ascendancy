class_name CleaveDrawing
extends CanvasLayer
## O corte sendo desenhado na tela: enquanto o CleaveSpell carrega, o mundo fecha em volta (bordas
## borradas, escuras e sem cor: art/shaders/cleave_focus.gdshader), uma faísca segue o mouse e o
## risco fica aceso no ar. Ao soltar, o risco estica numa reta que atravessa a tela até a lâmina
## sair; daí o quadro de impacto (CleaveFrame, na camada de cima) toma conta. Só desenha: quem mede
## o risco é o CleaveStroke. O aperto só começa com FOCUS_FROM_SECONDS de carga, para o toque rápido
## não piscar. Corre no tempo dos quadros sem a escala do Engine.time_scale; parado, nada é
## desenhado.

const FOCUS_SHADER: Shader = preload("res://art/shaders/cleave_focus.gdshader")
const SPARK_SHADER: Shader = preload("res://art/shaders/cleave_spark.gdshader")
## Abaixo do quadro de impacto (4) e do HUD.
const DRAWING_LAYER: int = 3
const FOCUS_FROM_SECONDS: float = 0.12
const FOCUS_SECONDS: float = 0.35
const OPEN_SECONDS: float = 0.25
## O risco se apaga nesse tempo depois que a lâmina sai ou a carga é desfeita.
const FADE_SECONDS: float = 0.18
## Larguras do risco e tamanho da faísca, em alturas de tela.
const GLOW_WIDTH: float = 0.09
const CORE_WIDTH: float = 0.0085
const SPARK_SIZE: float = 0.22
const GLOW_COLOR: Color = Color(0.28, 0.6, 1.0, 0.9)
const CORE_COLOR: Color = Color(0.95, 0.99, 1.0)
## Quantas vezes o risco cresce enquanto vira a reta da lâmina.
const STRETCH: float = 4.0
const MIN_TIME_SCALE: float = 0.001

@export var cleave_spell: CleaveSpell

var _focus: ColorRect = ColorRect.new()
var _glow: Line2D = Line2D.new()
var _core: Line2D = Line2D.new()
var _spark: ColorRect = ColorRect.new()
var _focus_amount: float = 0.0
var _stroke_light: float = 0.0
var _is_sweeping: bool = false
var _sweep_seconds: float = 0.0


func _ready() -> void:
	layer = DRAWING_LAYER
	_add_rect(_focus, FOCUS_SHADER)
	_focus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_line(_glow, GLOW_COLOR)
	_glow.texture = _soft_across()
	_glow.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_add_line(_core, CORE_COLOR)
	_add_rect(_spark, SPARK_SHADER)
	cleave_spell.charge_started.connect(_on_charge_started)
	cleave_spell.released.connect(_on_released)
	cleave_spell.slashed.connect(_on_slashed)
	set_process(false)


func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, MIN_TIME_SCALE)
	var is_held: bool = cleave_spell.is_charging or _is_sweeping
	var is_closing: bool = is_held and cleave_spell.charge_seconds >= FOCUS_FROM_SECONDS
	var focus_seconds: float = FOCUS_SECONDS if is_closing else OPEN_SECONDS

	_sweep_seconds += real_delta
	_focus_amount = move_toward(_focus_amount, float(is_closing), real_delta / focus_seconds)

	if not is_held:
		_stroke_light = move_toward(_stroke_light, 0.0, real_delta / FADE_SECONDS)

	_draw_focus()
	_draw_stroke()

	if not is_held and _focus_amount == 0.0 and _stroke_light == 0.0:
		set_process(false)


func focus_amount() -> float:
	return _focus_amount


func is_stroke_shown() -> bool:
	return _core.visible


## O risco a caminho da reta da lâmina: cada ponto vai para o lugar dele numa linha que passa pelo
## meio do risco, STRETCH vezes mais comprida.
static func straightened(points: PackedVector2Array, share: float) -> PackedVector2Array:
	var last: int = points.size() - 1
	var moved: PackedVector2Array = PackedVector2Array()
	var middle: Vector2
	var half: Vector2

	if last < 1:
		return points

	middle = (points[0] + points[last]) / 2.0
	half = (points[last] - points[0]) / 2.0 * lerpf(1.0, STRETCH, share)

	for index in points.size():
		var target: Vector2 = middle + half * lerpf(-1.0, 1.0, float(index) / last)

		moved.append(points[index].lerp(target, share))

	return moved


func _add_rect(rect: ColorRect, shader: Shader) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = shader
	rect.material = material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	add_child(rect)


func _add_line(line: Line2D, color: Color) -> void:
	var taper: Curve = Curve.new()
	var additive: CanvasItemMaterial = CanvasItemMaterial.new()

	taper.add_point(Vector2(0.0, 0.0))
	taper.add_point(Vector2(0.35, 0.9))
	taper.add_point(Vector2(0.8, 1.0))
	taper.add_point(Vector2(1.0, 0.25))
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.width_curve = taper
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.antialiased = true
	line.material = additive
	line.visible = false
	add_child(line)


## Brilho cheio no meio da linha que some para os dois lados dela.
static func _soft_across() -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	var fade: Gradient = Gradient.new()

	fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fade.offsets = [0.0, 0.3, 0.5, 0.7, 1.0]
	fade.colors = [
		Color(1, 1, 1, 0),
		Color(1, 1, 1, 0.22),
		Color.WHITE,
		Color(1, 1, 1, 0.22),
		Color(1, 1, 1, 0)
	]
	texture.gradient = fade
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(0.0, 1.0)
	texture.width = 4

	return texture


func _draw_focus() -> void:
	_focus.visible = _focus_amount > 0.0

	if _focus.visible:
		(_focus.material as ShaderMaterial).set_shader_parameter(
			&"strength", smoothstep(0.0, 1.0, _focus_amount)
		)


func _draw_stroke() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var to_screen: Transform2D = Transform2D(0.0, Vector2.ONE * screen.y, 0.0, screen / 2.0)
	var share: float = clampf(_sweep_seconds / CleaveSpell.SWEEP_SECONDS, 0.0, 1.0)
	var points: PackedVector2Array = cleave_spell.stroke.points

	if not cleave_spell.is_charging:
		points = straightened(points, share * share)

	_glow.visible = cleave_spell.stroke.is_drawn() and _stroke_light > 0.0
	_core.visible = _glow.visible
	_spark.visible = cleave_spell.is_charging and _focus_amount > 0.0

	if _glow.visible:
		_place_line(_glow, to_screen * points, GLOW_WIDTH * screen.y)
		_place_line(_core, to_screen * points, CORE_WIDTH * screen.y)

	if _spark.visible:
		_spark.size = Vector2.ONE * SPARK_SIZE * screen.y
		_spark.position = to_screen * cleave_spell.stroke.tip - _spark.size / 2.0


func _place_line(line: Line2D, points: PackedVector2Array, width: float) -> void:
	line.points = points
	line.width = width
	line.modulate.a = _stroke_light


func _on_charge_started() -> void:
	_is_sweeping = false
	_stroke_light = 1.0
	set_process(true)


func _on_released(_energy: float) -> void:
	_is_sweeping = true
	_sweep_seconds = 0.0


func _on_slashed(_blade: Impact) -> void:
	_is_sweeping = false
