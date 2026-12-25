class_name WildsWaterParts
extends RefCounted
## As casas de Eastwater, a vila que vive da chuva que guarda, e o marco dela (tools_src/
## build_eastwater.py): paredes caiadas debaixo de cones de pedra seca com um sinal pintado de cal,
## e a Casa da Água, cisterna de cúpula com quatro torres de vento. Nenhum outro lugar tem estas
## peças. À parte de WildsPlaceParts.SPECS para caber (WildsPlaceParts.spec_of acha aqui); os
## números começam em 2300 para não cruzar com as outras. Tamanhos e caixas são do Claude.

enum Part {
	TRULLO_PAIR = 2300,
	TRULLO_THREE,
	TRULLO_PORCH,
	TRULLO_LONG,
	TRULLO_TALL,
	WATER_HOUSE,
	WATER_HOUSE_FAR,
	RAIN_GATE,
	RAIN_GATE_FAR,
}

const MODEL_PATH: String = "res://art/eastwater/%s.gltf"
const FAR_SUFFIX: String = "_far"
## O lote de cada casa: largura, altura da parede e fundo.
const HOMES: Dictionary[Part, Vector3] = {
	Part.TRULLO_PAIR: Vector3(8.8, 2.9, 6.6),
	Part.TRULLO_THREE: Vector3(10.8, 3.0, 8.6),
	Part.TRULLO_PORCH: Vector3(7.2, 2.8, 8.4),
	Part.TRULLO_LONG: Vector3(10.8, 3.4, 7.0),
	Part.TRULLO_TALL: Vector3(8.0, 5.5, 9.0),
}
const WATER_HOUSE_SIZE: Vector3 = Vector3(16.6, 26.0, 17.2)
## A peça de perto e a de longe, que entra a NEAR metros.
const FAR_OF: Dictionary[Part, Part] = {
	Part.WATER_HOUSE: Part.WATER_HOUSE_FAR,
	Part.RAIN_GATE: Part.RAIN_GATE_FAR,
}
const NEAR: float = 75.0
## Colisão: [meio (de lado, para o fundo da fachada), tamanho] de cada corpo da peça. A caixa do
## lote inteiro fecharia o alpendre e poria parede no ar atrás dos cones.
const BLOCKS: Dictionary[Part, Array] = {
	Part.TRULLO_PAIR:
	[
		[Vector2(-1.4, 3.2), Vector3(5.8, 2.9, 6.4)],
		[Vector2(2.9, 3.6), Vector3(2.8, 2.5, 4.0)],
		[Vector2(3.9, 1.05), Vector3(0.8, 1.1, 0.8)],
	],
	Part.TRULLO_THREE:
	[
		[Vector2(-3.45, 2.95), Vector3(3.7, 2.6, 4.5)],
		[Vector2(3.45, 2.95), Vector3(3.7, 2.6, 4.5)],
		[Vector2(0.0, 4.2), Vector3(3.2, 3.0, 8.4)],
	],
	Part.TRULLO_PORCH:
	[
		[Vector2(0.0, 5.25), Vector3(6.8, 2.8, 5.9)],
		[Vector2(-3.15, 0.2), Vector3(0.7, 2.7, 0.5)],
		[Vector2(0.0, 0.13), Vector3(1.0, 2.7, 0.3)],
		[Vector2(3.15, 0.2), Vector3(0.7, 2.7, 0.5)],
	],
	Part.TRULLO_LONG:
	[
		[Vector2(-1.65, 2.9), Vector3(7.3, 3.4, 5.8)],
		[Vector2(3.65, 2.75), Vector3(3.3, 2.6, 4.5)],
		[Vector2(-2.8, 6.35), Vector3(4.7, 1.5, 1.0)],
	],
	Part.TRULLO_TALL:
	[
		[Vector2(-0.35, 3.4), Vector3(6.7, 5.5, 6.8)],
		[Vector2(-0.4, 7.8), Vector3(5.2, 2.4, 2.0)],
		[Vector2(3.55, 0.9), Vector3(0.8, 1.1, 1.8)],
	],
	Part.WATER_HOUSE:
	[
		[Vector2(0.0, 9.6), Vector3(12.4, 6.6, 8.4)],
		[Vector2(0.0, 9.6), Vector3(8.4, 6.6, 12.4)],
		[Vector2(-6.0, 3.6), Vector3(2.4, 15.0, 2.4)],
		[Vector2(6.0, 3.6), Vector3(2.4, 15.0, 2.4)],
		[Vector2(-6.0, 15.6), Vector3(2.4, 15.0, 2.4)],
		[Vector2(6.0, 15.6), Vector3(2.4, 15.0, 2.4)],
		[Vector2(-2.5, 2.1), Vector3(1.4, 8.6, 4.2)],
		[Vector2(2.5, 2.1), Vector3(1.4, 8.6, 4.2)],
	],
}


static func has(part: int) -> bool:
	return Part.values().has(part)


static func spec_of(part: int) -> Dictionary:
	var file: String = MODEL_PATH % (Part.find_key(part) as String).to_lower()

	if FAR_OF.find_key(part) != null:
		return {"model": file, "range": WildsPlaceParts.FAR_RANGE, "near": NEAR, "shadow": true}

	if FAR_OF.has(part):
		var spec: Dictionary = {
			"model": file, "range": NEAR, "shadow": true, "distant": FAR_OF[part]
		}

		if BLOCKS.has(part):
			spec["blocks"] = BLOCKS[part]
			spec["size"] = WATER_HOUSE_SIZE

		return spec

	return {
		"model": file.replace(".gltf", FAR_SUFFIX + ".gltf"),
		"close": file,
		"home": Transform3D.IDENTITY,
		"size": HOMES[part],
		"blocks": BLOCKS[part],
	}
