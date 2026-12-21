class_name DungeonSurfaces
extends RefCounted
## Os materiais das masmorras, um por nome de superfície das peças (tools_src/dungeon_masonry.py):
## a peça só traz o nome, e todas as masmorras dividem estes. Pedra usa o ruin_stone (manchas,
## escorrido, musgo e umidade pela posição no mundo); o resto é material comum com a cor do vértice.

const STONE_SHADER: Shader = preload("res://art/shaders/ruin_stone.gdshader")
const CAVE_SHADER: Shader = preload("res://art/shaders/cave_rock.gdshader")
const GRAIN: String = "res://art/wilds/textures/T_SpireGrain.png"
const TEXTURES: String = "res://art/town/textures/"
const LEAF_CARD: BaseMaterial3D = preload("res://art/materials/tree_leaf_card.tres")
## A folha das árvores é clara e ganha cor no vértice; a hera ganha aqui.
const IVY: Color = Color(0.3, 0.46, 0.16)

## albedo, normal e os parâmetros do ruin_stone que mudam do padrão.
const STONES: Dictionary[String, Dictionary] = {
	"rubble":
	{
		"albedo": "T_TownStone_BaseColor.png",
		"normal": "T_UnevenBrick_Normal.png",
		"tint": Color(0.85, 0.59, 0.43),
	},
	"ashlar":
	{
		"albedo": "T_TownBrick_BaseColor.png",
		"normal": "T_Brick_Normal.png",
		"tint": Color(0.85, 0.56, 0.4),
		"moss_amount": 0.5,
	},
	"trim":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.84, 0.7, 0.5),
		"moss_amount": 0.5,
	},
	"flag":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.95, 0.85, 0.68),
		"moss_amount": 0.3,
		"damp_amount": 0.0,
	},
	"soil":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.66, 0.53, 0.35),
		"moss_amount": 0.3,
		"damp_amount": 0.0,
	},
	"rock":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.46, 0.43, 0.39),
		"moss_amount": 0.4,
		"blotch_amount": 0.6,
	},
}
## A rocha das masmorras cavadas (cave_rock): os parâmetros que mudam do padrão. Arenito rosado com
## musgo, como a furna da referência; xisto escuro e molhado com veios de ferro, como a mina.
const CAVES: Dictionary[String, Dictionary] = {
	"sandstone_wall":
	{
		"color_a": Color(0.74, 0.6, 0.5),
		"color_b": Color(0.56, 0.45, 0.38),
		"color_c": Color(0.84, 0.72, 0.56),
		"moss_amount": 0.6,
	},
	"sandstone_floor":
	{
		"color_a": Color(0.74, 0.6, 0.5),
		"color_b": Color(0.56, 0.45, 0.38),
		"floor_mode": 1.0,
		"floor_color": Color(0.8, 0.62, 0.5),
		"moss_amount": 0.3,
	},
	"schist_wall":
	{
		"color_a": Color(0.26, 0.27, 0.3),
		"color_b": Color(0.17, 0.17, 0.2),
		"color_c": Color(0.36, 0.33, 0.31),
		"vein_amount": 0.5,
		"layer_axis": Vector3(0.55, 0.72, 0.42),
		"layer_spacing": 0.5,
		"moss_amount": 0.04,
		"roughness": 0.42,
		"specular": 0.55,
	},
	"schist_floor":
	{
		"color_a": Color(0.26, 0.27, 0.3),
		"color_b": Color(0.17, 0.17, 0.2),
		"floor_mode": 1.0,
		"floor_color": Color(0.38, 0.29, 0.21),
		"moss_amount": 0.0,
		"roughness": 0.6,
	},
}
## Cor, aspereza e metal dos lisos.
const PLAIN: Dictionary[String, Array] = {
	"iron": [Color(0.16, 0.15, 0.15), 0.55, 0.7],
	"cloth": [Color(0.42, 0.07, 0.06), 0.95, 0.0],
	"canvas": [Color(0.62, 0.53, 0.39), 0.95, 0.0],
	"bone": [Color(0.8, 0.75, 0.62), 0.8, 0.0],
	"gold": [Color(0.66, 0.47, 0.18), 0.4, 0.8],
	"dark": [Color(0.025, 0.025, 0.03), 1.0, 0.0],
	"grass": [Color(0.4, 0.56, 0.16), 0.95, 0.0],
	"ore": [Color(0.55, 0.28, 0.12), 0.6, 0.3],
	"straw": [Color(0.6, 0.5, 0.28), 1.0, 0.0],
	"ice": [Color(0.75, 0.88, 0.95), 0.15, 0.0],
}
const WOOD: Dictionary[String, Color] = {
	"wood": Color(0.72, 0.66, 0.6),
	"plank": Color(0.7, 0.62, 0.5),
}
const TWO_SIDED: Array[String] = ["cloth", "canvas", "grass"]
## Cor e força do que brilha sozinho.
const GLOWS: Dictionary[String, Array] = {
	"ember": [Color(1.0, 0.42, 0.1), 2.4],
	"crystal": [Color(0.35, 0.62, 0.9), 0.7],
	"lamp": [Color(1.0, 0.72, 0.38), 4.0],
	"glowcap": [Color(0.45, 0.95, 0.8), 1.6],
}

