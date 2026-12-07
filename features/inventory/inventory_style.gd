class_name InventoryStyle
## Cores e fontes do inventário, tiradas do Genshin: cartão em degradê pela raridade, rodapé creme,
## texto bege dourado no topo e marrom-acinzentado no creme.

const BEIGE: Color = Color("d3bc8e")
const CREAM: Color = Color("ece5d8")
const CREAM_TEXT: Color = Color("495366")
const EQUIPPED_BAND: Color = Color("ffe7bb")
## Moeda dourada do dinheiro (loja e inventário).
const COIN_GOLD: Color = Color("e8b64c")
const NIGHT: Color = Color(0.11, 0.13, 0.19, 0.92)
## Degradê do cartão: do canto de cima à esquerda (escuro) ao de baixo à direita (claro).
const DARK_BY_RARITY: Dictionary[int, Color] = {
	1: Color("6a6d74"),
	2: Color("4a6b66"),
	3: Color("566e93"),
	4: Color("5e5789"),
	5: Color("6e4c3a")
}
const LIGHT_BY_RARITY: Dictionary[int, Color] = {
	1: Color("868586"),
	2: Color("519072"),
	3: Color("5392b8"),
	4: Color("9c75b7"),
	5: Color("b27330")
}
const HEADER_BY_RARITY: Dictionary[int, Color] = {
	1: Color("72778b"),
	2: Color("2a8d70"),
	3: Color("4176c2"),
	4: Color("7a59b4"),
	5: Color("bc6932"),
}
const FONT: FontFile = preload("res://art/fonts/Nunito.ttf")


static func font(weight: int) -> FontVariation:
	var variation: FontVariation = FontVariation.new()

	variation.base_font = FONT
	variation.variation_opentype = {
		TextServerManager.get_primary_interface().name_to_tag("wght"): weight
	}

	return variation


static func gradient(rarity: int) -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, DARK_BY_RARITY[rarity])
	ramp.set_color(1, LIGHT_BY_RARITY[rarity])
	texture.gradient = ramp
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 1.0)

	return texture


static func box(color: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()

	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true

	return style


static func label(text: String, size: int, color: Color, weight: int = 700) -> Label:
	var line: Label = Label.new()

	line.text = text
	line.add_theme_font_override(&"font", font(weight))
	line.add_theme_font_size_override(&"font_size", size)
	line.add_theme_color_override(&"font_color", color)

	return line


## A moeda e o texto do dinheiro no topo da tela (loja e inventário); devolve o texto para encher.
static func add_coin_badge(parent: Control, at: Vector2) -> Label:
	var coin: Panel = Panel.new()
	var coin_style: StyleBoxFlat = box(COIN_GOLD, 15)
	var amount: Label = label("", 30, COIN_GOLD, 900)

	coin_style.border_color = Color("fff1c4")
	coin_style.set_border_width_all(3)
	coin.add_theme_stylebox_override(&"panel", coin_style)
	coin.position = at
	coin.size = Vector2(30.0, 30.0)
	parent.add_child(coin)
	amount.position = at + Vector2(44.0, -8.0)
	amount.size = Vector2(240.0, 44.0)
	parent.add_child(amount)

	return amount
