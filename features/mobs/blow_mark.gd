class_name BlowMark
extends RefCounted
## A marca que o golpe corpo a corpo do jogador deixa no bicho (relatório de 2026-12-09, P12, pedido
## do dono: em vez de ficar branco inteiro, ficar vermelho no formato e na trajetória do ataque no
## corpo). Um corte risca o corpo onde o plano varrido pela lâmina o atravessa; estocada, soco,
## chute e pancada de escudo deixam uma mancha no lugar. Desenhada por cima de qualquer bicho
## (blow_mark.gdshader, material_overlay), sem textura por bicho. Magia, flecha e mordida não têm
## lâmina: seguem com o branco de sempre. Só desenho: dano, empurrão e atordoamento não mudam.

## As três versões comparadas em vídeo. `mode` é o único interruptor.
enum Mode {
	## O clarão branco de CreatureBody.FLASH_SECONDS, nada mais.
	COMO_HOJE,
	## Só o risco vermelho.
	SO_RISCO,
	## Um clarão branco curto e depois o risco.
	CLARAO_E_RISCO,
}

## Escolhido pelo Claude em 20/12 (o dono deixou a decisão com ele): é o pedido ao pé da letra, e o
## clarão curto quase não se percebia no vídeo.
const DEFAULT_MODE: Mode = Mode.SO_RISCO
## Ponto de partida de quem coordenou o pedido (clarão de 1 a 2 quadros, risco some em ~0,3 s),
## não medida nem número do dono.
const SHORT_FLASH_SECONDS: float = 2.0 / 60.0
const SECONDS: float = 0.3
## Meia largura do risco e raio da mancha, em metros (ponto de partida, a ver no vídeo em bicho
## pequeno na grama).
const STREAK_HALF_WIDTH: float = 0.05
const BLOT_RADIUS: float = 0.2
## O risco não passa disto a partir do golpe: no slime grande ele dava a volta no corpo e nos braços
## e parecia listra pintada (visto em vídeo, 20/12). Número do Claude.
const MAX_STREAK_REACH: float = 0.9
## A ponta que anda menos que isto de lado (parte do caminho dela) é estocada: mancha, não risco.
const THRUST_SIDE_SHARE: float = 0.5
const SHADER: Shader = preload("res://features/mobs/blow_mark.gdshader")

static var mode: Mode = DEFAULT_MODE

## Onde a lâmina (ou o punho) pegou, no mundo.
var center: Vector3
## Normal do plano que a lâmina varreu; zero na mancha.
var normal: Vector3
## Até onde a marca vai a partir de center (m): MAX_STREAK_REACH no risco, BLOT_RADIUS na mancha.
var reach: float

var _material: ShaderMaterial
var _local_center: Vector3
var _local_normal: Vector3
var _tween: Tween
var _is_shown: bool = false


## A marca do golpe impact, dado por context, em creature; null quando ele fica com o branco de
## sempre (modo COMO_HOJE, ou golpe que não é do corpo do jogador).
static func of(creature: Creature, impact: Impact, context: Node) -> BlowMark:
	var mark: BlowMark
	var blade: PackedVector3Array
	var struck: Vector3
	var size: Vector2

	if mode == Mode.COMO_HOJE or not context.has_method(&"blade_sweep"):
		return null

	mark = BlowMark.new()
	blade = context.blade_sweep()
	struck = CreatureShape.point_toward(creature, impact)
	size = creature.body_size()
	mark.normal = cut_normal(blade)
	mark.center = struck
	mark.reach = BLOT_RADIUS

	if not mark.normal.is_zero_approx():
		mark.reach = minf(maxf(size.x * 2.0, size.y), MAX_STREAK_REACH)

	return mark


## Quanto dura o branco antes da marca.
static func flash_seconds() -> float:
	return SHORT_FLASH_SECONDS if mode == Mode.CLARAO_E_RISCO else 0.0


## Normal do plano varrido pela lâmina de sweep (BladeTrail.sweep: base e ponta no começo do corte,
## base e ponta agora). Zero sem lâmina cortando ou quando ela veio de ponta (estocada).
static func cut_normal(sweep: PackedVector3Array) -> Vector3:
	var travel: Vector3
	var blade: Vector3
	var sideways: Vector3

	if sweep.size() < 4:
		return Vector3.ZERO

	travel = sweep[3] - sweep[1]
	blade = (sweep[3] - sweep[2]).normalized()
	sideways = travel - blade * travel.dot(blade)

	if sideways.length() <= travel.length() * THRUST_SIDE_SHARE:
		return Vector3.ZERO

	return sideways.cross(blade).normalized()


## Material ativo da marca para material_overlay (null quando apagada).
func overlay_material() -> Material:
	return _material if _is_shown else null


## A marca de golpe está visível no corpo agora.
func is_shown() -> bool:
	return _is_shown


## Acende a marca sobre body e apaga em SECONDS; on_changed atualiza o material_overlay das malhas.
func show_on(body: Node3D, mark: BlowMark, on_changed: Callable) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"half_width", STREAK_HALF_WIDTH)

	clear(on_changed)
	_local_center = body.to_local(mark.center)
	_local_normal = body.global_basis.inverse() * mark.normal
	_material.set_shader_parameter(&"reach", mark.reach)
	_is_shown = true
	_paint(1.0, body)
	on_changed.call()
	_tween = body.create_tween()
	_tween.tween_interval(flash_seconds())
	_tween.tween_method(_paint.bind(body), 1.0, 0.0, SECONDS)
	_tween.tween_callback(clear.bind(on_changed))


## Apaga a marca e cancela o Tween dela.
func clear(on_changed: Callable) -> void:
	if _tween != null:
		_tween.kill()

	if not _is_shown:
		return

	_is_shown = false
	on_changed.call()


func _paint(strength: float, body: Node3D) -> void:
	_material.set_shader_parameter(&"center", body.to_global(_local_center))
	_material.set_shader_parameter(&"normal", (body.global_basis * _local_normal).normalized())
	_material.set_shader_parameter(&"strength", strength)
