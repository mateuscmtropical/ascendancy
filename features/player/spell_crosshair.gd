class_name SpellCrosshair
extends Control
## A mira das magias (SpellWheel): quatro traços em volta de um ponto, no meio da tela ou em cima do
## alvo travado, com contorno escuro para aparecer no céu claro. Carregando a bola de fogo, embaixo
## dela, uma marca por nível (FireballLevels): cheia a que a carga já alcançou, vazada a que ainda
## dá para alcançar e apagada a que pede mais inteligência (ou mana).

const GAP: float = 5.0
const ARM: float = 9.0
const WIDTH: float = 2.0
const OUTLINE: float = 2.0
const DOT: float = 1.6
const COLOR: Color = Color(1.0, 0.97, 0.9, 0.95)
const OUTLINE_COLOR: Color = Color(0.17, 0.13, 0.21, 0.6)
const ARMS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
## As marcas dos níveis: distância do meio, entre elas e meio lado do losango (px); a que acabou de
## encher salta e assenta.
const PIPS_BELOW: float = 34.0
const PIP_GAP: float = 20.0
const PIP_SIZE: float = 6.0
const PIP_POP: float = 0.9
const PIP_POP_SECONDS: float = 0.25
const LOCKED_ALPHA: float = 0.28

var player: PlayerController
## A bola de fogo carregando agora, ou null: sem marcas.
var fireball: FireballSpell

var _level: int = 0
var _pop_left: float = 0.0


func _ready() -> void:
	# Âncoras E margens, como na RadialDial: só as âncoras deixavam a mira no canto da tela.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return

	_pop_left = maxf(_pop_left - delta, 0.0)

	if fireball != null and fireball.level_now() != _level:
		_level = fireball.level_now()
		_pop_left = PIP_POP_SECONDS

	queue_redraw()


## Liga a mira para spell.
func show_for(spell: Node3D) -> void:
	fireball = spell as FireballSpell
	_level = 0
	_pop_left = 0.0
	visible = true


func _draw() -> void:
	var center: Vector2 = _center()

	for arm in ARMS:
		var start: Vector2 = center + arm * GAP
		var end: Vector2 = center + arm * (GAP + ARM)

		draw_line(start - arm, end + arm, OUTLINE_COLOR, WIDTH + OUTLINE * 2.0)
		draw_line(start, end, COLOR, WIDTH)

	draw_circle(center, DOT + OUTLINE, OUTLINE_COLOR)
	draw_circle(center, DOT, COLOR)

	if fireball != null:
		_draw_pips(center + Vector2.DOWN * PIPS_BELOW)


func _draw_pips(middle: Vector2) -> void:
	var count: int = FireballLevels.table().count()
	var top: int = fireball.top_level()

	for index in count:
		var level: int = index + 1
		var spot: Vector2 = middle + Vector2.RIGHT * PIP_GAP * (index - (count - 1) / 2.0)
		var color: Color = _pip_color(level)
		var pop: float = _pop_left / PIP_POP_SECONDS if level == _level else 0.0
		var side: float = PIP_SIZE * (1.0 + PIP_POP * pop)

		if level > top:
			color = Color(COLOR, LOCKED_ALPHA)
			side *= 0.6

		draw_colored_polygon(_diamond(spot, side + OUTLINE), OUTLINE_COLOR)

		if level <= _level:
			draw_colored_polygon(_diamond(spot, side), color.lerp(Color.WHITE, pop))
		else:
			var outline: PackedVector2Array = _diamond(spot, side)

			outline.append(outline[0])
			draw_polyline(outline, color, WIDTH * 0.75, true)


## A cor da bola no fim desse nível.
static func _pip_color(level: int) -> Color:
	var charge: float = FireballLevels.table().top_of(level) / FireballSpell.FULL_CHARGE_SECONDS

	return Fireball.glow_color_for(charge)


static func _diamond(spot: Vector2, side: float) -> PackedVector2Array:
	return PackedVector2Array(
		[
			spot + Vector2.UP * side,
			spot + Vector2.RIGHT * side,
			spot + Vector2.DOWN * side,
			spot + Vector2.LEFT * side,
		]
	)


## O meio da tela, ou o alvo travado na tela (a magia vai nele).
func _center() -> Vector2:
	var lock: TargetLock = player.get_node_or_null(^"TargetLock") as TargetLock
	var camera: Camera3D = get_viewport().get_camera_3d()
	var point: Vector3 = lock.aim_point() if lock != null else Vector3.INF

	if not point.is_finite() or camera == null or camera.is_position_behind(point):
		return (size / 2.0).round()

	return camera.unproject_position(point).round()
