class_name ImpactFrame
extends CanvasLayer
## Quadro de impacto da explosão cheia: no estouro (blasted) o mundo para num clarão. Quadro A
## (A_SECONDS, ~4 quadros a 30 fps) com o desenho nosso centrado no ponto do impacto na tela,
## quadro B (B_SECONDS) creme quente chapado com o anel de runas ainda abrindo bem fraco, e o creme
## some em FADE_SECONDS revelando o mundo já laranja (SpellGrade, por baixo). Um passe de tela cheia
## (art/shaders/impact_frame.gdshader) acima da cor da cena e abaixo do HUD (roda de magias, fps e
## menu continuam à vista). Só da energia MAX_BOOM_ENERGY para cima; as menores ficam com o clarão
## do ExplosionEffect. Reduzir clarões (GameSettings) troca tudo por um creme suave de SOFT_SECONDS.
## Corre num Tween que ignora o Engine.time_scale (o passo sem escala do próprio motor): a parada
## do estrondo (SpellCaster.HIT_STOP_*) não estica o quadro, nem o quadro em que ela liga dá um
## salto, e o Movie Maker grava no passo fixo dele. Fora do quadro o retângulo fica escondido e
## nada roda.

## Os dois desenhos do quadro A (ver o shader): selo de runas partido ou sol negro.
enum Design { SHATTERED_SEAL, BLACK_SUN }

const SHADER: Shader = preload("res://art/shaders/impact_frame.gdshader")
const RUNES_MASK: Texture2D = preload("res://art/vfx/circles/plain.png")
## Acima da cor da cena (SpellGrade, 3) e abaixo da roda de magias (5), do fps (10) e do menu (20).
const FRAME_LAYER: int = 4
## 4 quadros a 30 fps cada, como o ritmo medido na referência; depois o creme some em ~3 quadros.
const A_SECONDS: float = 4.0 / 30.0
const B_SECONDS: float = 4.0 / 30.0
const FADE_SECONDS: float = 0.09
## Reduzir clarões: o creme sobe e desce em SOFT_SECONDS, até SOFT_PEAK de opacidade.
const SOFT_SECONDS: float = 0.2
const SOFT_PEAK: float = 0.55
## Fases do shader: de 0 a 1 o quadro A, de 1 a 2 o B, de 2 a 3 o sumiço; NO_PHASE é nada.
const NO_PHASE: float = -1.0
const NO_TIME: float = -1.0
## O relógio do Tween corre um pouco além do quadro: ele termina pela fase, contada do primeiro
## quadro desenhado.
const CLOCK_MARGIN_SECONDS: float = 0.1
## O centro do desenho fica nesta margem em volta da tela quando o impacto cai fora dela.
const CENTER_MARGIN: float = 0.2

## A explosão do jogador, cujo estouro acende o quadro.
@export var explosion_spell: ExplosionSpell
## O dragão, que acende o mesmo quadro com o sol negro.
@export var dragon_spell: DragonSpell
## O desenho do quadro A; a outra proposta fica a um clique no inspetor.
@export var design: Design = Design.SHATTERED_SEAL

var _rect: ColorRect = ColorRect.new()
var _material: ShaderMaterial = ShaderMaterial.new()
var _tween: Tween
## O instante (no relógio do Tween) do primeiro quadro desenhado: o Tween já anda um passo no quadro
## do estouro, e o quadro A tem de ter os 4 quadros inteiros.
var _first_seconds: float = NO_TIME
var _is_soft: bool = false
## O quadro do dragão é curto (brief_phase_at).
var _is_brief: bool = false
var _impact_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	layer = FRAME_LAYER
	_material.shader = _frame_shader()
	_material.set_shader_parameter(&"runes_mask", RUNES_MASK)
	_rect.name = "Frame"
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)
	_prewarm()

	if explosion_spell != null:
		listen_to(explosion_spell)

	if dragon_spell != null:
		dragon_spell.blasted.connect(_on_dragon_blasted)


## Fase do shader seconds segundos depois do estouro: 0 a 1 no quadro A, 1 a 2 no B, 2 a 3 no
## sumiço, NO_PHASE antes e depois.
static func phase_at(seconds: float) -> float:
	var after_a: float = seconds - A_SECONDS
	var after_b: float = after_a - B_SECONDS

	if seconds < 0.0 or after_b >= FADE_SECONDS:
		return NO_PHASE

	if after_a < 0.0:
		return seconds / A_SECONDS

	if after_b < 0.0:
		return 1.0 + after_a / B_SECONDS

	return 2.0 + after_b / FADE_SECONDS


## Fase do quadro curto do dragão: a segunda metade do A e o sumiço, sem o creme de B. O corpo dele
## ainda está entrando no chão, e o quadro não pode esconder isso.
static func brief_phase_at(seconds: float) -> float:
	var skipped: float = A_SECONDS * 0.5

	if seconds < 0.0:
		return NO_PHASE

	return phase_at(seconds + skipped + (B_SECONDS if seconds + skipped >= A_SECONDS else 0.0))


