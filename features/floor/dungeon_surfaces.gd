class_name DungeonSurfaces
extends RefCounted
## Os materiais das masmorras, um por nome de superfície das peças (tools_src/dungeon_masonry.py):
## a peça só traz o nome, e todas as masmorras dividem estes. Pedra usa o ruin_stone (manchas,
## escorrido, musgo e umidade pela posição no mundo); o resto é material comum com a cor do vértice
## e o grão do SurfaceGrain.

const STONE_SHADER: Shader = preload("res://art/shaders/ruin_stone.gdshader")
const TEXTURES: String = "res://art/town/textures/"
const LEAF_CARD: BaseMaterial3D = preload("res://art/materials/leaf_card_plain.tres")
## O vitral dos salões da masmorra fechada (HallsPlan).
const GLASS_SHADER: Shader = preload("res://art/shaders/moon_glass.gdshader")
const COALS_SHADER: Shader = preload("res://art/shaders/hot_coals.gdshader")
const CANVAS_SHADER: Shader = preload("res://art/shaders/oil_canvas.gdshader")
const CLOTH_SHADER: Shader = preload("res://art/shaders/hall_cloth.gdshader")
const VAULT_SHADER: Shader = preload("res://art/shaders/painted_vault.gdshader")
## O que muda do padrão do sombreador. Das duas abóbadas pintadas, o céu do observatório é o
## padrão; a da corte, um vinho quase preto com losangos de ouro em fileira.
const PAINTED: Dictionary[String, Dictionary] = {
	"arms_worn": {"worn": 0.58},
	"court_vault":
	{
		"ground": Color(0.3, 0.03, 0.06),
		"cell": 0.95,
		"size": 0.27,
		"points": 4.0,
		"order": 1.0,
		"own_light": 0.13,
	},
}
## Superfícies que são um sombreador só, sem textura de pedra nem cor daqui: o vitral e, nos fogos
## dos salões (tools_src/build_dungeon_kit_hearth.py), a brasa, a cera e a chama das velas; na
## galeria (build_dungeon_kit_gallery.py), as telas e o claro das velas em volta delas.
const SHADED: Dictionary[String, Shader] = {
	"moonglass": GLASS_SHADER,
	"coals": COALS_SHADER,
	"wax": preload("res://art/shaders/candle_wax.gdshader"),
	"candle_flame": preload("res://art/shaders/candle_flame.gdshader"),
	"oil": CANVAS_SHADER,
	"candle_glow": preload("res://art/shaders/candle_glow.gdshader"),
	"arms": CANVAS_SHADER,
	"arms_worn": CANVAS_SHADER,
	"arms_cloth": CLOTH_SHADER,
	"night_vault": VAULT_SHADER,
	"court_vault": VAULT_SHADER,
}
const FIRE_NOISE: Texture2D = preload("res://art/materials/fire_noise.tres")
## Os quadros da galeria, todos numa folha (tools_src/paint_gallery.py).
const PAINTINGS: Texture2D = preload("res://art/dungeons/paintings.jpg")
## Os brasões, as cartas do céu e as tapeçarias dos salões (NobleHalls), também numa folha só
## (tools_src/paint_arms.py).
const ARMS: Texture2D = preload("res://art/dungeons/arms.png")
## O desenho da pedra polida (tools_src/paint_marble.py) e quantos metros ele cobre.
const MARBLE: Texture2D = preload("res://art/dungeons/marble.png")
const MARBLE_METRES: float = 2.3
## As armas e os escudos de verdade nas paredes e nos armeiros (build_dungeon_kit_sworn.py): o
## material é o do modelo delas, e a cor do vértice diz o quanto o tempo já lhes tirou de brilho.
const BORROWED: Dictionary[String, String] = {
	"M_WeaponWood": "res://art/weapons/espada_longa.glb",
	"M_TownMetal": "res://art/weapons/espada_longa.glb",
	"M_TownPaint": "res://art/weapons/broquel.glb",
	"M_ShieldFace": "res://art/weapons/escudo_do_juramento.glb",
	"M_ArmorLeather": "res://art/weapons/escudo_do_juramento.glb",
	"M_ArmorRim": "res://art/weapons/escudo_do_juramento.glb",
	"M_ArmorPlate": "res://art/weapons/escudo_do_juramento.glb",
}
## A folha das árvores é clara e ganha cor no vértice; a hera ganha aqui.
const IVY: Color = Color(0.3, 0.46, 0.16)

