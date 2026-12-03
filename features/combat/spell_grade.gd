class_name SpellGrade
extends CanvasLayer
## Cor da cena com a magia de explosão: um passe de tela cheia (art/shaders/spell_grade.gdshader),
## abaixo do HUD. Na carga o verde morre e o mundo escurece para magenta (charge_amount_for, devagar
## no começo e forte no fim, como a energia); no estouro tudo fica laranja quente e volta ao normal
## em ~8 s (blast_amount_at). Curvas medidas na gravação de referência da explosão. Corre no tempo
## dos quadros sem a escala do Engine.time_scale: a parada do estrondo (SpellCaster.HIT_STOP_*) não
## congela a cor, e uma gravação com quadro fixo (Movie Maker) segue o relógio do jogo, não o da
## parede. Parado, o retângulo some e não custa nada.
## O quadro de impacto (por cima, numa camada acima desta) cobre o começo do laranja: o pico chega
## em BLAST_RISE_SECONDS e segura até BLAST_HOLD_SECONDS, e blast_seconds() diz há quanto tempo
## (sem a escala do tempo) foi o estouro.

const SHADER: Shader = preload("res://art/shaders/spell_grade.gdshader")
## Abaixo do quadro de impacto (ImpactFrame, 4), da roda de magias (5), do contador de fps (10) e do
## menu (20): o HUD não é tingido e o quadro de impacto cobre a cor.
const GRADE_LAYER: int = 3
## Pesos de luminância (Rec. 601), os mesmos do shader.
const LUMA: Vector3 = Vector3(0.299, 0.587, 0.114)
## Carga cheia: quanto da cor da cena fica e o tom que multiplica a luminância. Leva a média da
## cena de referência antes da carga, (0,43; 0,61; 0,52), a (0,49; 0,23; 0,25).
const CHARGE_KEEP: float = 0.25
const CHARGE_TINT: Vector3 = Vector3(0.934, 0.189, 0.293)
## Estouro cheio: a mesma cena vai a (0,87; 0,60; 0,36), laranja saturado.
const BLAST_KEEP: float = 0.2
const BLAST_TINT: Vector3 = Vector3(1.795, 1.094, 0.586)
## Realces (luminância de HIGHLIGHT_FROM até 1) recebem até HIGHLIGHT_KEEP a menos de tinta: a bola
## de fogo continua branco-amarela contra o céu laranja, e o brilho dos círculos lê contra o céu
## magenta, em vez de tudo que é claro virar o mesmo tom chapado.
const HIGHLIGHT_FROM: float = 0.8
const HIGHLIGHT_KEEP: float = 0.7
## Cor quente saturada (vermelho menos azul de WARM_FROM até WARM_TO) recebe até WARM_KEEP a menos
## de tinta: a bola de fogo e a crosta ficam laranja-vermelho vivo, como na referência, em vez de
## virar o mesmo pêssego lavado da cena.
const WARM_FROM: float = 0.35
const WARM_TO: float = 0.7
const WARM_KEEP: float = 0.8
## O laranja sobe em BLAST_RISE_SECONDS, fica cheio até BLAST_HOLD_SECONDS e cai como
## exp(-((t - hold) / BLAST_DECAY_SECONDS) ^ BLAST_DECAY_POWER): ajuste da curva de cor da
## referência (o vermelho a mais caindo de 0,13 s a 7,6 s depois do pico, erro < 0,03).
const BLAST_RISE_SECONDS: float = 0.1
const BLAST_HOLD_SECONDS: float = 0.26
const BLAST_DECAY_SECONDS: float = 5.34
const BLAST_DECAY_POWER: float = 1.5
## Abaixo disso o laranja acabou.
const BLAST_GONE: float = 0.004
## Força (ExplosionEffect.strength_of) em que o estouro começa a tingir e em que tinge inteiro: da
## metade da força para baixo, quase nada.
const BLAST_STRENGTH_FROM: float = 0.4
const BLAST_STRENGTH_FULL: float = 1.0
## A carga solta cedo ou cancelada perde a cor nesse tempo; no estouro, a carga dá lugar ao laranja
## em BLAST_RISE_SECONDS.
const FADE_SECONDS: float = 0.3
const NO_TIME: float = -1.0
## Engine.time_scale abaixo disso conta como este (a conta divide por ele).
const MIN_TIME_SCALE: float = 0.001

## A explosão do jogador, de quem a cor depende.
@export var explosion_spell: ExplosionSpell

var _rect: ColorRect = ColorRect.new()
var _material: ShaderMaterial = ShaderMaterial.new()
var _charge_amount: float = 0.0
var _blast_amount: float = 0.0
## Segundos de quadros desde o começo, sem a escala do tempo: o relógio da cor.
var _clock: float = 0.0
## A carga perdendo a cor: de quanto, desde quando (no _clock) e em quanto tempo.
var _charge_fade_from: float = 0.0
var _charge_fade_since: float = NO_TIME
var _charge_fade_seconds: float = FADE_SECONDS
var _blast_strength: float = 0.0
var _blast_since: float = NO_TIME