static var _by_slot: Dictionary[String, Material] = {}


static func of(slot: String) -> Material:
	if not _by_slot.has(slot):
		_by_slot[slot] = _build(slot)

	return _by_slot[slot]


static func _build(slot: String) -> Material:
	if STONES.has(slot):
		return _stone(STONES[slot])

	if CAVES.has(slot):
		return _cave(CAVES[slot])

	if slot == "turf":
		return WildsChunkView.GROUND_MATERIAL

	if slot == "leaf":
		return _ivy()

	if WOOD.has(slot):
		return _wood(WOOD[slot])

	return _plain(slot)


static func _stone(look: Dictionary) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = STONE_SHADER
	material.set_shader_parameter(&"albedo_texture", load(TEXTURES + look["albedo"]))
	material.set_shader_parameter(&"normal_texture", load(TEXTURES + look["normal"]))

	for parameter: String in look:
		if parameter not in ["albedo", "normal"]:
			material.set_shader_parameter(parameter, look[parameter])

	return material


static func _cave(look: Dictionary) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = CAVE_SHADER
	material.set_shader_parameter(&"grain_texture", load(GRAIN))
	material.set_shader_parameter(&"detail_texture", load(TEXTURES + "T_FarmSoil_BaseColor.png"))

	for parameter: String in look:
		material.set_shader_parameter(parameter, look[parameter])

	return material


static func _ivy() -> BaseMaterial3D:
	var material: BaseMaterial3D = LEAF_CARD.duplicate()

	material.albedo_color = IVY

	return material


static func _wood(tint: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = _tinted(tint, 0.9)

	material.albedo_texture = load(TEXTURES + "T_WoodTrim_BaseColor.png")
	material.normal_enabled = true
	material.normal_texture = load(TEXTURES + "T_WoodTrim_Normal.png")

	return material


static func _plain(slot: String) -> StandardMaterial3D:
	var look: Array = PLAIN.get(slot, [GLOWS.get(slot, [Color.MAGENTA])[0], 0.5, 0.0])
	var material: StandardMaterial3D = _tinted(look[0], look[1])

	material.metallic = look[2]

	if slot in TWO_SIDED:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED

	if GLOWS.has(slot):
		material.emission_enabled = true
		material.emission = GLOWS[slot][0]
		material.emission_energy_multiplier = GLOWS[slot][1]

	return material


static func _tinted(color: Color, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.albedo_color = color
	material.roughness = roughness
	material.vertex_color_use_as_albedo = true

	return material