## albedo, normal e os parâmetros do ruin_stone que mudam do padrão.
const STONES: Dictionary[String, Dictionary] = {
	"rubble":
	{
		"albedo": "T_TownStone_BaseColor.png",
		"normal": "T_UnevenBrick_Normal.png",
		"rough": "T_UnevenBrick_Roughness.png",
		"tint": Color(0.85, 0.59, 0.43),
	},
	"ashlar":
	{
		"albedo": "T_TownBrick_BaseColor.png",
		"normal": "T_Brick_Normal.png",
		"rough": "T_Brick_Roughness.png",
		"tint": Color(0.85, 0.56, 0.4),
		"moss_amount": 0.5,
	},
	# O pano da abóbada: a mesma pedra lavrada, seca e lisa.
	"vault":
	{
		"albedo": "T_TownBrick_BaseColor.png",
		"normal": "T_Brick_Normal.png",
		"rough": "T_Brick_Roughness.png",
		"tint": Color(0.85, 0.62, 0.48),
		"moss_amount": 0.0,
		"damp_amount": 0.0,
		"normal_strength": 0.5,
	},
	"trim":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.84, 0.7, 0.5),
		"moss_amount": 0.5,
	},
	# A pedra de escultura: mais clara e mais lisa, para a forma falar por si.
	"statue":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.95, 0.83, 0.64),
		"moss_amount": 0.4,
		"normal_strength": 0.45,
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
		"moss_amount": 0.7,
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
	"slate":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.3, 0.42, 0.56),
		"moss_amount": 0.3,
		"damp_amount": 0.0,
	},
	"root":
	{
		"albedo": "T_FarmSoil_BaseColor.png",
		"normal": "T_Plaster_Normal.png",
		"tint": Color(0.5, 0.4, 0.31),
		"moss_amount": 0.35,
		"blotch_amount": 0.7,
	},
}
## Cor, aspereza e metal dos lisos.
const PLAIN: Dictionary[String, Array] = {
	"iron": [Color(0.16, 0.15, 0.15), 0.55, 0.7],
	"cloth": [Color(0.42, 0.07, 0.06), 0.95, 0.0],
	"canvas": [Color(0.62, 0.53, 0.39), 0.95, 0.0],
	"bone": [Color(0.8, 0.75, 0.62), 0.8, 0.0],
	"gold": [Color(0.66, 0.47, 0.18), 0.4, 0.8],
	"ice": [Color(0.56, 0.76, 0.88), 0.14, 0.0],
	"frost": [Color(0.66, 0.73, 0.82), 0.9, 0.0],
	"goo": [Color(0.17, 0.36, 0.08, 0.84), 0.16, 0.0],
	"fungus": [Color(1.0, 0.7, 0.3), 0.7, 0.0],
	"rust": [Color(0.3, 0.17, 0.11), 0.82, 0.45],
	"dark": [Color(0.025, 0.025, 0.03), 1.0, 0.0],
	"grass": [Color(0.4, 0.56, 0.16), 0.95, 0.0],
	"sewage": [Color(0.07, 0.16, 0.05, 0.84), 0.12, 0.0],
	# A galeria do senhor do castelo: o ouro das molduras, o bronze, o mármore (das estátuas e do
	# piso, claro ou escuro pelo vértice), a louça pintada e o vidro das vitrines.
	"gilt": [Color(0.88, 0.62, 0.26), 0.36, 0.7],
	"bronze": [Color(0.42, 0.28, 0.15), 0.42, 0.75],
	"marble": [Color.WHITE, 0.34, 0.0],
	# O piso de mármore dos salões: gasto de tanto pé, não devolve o fogo como um espelho.
	"pavement": [Color.WHITE, 0.66, 0.0],
	"glaze": [Color.WHITE, 0.16, 0.0],
	"case_glass": [Color(0.8, 0.9, 1.0, 0.1), 0.04, 0.0],
}
const WOOD: Dictionary[String, Color] = {
	"wood": Color(0.72, 0.66, 0.6),
	"plank": Color(0.7, 0.62, 0.5),
	"mahogany": Color(0.44, 0.22, 0.16),
}
## A masmorra das armaduras: a mesma pedra, fria, escura e quase sem musgo.
const COLD: Dictionary = {
	"moss_amount": 0.22,
	"moss_color": Color(0.2, 0.24, 0.13),
	"aged_tint": Color(0.92, 0.95, 0.98),
	"streak_amount": 0.4,
}
const COLD_TINTS: Dictionary[String, Color] = {
	"rubble": Color(0.42, 0.42, 0.44),
	"ashlar": Color(0.42, 0.43, 0.47),
	"vault": Color(0.4, 0.42, 0.48),
	"trim": Color(0.42, 0.42, 0.44),
	"statue": Color(0.54, 0.54, 0.56),
	"flag": Color(0.36, 0.35, 0.36),
	"soil": Color(0.27, 0.25, 0.23),
	"rock": Color(0.27, 0.27, 0.29),
	"slate": Color(0.24, 0.27, 0.32),
}
## A madeira de lá é cinza de chuva, e o mato, seco.
const COLD_WOOD: Dictionary[String, Color] = {
	"wood": Color(0.33, 0.31, 0.3),
	"plank": Color(0.42, 0.4, 0.38),
}
## Mato, pano e ouro.
const COLD_PLAIN: Dictionary[String, Color] = {
	"grass": Color(0.2, 0.2, 0.12),
	"cloth": Color(0.2, 0.035, 0.035),
	"gold": Color(0.42, 0.31, 0.15),
}
const TWO_SIDED: Array[String] = ["cloth", "canvas", "grass"]
## Cor e força do que brilha sozinho.
const GLOWS: Dictionary[String, Array] = {
	"ember": [Color(1.0, 0.42, 0.1), 2.4],
	"crystal": [Color(0.35, 0.62, 0.9), 0.7],
	"sliver": [Color(0.16, 0.72, 0.95), 2.0],
	"lamp": [Color(1.0, 0.68, 0.3), 4.5],
	"goo": [Color(0.25, 0.6, 0.1), 0.1],
	"fungus": [Color(1.0, 0.6, 0.2), 2.6],
}