func _ready() -> void:
	layer = GRADE_LAYER
	_material.shader = SHADER
	_material.set_shader_parameter(&"charge_keep", CHARGE_KEEP)
	_material.set_shader_parameter(&"charge_tint", CHARGE_TINT)
	_material.set_shader_parameter(&"blast_keep", BLAST_KEEP)
	_material.set_shader_parameter(&"blast_tint", BLAST_TINT)
	_material.set_shader_parameter(&"highlight_from", HIGHLIGHT_FROM)
	_material.set_shader_parameter(&"highlight_keep", HIGHLIGHT_KEEP)
	_material.set_shader_parameter(&"warm_from", WARM_FROM)
	_material.set_shader_parameter(&"warm_to", WARM_TO)
	_material.set_shader_parameter(&"warm_keep", WARM_KEEP)
	_rect.name = "Grade"
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)

	if explosion_spell != null:
		listen_to(explosion_spell)


func _process(delta: float) -> void:
	_clock += delta / maxf(Engine.time_scale, MIN_TIME_SCALE)
	_charge_amount = _charge_at()
	_blast_amount = _blast_at()
	_rect.visible = _charge_amount > 0.0 or _blast_amount > 0.0

	if _rect.visible:
		_material.set_shader_parameter(&"charge_amount", _charge_amount)
		_material.set_shader_parameter(&"blast_amount", _blast_amount)


## 0 a 1: quanto a carga tinge com a carga em ratio (0 a 1). Segue a energia da magia (quadrática,
## ExplosionSpell.energy_for): devagar até a metade, forte no fim, como na referência.
static func charge_amount_for(ratio: float) -> float:
	var share: float = clampf(ratio, 0.0, 1.0)

	return share * share


## 0 a 1: quanto o estouro de força strength (0 a 1) tinge seconds segundos reais depois dele.
static func blast_amount_at(seconds: float, strength: float) -> float:
	var rise: float = clampf(seconds / BLAST_RISE_SECONDS, 0.0, 1.0)
	var decay_time: float = maxf(seconds - BLAST_HOLD_SECONDS, 0.0) / BLAST_DECAY_SECONDS
	var decay: float = exp(-pow(decay_time, BLAST_DECAY_POWER))
	var amount: float = blast_peak_for(strength) * rise * decay

	if seconds < 0.0 or amount < BLAST_GONE:
		return 0.0

	return amount


## Pico do laranja para a força strength: nada até BLAST_STRENGTH_FROM, inteiro na carga cheia.
static func blast_peak_for(strength: float) -> float:
	return smoothstep(BLAST_STRENGTH_FROM, BLAST_STRENGTH_FULL, strength)


## A cor que o shader devolve para color com a carga e o estouro nesses graus (o mesmo cálculo).
static func grade_color(color: Color, charge: float, blast: float) -> Color:
	var scene: Vector3 = Vector3(color.r, color.g, color.b)

	scene = _tinted(scene, CHARGE_TINT, CHARGE_KEEP, charge)
	scene = _tinted(scene, BLAST_TINT, BLAST_KEEP, blast)

	return Color(scene.x, scene.y, scene.z, color.a)


static func _tinted(scene: Vector3, tint: Vector3, keep: float, amount: float) -> Vector3:
	var luminance: float = scene.dot(LUMA)
	var target: Vector3 = (tint * luminance).lerp(scene, keep)
	var highlight: float = smoothstep(HIGHLIGHT_FROM, 1.0, luminance) * HIGHLIGHT_KEEP
	var warm: float = smoothstep(WARM_FROM, WARM_TO, scene.x - scene.z) * WARM_KEEP
	var share: float = clampf(amount, 0.0, 1.0) * (1.0 - highlight) * (1.0 - warm)

	return scene.lerp(target, share).clamp(Vector3.ZERO, Vector3.ONE)


## Liga a cor nos sinais da explosão: carga, carga apagada ou cancelada, e o estouro.
func listen_to(spell: ExplosionSpell) -> void:
	explosion_spell = spell
	spell.charge_started.connect(_on_charge_started)
	spell.fizzled.connect(_on_fizzled)
	spell.blasted.connect(_on_blasted)


func charge_amount() -> float:
	return _charge_amount


func blast_amount() -> float:
	return _blast_amount


## Segundos reais desde o último estouro; negativo se nenhum.
func blast_seconds() -> float:
	if _blast_since == NO_TIME:
		return -1.0

	return _clock - _blast_since


func _on_charge_started() -> void:
	_charge_fade_since = NO_TIME


func _on_fizzled() -> void:
	_fade_charge(FADE_SECONDS)


func _on_blasted(impact: Impact) -> void:
	if OS.get_environment("SEM") == "tinta":
		_fade_charge(BLAST_RISE_SECONDS)
		return

	_blast_strength = ExplosionEffect.strength_of(impact.energy)
	_blast_since = _clock
	_fade_charge(BLAST_RISE_SECONDS)


func _fade_charge(seconds: float) -> void:
	_charge_fade_from = _charge_amount
	_charge_fade_since = _clock
	_charge_fade_seconds = seconds


## Carregando, a cor da carga; solta, segura até o estouro (ou apagar); depois, some.
func _charge_at() -> float:
	var faded: float

	if explosion_spell != null and explosion_spell.is_charging:
		return charge_amount_for(explosion_spell.charge_ratio())

	if _charge_fade_since == NO_TIME:
		return _charge_amount

	faded = (_clock - _charge_fade_since) / _charge_fade_seconds

	return _charge_fade_from * (1.0 - clampf(faded, 0.0, 1.0))


func _blast_at() -> float:
	if _blast_since == NO_TIME:
		return 0.0

	return blast_amount_at(_clock - _blast_since, _blast_strength)