## Quanto dura o quadro inteiro, do estouro até o mundo à vista de novo.
static func total_seconds() -> float:
	return A_SECONDS + B_SECONDS + FADE_SECONDS


## Fase do creme suave (reduzir clarões): o creme de B enquanto dura, NO_PHASE fora dele.
static func soft_phase_at(seconds: float) -> float:
	if seconds < 0.0 or seconds >= SOFT_SECONDS:
		return NO_PHASE

	return 1.0


## Opacidade do creme suave (reduzir clarões) seconds segundos depois do estouro.
static func soft_cover_at(seconds: float) -> float:
	if seconds < 0.0 or seconds >= SOFT_SECONDS:
		return 0.0

	return sin(PI * seconds / SOFT_SECONDS) * SOFT_PEAK


## Só o estrondo cheio para o mundo num quadro; os menores ficam com o clarão do efeito.
static func shows_for(energy: float) -> bool:
	return energy >= ExplosionSpell.MAX_BOOM_ENERGY


## Liga o quadro no estouro da explosão.
func listen_to(spell: ExplosionSpell) -> void:
	explosion_spell = spell
	spell.blasted.connect(_on_blasted)


func is_showing() -> bool:
	return _rect.visible


## O relógio do quadro ainda anda (só entre o estouro e o mundo de volta).
func is_running() -> bool:
	return _tween != null and _tween.is_running()


## A fase que o shader está desenhando agora (NO_PHASE escondido).
func current_phase() -> float:
	if not _rect.visible:
		return NO_PHASE

	return _material.get_shader_parameter(&"phase")


## Começa o quadro agora no ponto do mundo point, se a energia pede.
func play(point: Vector3, energy: float) -> void:
	if shows_for(energy):
		start(point)


## Começa o quadro agora no ponto do mundo point, com o desenho shown (is_brief: brief_phase_at).
func start(point: Vector3, shown: Design = design, is_brief: bool = false) -> void:
	var duration: float

	_impact_point = point
	_is_soft = _reduces_flashes()
	_is_brief = is_brief
	duration = SOFT_SECONDS if _is_soft else total_seconds()
	_material.set_shader_parameter(&"design", shown)
	_material.set_shader_parameter(&"plain", _is_soft)
	_material.set_shader_parameter(&"phase", 0.0)
	_material.set_shader_parameter(&"cover", 0.0 if _is_soft else 1.0)
	_material.set_shader_parameter(&"impact_center", _impact_center())
	_rect.visible = true

	if _tween != null:
		_tween.kill()

	_first_seconds = NO_TIME
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_method(
		_show_at, 0.0, duration + CLOCK_MARGIN_SECONDS, duration + CLOCK_MARGIN_SECONDS
	)
	_tween.tween_callback(_stop)


func _frame_shader() -> Shader:
	return SHADER


## Um retângulo transparente desenhado na carga da fase: sem ele o shader compilava no estouro.
func _prewarm() -> void:
	var warm: ColorRect = _rect.duplicate()

	_material.set_shader_parameter(&"cover", 0.0)
	warm.visible = true
	add_child(warm)
	get_tree().create_timer(EffectPrewarm.SECONDS).timeout.connect(warm.queue_free)


func _on_blasted(impact: Impact) -> void:
	play(impact.origin, impact.energy)


func _on_dragon_blasted(impact: Impact) -> void:
	start(impact.origin, Design.BLACK_SUN, true)


## O quadro em clock_seconds no relógio do Tween (sem escala), contado do primeiro desenhado.
func _show_at(clock_seconds: float) -> void:
	var seconds: float
	var phase: float

	if not _rect.visible:
		return

	if _first_seconds == NO_TIME:
		_first_seconds = clock_seconds

	seconds = clock_seconds - _first_seconds
	phase = (
		soft_phase_at(seconds)
		if _is_soft
		else brief_phase_at(seconds) if _is_brief else phase_at(seconds)
	)

	if phase == NO_PHASE:
		_rect.visible = false

		return

	_material.set_shader_parameter(&"phase", phase)
	_material.set_shader_parameter(&"cover", soft_cover_at(seconds) if _is_soft else 1.0)
	_material.set_shader_parameter(&"impact_center", _impact_center())


func _stop() -> void:
	_rect.visible = false
	_tween = null


## O ponto do impacto na tela (SCREEN_UV); sem câmera ou atrás dela, o meio da tela.
func _impact_center() -> Vector2:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var screen_size: Vector2 = get_viewport().get_visible_rect().size
	var low: Vector2 = Vector2.ONE * -CENTER_MARGIN
	var high: Vector2 = Vector2.ONE * (1.0 + CENTER_MARGIN)
	var center: Vector2

	if camera == null or camera.is_position_behind(_impact_point):
		return Vector2(0.5, 0.5)

	center = camera.unproject_position(_impact_point) / screen_size

	return center.clamp(low, high)


func _reduces_flashes() -> bool:
	return GameSettings.chosen_option(GameSettings.Setting.REDUCE_FLASHES) == 1