static var _by_slot: Dictionary[String, Material] = {}


static func of(slot: String) -> Material:
	if not _by_slot.has(slot):
		_by_slot[slot] = _build(slot)

	return _by_slot[slot]


## A versão fria de um material destes (pedra, madeira e mato); os outros voltam como vieram.
static func cold(material: Material) -> Material:
	var known: Array = (COLD_TINTS.keys() + COLD_WOOD.keys() + COLD_PLAIN.keys()).filter(
		func(one: String) -> bool: return _by_slot.get(one) == material
	)

	if known.is_empty():
		return material

	var slot: String = known[0]

	if not _by_slot.has("cold_" + slot):
		_by_slot["cold_" + slot] = _chilled(slot)

	return _by_slot["cold_" + slot]


static func _chilled(slot: String) -> Material:
	if COLD_WOOD.has(slot):
		return _wood(COLD_WOOD[slot])

	if COLD_TINTS.has(slot):
		return _stone(STONES[slot].merged(COLD, true).merged({"tint": COLD_TINTS[slot]}, true))

	var plain: StandardMaterial3D = of(slot).duplicate()

	plain.albedo_color = COLD_PLAIN[slot]

	return plain


static func _build(slot: String) -> Material:
	if STONES.has(slot):
		return _stone(STONES[slot])

	if slot == "leaf":
		return _ivy()

	if SHADED.has(slot):
		return _shaded(slot)

	if BORROWED.has(slot):
		return _borrowed(slot)

	if WOOD.has(slot):
		return _wood(WOOD[slot])

	return _plain(slot)


static func _stone(look: Dictionary) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = STONE_SHADER
	material.set_shader_parameter(&"albedo_texture", load(TEXTURES + look["albedo"]))
	material.set_shader_parameter(&"normal_texture", load(TEXTURES + look["normal"]))

	if look.has("rough"):
		material.set_shader_parameter(&"roughness_texture", load(TEXTURES + look["rough"]))

	for parameter: String in look:
		if parameter not in ["albedo", "normal", "rough"]:
			material.set_shader_parameter(parameter, look[parameter])

	return material


static func _shaded(slot: String) -> ShaderMaterial:
	var shader: Shader = SHADED[slot]
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = shader

	if shader == COALS_SHADER:
		material.set_shader_parameter(&"noise_texture", FIRE_NOISE)

	if shader == CANVAS_SHADER:
		material.set_shader_parameter(&"paintings", PAINTINGS if slot == "oil" else ARMS)

	for parameter: String in PAINTED.get(slot, {}):
		material.set_shader_parameter(parameter, PAINTED[slot][parameter])

	if shader == CLOTH_SHADER:
		material.set_shader_parameter(&"drawing", ARMS)

	return material


## O material com esse nome no modelo de onde ele vem.
static func _borrowed(slot: String) -> BaseMaterial3D:
	var model: Node = (load(BORROWED[slot]) as PackedScene).instantiate()
	var material: BaseMaterial3D

	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh

		for surface in mesh.get_surface_count():
			if mesh.surface_get_material(surface).resource_name == slot:
				material = mesh.surface_get_material(surface).duplicate()

	model.free()
	material.vertex_color_use_as_albedo = true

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
	SurfaceGrain.put_roughness_on(material, "wood")

	return material


static func _plain(slot: String) -> StandardMaterial3D:
	var look: Array = PLAIN.get(slot, [GLOWS.get(slot, [Color.MAGENTA])[0], 0.5, 0.0])
	var material: StandardMaterial3D = _tinted(look[0], look[1])

	material.metallic = look[2]

	if SurfaceGrain.LOOKS.has(slot):
		SurfaceGrain.put_on(material, slot)

	# Pela posição no mundo: as lajes do piso são a mesma peça e cada uma tem de ser outra pedra.
	if slot in ["marble", "pavement"]:
		material.albedo_texture = MARBLE
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE / MARBLE_METRES

	if slot in TWO_SIDED:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED

	if look[0].a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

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
