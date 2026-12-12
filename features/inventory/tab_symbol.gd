class_name TabSymbol
extends Control
## O símbolo de uma aba do trilho, em silhueta chapada como os ícones do Genshin: espada na
## diagonal para Armas, manto com gola para Roupas, cristal lapidado para Materiais, frasco
## redondo para Consumíveis e elmo de frente para Equipamento. A cor troca com a aba escolhida.

## A espada é fina: maior que o cristal para os dois pesarem igual no trilho.
const SWORD_SCALE: float = 1.25

var tab: ItemCatalog.Tab = ItemCatalog.Tab.WEAPONS:
	set(value):
		tab = value
		queue_redraw()
var color: Color = InventoryStyle.BEIGE:
	set(value):
		color = value
		queue_redraw()

var _drawers: Dictionary[ItemCatalog.Tab, Callable] = {
	ItemCatalog.Tab.WEAPONS: _draw_sword,
	ItemCatalog.Tab.MATERIALS: _draw_crystal,
	ItemCatalog.Tab.CONSUMABLES: _draw_flask,
	ItemCatalog.Tab.APPAREL: _draw_coat,
	ItemCatalog.Tab.EQUIPMENT: _draw_helm,
}


func _draw() -> void:
	var drawer: Callable = _drawers[tab]

	drawer.call(size * 0.5, minf(size.x, size.y))


func _draw_sword(center: Vector2, symbol_span: float) -> void:
	var span: float = symbol_span * SWORD_SCALE
	var along: Vector2 = Vector2(1.0, -1.0).normalized()
	var across: Vector2 = Vector2(1.0, 1.0).normalized()
	var hilt: Vector2 = center - along * span * 0.1
	var blade_end: Vector2 = center + along * span * 0.26
	var tip: Vector2 = center + along * span * 0.36
	var blade_width: float = span * 0.06
	var guard_reach: float = span * 0.15
	var guard_width: float = span * 0.045
	var grip_end: Vector2 = hilt - along * span * 0.15
	var blade: PackedVector2Array = PackedVector2Array(
		[
			hilt + across * blade_width,
			blade_end + across * blade_width,
			tip,
			blade_end - across * blade_width,
			hilt - across * blade_width,
		]
	)

	draw_colored_polygon(blade, color)
	draw_line(hilt + across * guard_reach, hilt - across * guard_reach, color, guard_width * 2.0)
	draw_line(hilt, grip_end, color, span * 0.055)
	draw_circle(grip_end - along * span * 0.03, span * 0.05, color)


func _draw_crystal(center: Vector2, span: float) -> void:
	var top_left: Vector2 = center + Vector2(-0.19, -0.3) * span
	var top_right: Vector2 = center + Vector2(0.19, -0.3) * span
	var waist_right: Vector2 = center + Vector2(0.34, -0.1) * span
	var bottom: Vector2 = center + Vector2(0.0, 0.36) * span
	var waist_left: Vector2 = center + Vector2(-0.34, -0.1) * span
	var inner_left: Vector2 = center + Vector2(-0.1, -0.1) * span
	var inner_right: Vector2 = center + Vector2(0.1, -0.1) * span
	var facet: Color = _facet_color()
	var facet_width: float = maxf(1.0, span * 0.03)
	var outline: PackedVector2Array = PackedVector2Array(
		[top_left, top_right, waist_right, bottom, waist_left]
	)

	draw_colored_polygon(outline, color)
	draw_line(waist_left, waist_right, facet, facet_width, true)
	draw_polyline(PackedVector2Array([top_left, inner_left, bottom]), facet, facet_width, true)
	draw_polyline(PackedVector2Array([top_right, inner_right, bottom]), facet, facet_width, true)


## Frasco de poção: bojo redondo, gargalo e rolha, com o nível do líquido marcado.
func _draw_flask(center: Vector2, span: float) -> void:
	var belly: Vector2 = center + Vector2(0.0, 0.1) * span
	var neck_top: Vector2 = center + Vector2(0.0, -0.3) * span
	var facet: Color = _facet_color()
	var line_width: float = maxf(1.0, span * 0.03)

	draw_circle(belly, span * 0.26, color)
	draw_line(belly, neck_top, color, span * 0.16)
	draw_line(neck_top, neck_top + Vector2(0.0, -0.06) * span, color, span * 0.22)
	draw_line(
		belly + Vector2(-0.2, 0.02) * span,
		belly + Vector2(0.2, 0.02) * span,
		facet,
		line_width,
		true
	)


## Sobretudo aberto: ombros largos, abas que descem até a barra e a gola em V.
func _draw_coat(center: Vector2, span: float) -> void:
	var facet: Color = _facet_color()
	var line_width: float = maxf(1.0, span * 0.03)
	var outline: PackedVector2Array = PackedVector2Array(
		[
			center + Vector2(-0.12, -0.34) * span,
			center + Vector2(0.12, -0.34) * span,
			center + Vector2(0.34, -0.22) * span,
			center + Vector2(0.3, 0.36) * span,
			center + Vector2(-0.3, 0.36) * span,
			center + Vector2(-0.34, -0.22) * span,
		]
	)

	draw_colored_polygon(outline, color)
	draw_polyline(
		PackedVector2Array(
			[
				center + Vector2(-0.12, -0.34) * span,
				center + Vector2(0.0, -0.08) * span,
				center + Vector2(0.12, -0.34) * span,
			]
		),
		facet,
		line_width * 1.5,
		true
	)
	draw_line(
		center + Vector2(0.0, -0.08) * span, center + Vector2(0.0, 0.36) * span, facet, line_width
	)


## Elmo de frente: cúpula, aba larga e a fresta dos olhos.
func _draw_helm(center: Vector2, span: float) -> void:
	var dome: Vector2 = center + Vector2(0.0, -0.02) * span

	draw_circle(dome, span * 0.26, color)
	draw_rect(Rect2(dome + Vector2(-0.26, 0.0) * span, Vector2(0.52, 0.26) * span), color)
	draw_line(
		center + Vector2(-0.38, 0.08) * span,
		center + Vector2(0.38, 0.08) * span,
		color,
		span * 0.08
	)
	draw_line(
		dome + Vector2(-0.16, 0.18) * span,
		dome + Vector2(0.16, 0.18) * span,
		_facet_color(),
		maxf(2.0, span * 0.06)
	)


## As arestas das facetas contrastam com a cor do símbolo: escuras no claro, claras no escuro.
func _facet_color() -> Color:
	var is_light: bool = color.get_luminance() > 0.5

	return Color(0.0, 0.0, 0.0, 0.35) if is_light else Color(1.0, 1.0, 1.0, 0.5)
