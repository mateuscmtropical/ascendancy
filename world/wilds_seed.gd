class_name WildsSeed
extends RefCounted
## Sementes do mundo gerado fora da cidade. Cada etapa da geração (camada) de cada pedaço do
## mundo tira a sua semente daqui, por hash; nenhuma etapa divide gerador de sorteio com outra,
## então mudar uma não desloca o resultado das demais.

## Etapas da geração. Os campos de ruído (CONTINENT a HUMIDITY) são globais: usam a semente da
## camada com cx = cy = 0. As de sorteio por pedaço (FLORA em diante) usam as coordenadas dele.
enum Layer {
	CONTINENT,
	HILLS,
	HILLINESS,
	MOUNTAIN_MASK,
	MOUNTAIN_RIDGES,
	TEMPERATURE,
	HUMIDITY,
	RIVERS,
	RIVER_MEANDER,
	FLORA,
	FRUIT,
	FAUNA,
	CLUTTER,
	LAIR,
	PLACE,
	CRAGS,
	COPSES,
	LEDGES,
	POND_TREES,
	LEDGE_ROCKS,
}

## Sobe a cada mudança que altera o mundo gerado por uma mesma semente (o join de rede compara).
## 10: vilas acabadas, masmorras, forte e acampamento novos juntos (21/12).
## 11: a masmorra das armaduras vivas, em dois patamares, no lugar do castelo (22/12).
## 12: estradas, Glasshaven, arcos longos e Old Barrow (22/12).
## 13: Westfold e os rios que chegam ao lago sem degrau (23/12).
## 14: os Arcos Longos até Eastwater, a garganta e o corte na serra (24/12).
## 17: a beira das estradas, limpa onde há um lugar (24/12).
## 18: falésias em degraus nas montanhas (24/12).
## 19: casas, lavouras e caminhos em volta da vila inicial, com o chão mais manso (24/12).
## 20: lagoas com enseadas e clareiras de terra na relva (24/12).
## 22: as aldeias dos slimes grandes, com a clareira e a trilha de cada uma (24/12).
## 23: pedras soltas em grupos, árvores de copa em camadas e morros mais altos no campo (24/12).
## 24: capões de mato no campo, com menos árvores soltas entre eles, e pedras maiores (24/12).
## 25: Holdfast, o monte, a garganta e a lagoa da árvore que segura um elo (24/12).
## 26: degraus baixos de pedra no campo aberto (25/12).
## 27: a estufa e a praça de Glasshaven, com as ruas em volta delas (25/12).
## 28: a roça em volta das cidades, das vilas e dos postos, com sebes e pomares (25/12).
## 29: as casas de cone, a Casa da Água de Eastwater e a praça do cone de Glasshaven (25/12).
## 30: os achados no meio da lavoura, com a cultura aberta em volta deles (25/12).
## 31: árvores de outono em volta das lagoas, pedras ao pé dos degraus (25/12).
## 32: as cinco pontes das estradas, com o rio livre por baixo e a trilha até a água; a estrada do
## castelo e a trilha da caverna do morro por outro caminho (25/12).
const GENERATOR_VERSION: int = 32
## Camadas de sorteio por espécie somam o índice dela a partir daqui.
const KIND_LAYER_STEP: int = 100
const MASK_32_BITS: int = 0xFFFFFFFF
const FNV_OFFSET: int = 2166136261
const FNV_PRIME: int = 16777619
const AVALANCHE_FIRST: int = 0x2C1B3C6D
const AVALANCHE_SECOND: int = 0x297A2D39


## Semente de 32 bits de uma camada num pedaço (cx, cy) de um andar; estável entre máquinas.
static func sub_seed(world_seed: int, floor_index: int, cx: int, cy: int, layer: int) -> int:
	var mixed: int = FNV_OFFSET

	for value: int in [world_seed, floor_index, cx, cy, layer]:
		mixed = ((mixed ^ (value & MASK_32_BITS)) * FNV_PRIME) & MASK_32_BITS

	mixed ^= mixed >> 15
	mixed = (mixed * AVALANCHE_FIRST) & MASK_32_BITS
	mixed ^= mixed >> 12
	mixed = (mixed * AVALANCHE_SECOND) & MASK_32_BITS
	mixed ^= mixed >> 15

	return mixed


## Semente da etapa de uma espécie (árvore, bicho) num pedaço: cada espécie sorteia sozinha.
static func kind_seed(
	world_seed: int, floor_index: int, chunk: Vector2i, layer: Layer, kind: int
) -> int:
	return sub_seed(world_seed, floor_index, chunk.x, chunk.y, layer * KIND_LAYER_STEP + kind)
