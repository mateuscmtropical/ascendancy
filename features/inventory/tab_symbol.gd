class_name TabSymbol
extends Control
## O símbolo de uma aba do trilho, em silhueta chapada como os ícones do Genshin: espada na
## diagonal para Armas, cristal lapidado para Materiais. A cor troca com a aba escolhida.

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


## As arestas das facetas contrastam com a cor do símbolo: escuras no claro, claras no escuro.
func _facet_color() -> Color:
	var is_light: bool = color.get_luminance() > 0.5

	return Color(0.0, 0.0, 0.0, 0.35) if is_light else Color(1.0, 1.0, 1.0, 0.5)
