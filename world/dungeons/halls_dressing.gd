class_name HallsDressing
extends RefCounted
## O que há dentro dos salões da masmorra fechada (HallsPlan), em metros da planta: enfeites, fogos,
## estátuas, guardas, grades, pedras que se leem e baús. História: catorze cavaleiros juraram
## segurar o portão; treze foram enterrados e Aldric, o último, fechou-o por dentro e sentou-se no
## trono. Por isso treze estátuas e um pedestal vazio no salão dele, e um túmulo nunca usado na
## cripta. A galeria é a coleção do senhor do castelo, que nunca saiu dele e pagava quem lhe
## trouxesse o mundo em quadro; o último retrato que encomendou, o de Aldric, ficou por acabar. Os
## ossos (fallen_*) são de quem veio antes do herói: um sentou-se ao pé de um túmulo e não se
## levantou, outro levou três virotes na galeria, e um chegou à porta do rei. O meio fica livre: é
## nele que se luta e se solta magia; na galeria, o que está nele é redondo ou estreito, para as
## armaduras darem a volta. Escolhas do Claude; a galeria de arte é pedido do dono (01/01).

## [peça, lugar, giro, tamanho], por cômodo.
const PROPS: Dictionary[String, Array] = {
	"Threshold":
	[
		["halls_doors", Vector3(0.0, 3.2, 16.6), 0.0, 1.0],
		["sworn_night", Vector3(0.0, 3.2, 16.6), 0.0, 1.0],
		["halls_corona", Vector3(0.0, 17.6, 4.0), 0.0, 1.0],
		["oath_banner_a", Vector3(-5.5, 11.0, 0.12), 0.0, 1.0],
		["oath_banner_b", Vector3(5.5, 11.0, 0.12), 0.0, 1.0],
		["halls_plinth", Vector3(-5.5, 3.2, 1.9), 0.0, 1.0],
		["halls_plinth", Vector3(5.5, 3.2, 1.9), 0.0, 1.0],
		["hall_torch", Vector3(-3.2, 5.9, 0.05), 0.0, 1.0],
		["hall_torch", Vector3(3.2, 5.9, 0.05), 0.0, 1.0],
		["hall_torch", Vector3(-3.2, 5.9, 15.95), 180.0, 1.0],
		["hall_torch", Vector3(3.2, 5.9, 15.95), 180.0, 1.0],
		["hall_torch", Vector3(7.95, 5.9, 8.9), -90.0, 1.0],
		["sworn_rack", Vector3(-6.7, 3.2, 13.4), 90.0, 1.0],
		["sworn_shields", Vector3(7.85, 7.8, 4.0), -90.0, 1.0],
		["hall_candles", Vector3(-5.3, 3.2, 8.1), 40.0, 1.2],
		["hall_candles", Vector3(-4.9, 3.2, 10.3), 200.0, 1.0],
	],
	"Sworn stair":
	[
		["hall_candles", Vector3(21.3, 0.0, 9.0), 20.0, 1.3],
		["hall_candles", Vector3(21.9, 0.0, 15.0), 160.0, 1.3],
	],
	"Hall of oaths":
	[
		["sworn_colossus", Vector3(60.2, 0.0, 12.0), -90.0, 1.0],
		["halls_corona", Vector3(36.0, 16.0, 12.0), 15.0, 1.0],
		["halls_corona", Vector3(52.0, 16.0, 12.0), 40.0, 1.0],
		["hall_brazier", Vector3(54.6, 0.0, 6.6), 0.0, 1.25],
		["hall_brazier", Vector3(54.6, 0.0, 17.4), 0.0, 1.25],
		["hall_brazier", Vector3(27.0, 0.0, 3.4), 0.0, 1.1],
		["hall_brazier", Vector3(27.0, 0.0, 20.6), 0.0, 1.1],
		["hall_torch", Vector3(44.0, 3.2, 23.95), 180.0, 1.0],
		["hall_torch", Vector3(56.6, 2.9, 23.95), 180.0, 1.0],
		["hall_torch", Vector3(44.0, 3.2, 0.05), 0.0, 1.0],
		["oath_banner_a", Vector3(24.12, 7.7, 5.2), 90.0, 1.2],
		["oath_banner_b", Vector3(24.12, 7.7, 18.8), 90.0, 1.2],
		["oath_banner_a", Vector3(63.85, 9.4, 4.0), -90.0, 1.5],
		["oath_banner_b", Vector3(63.85, 9.4, 20.0), -90.0, 1.5],
		["sworn_shields", Vector3(36.0, 4.6, 23.85), 180.0, 1.0],
		["sworn_shields", Vector3(44.0, 4.6, 23.85), 180.0, 1.0],
		["sworn_shields", Vector3(52.0, 4.6, 23.85), 180.0, 1.0],
		["halls_plinth", Vector3(32.0, 0.0, 1.9), 0.0, 1.0],
		["halls_plinth", Vector3(48.0, 0.0, 1.9), 0.0, 1.0],
		["halls_plinth", Vector3(56.0, 0.0, 1.9), 0.0, 1.0],
		["halls_plinth", Vector3(32.0, 0.0, 22.1), 180.0, 1.0],
		["halls_plinth", Vector3(48.0, 0.0, 22.1), 180.0, 1.0],
		["sworn_rack", Vector3(36.6, 0.0, 22.7), 180.0, 1.0],
		["sworn_rack", Vector3(44.6, 0.0, 1.3), 0.0, 1.0],
		["hall_candles", Vector3(57.6, 0.0, 9.2), 0.0, 1.2],
		["hall_candles", Vector3(57.4, 0.0, 14.7), 120.0, 1.2],
	],
	"Crypt stair":
	[
		["hall_candles", Vector3(57.0, -3.2, 37.9), 70.0, 1.3],
		["hall_candles", Vector3(63.0, -3.2, 37.3), 250.0, 1.3],
	],
	"Crypt":
	[
		["sworn_tomb", Vector3(50.7, -3.2, 44.0), 90.0, 1.0],
		["sworn_effigy", Vector3(50.7, -2.25, 44.0), 90.0, 1.0],
		["sworn_tomb", Vector3(50.7, -3.2, 52.0), 90.0, 1.0],
		["sworn_effigy", Vector3(50.7, -2.25, 52.0), 90.0, 1.0],
		["sworn_tomb_empty", Vector3(50.7, -3.2, 60.0), 90.0, 1.0],
		["sworn_tomb", Vector3(50.7, -3.2, 68.0), 90.0, 1.0],
		["sworn_effigy", Vector3(50.7, -2.25, 68.0), 90.0, 1.0],
		["sworn_tomb", Vector3(69.3, -3.2, 44.0), -90.0, 1.0],
		["sworn_effigy", Vector3(69.3, -2.25, 44.0), -90.0, 1.0],
		["sworn_tomb_empty", Vector3(69.3, -3.2, 52.0), -90.0, 1.0],
		["sworn_tomb", Vector3(69.3, -3.2, 60.0), -90.0, 1.0],
		["sworn_effigy", Vector3(69.3, -2.25, 60.0), -90.0, 1.0],
		["sworn_tomb", Vector3(60.0, -3.2, 74.4), 180.0, 1.25],
		["hall_brazier", Vector3(56.2, -3.2, 76.8), 0.0, 1.1],
		["hall_brazier", Vector3(63.8, -3.2, 76.8), 0.0, 1.1],
		["hall_brazier", Vector3(50.2, -3.2, 56.1), 0.0, 1.15],
		["hall_brazier", Vector3(69.8, -3.2, 48.0), 0.0, 1.15],
		["hall_brazier", Vector3(69.8, -3.2, 64.2), 0.0, 1.15],
		["hall_torch", Vector3(48.05, 0.0, 48.9), 90.0, 1.0],
		["hall_torch", Vector3(71.95, 0.0, 56.9), -90.0, 1.0],
		["hall_torch", Vector3(48.05, 0.0, 64.9), 90.0, 1.0],
		["hall_torch", Vector3(71.95, 0.0, 71.1), -90.0, 1.0],
		["oath_banner_a", Vector3(54.5, 5.6, 79.85), 180.0, 1.3],
		["oath_banner_b", Vector3(65.5, 5.6, 79.85), 180.0, 1.3],
		["hall_candles", Vector3(52.7, -3.2, 43.1), 0.0, 1.2],
		["hall_candles", Vector3(52.6, -3.2, 52.9), 80.0, 1.2],
		["hall_candles", Vector3(52.6, -3.2, 67.0), 150.0, 1.2],
		["hall_candles", Vector3(67.4, -3.2, 44.8), 210.0, 1.2],
		["hall_candles", Vector3(67.3, -3.2, 59.1), 300.0, 1.2],
		["hall_candles", Vector3(58.7, -3.2, 72.3), 30.0, 1.4],
		["hall_candles", Vector3(61.4, -3.2, 72.2), 190.0, 1.4],
		["fallen_seated", Vector3(52.1, -3.2, 44.15), 90.0, 1.0],
		["fallen_heap", Vector3(53.7, -3.2, 62.0), 75.0, 1.0],
		["fallen_heap", Vector3(66.2, -3.2, 49.8), 200.0, 1.0],
	],
	"Long gallery":
	[
		["terrace_parapet", Vector3(82.0, -3.2, 20.0), 0.0, 1.0],
		["terrace_parapet", Vector3(86.0, -3.2, 20.0), 0.0, 1.0],
		["terrace_parapet", Vector3(98.2, -3.2, 20.0), 0.0, 1.0],
		["terrace_parapet", Vector3(102.0, -3.2, 20.0), 0.0, 1.0],
		["gallery_west", Vector3(80.0, -3.2, 44.0), 90.0, 1.0],
		["gallery_east", Vector3(104.0, -3.2, 48.0), -90.0, 1.0],
		["gallery_south", Vector3(92.0, -3.2, 72.0), 180.0, 1.0],
		["gallery_lake", Vector3(82.1, -3.2, 20.6), 0.0, 1.0],
		["gallery_river", Vector3(102.1, -3.2, 20.6), 0.0, 1.0],
		["gallery_roc", Vector3(92.0, -3.2, 57.0), 0.0, 1.0],
		["gallery_knight", Vector3(86.8, -3.2, 46.5), 20.0, 1.0],
		["gallery_mage", Vector3(97.2, -3.2, 46.5), -20.0, 1.0],
		["gallery_case_blades", Vector3(86.8, -3.2, 35.5), 90.0, 1.0],
		["gallery_wolf", Vector3(97.2, -3.2, 35.5), -20.0, 1.0],
		["gallery_case_crown", Vector3(98.6, -3.2, 64.4), 0.0, 1.0],
		["gallery_bench", Vector3(84.4, -3.2, 52.0), 90.0, 1.0],
		["gallery_bench", Vector3(84.4, -3.2, 38.4), 90.0, 1.0],
		["gallery_bench", Vector3(99.6, -3.2, 52.0), 90.0, 1.0],
		["gallery_bench", Vector3(99.6, -3.2, 41.0), 90.0, 1.0],
		["gallery_easel", Vector3(100.0, -3.2, 71.15), -150.0, 1.0],
		["halls_corona", Vector3(92.0, 12.8, 28.0), 10.0, 1.0],
		["halls_corona", Vector3(92.0, 12.8, 44.0), 25.0, 1.0],
		["halls_corona", Vector3(92.0, 12.8, 60.0), 0.0, 1.0],
		["hall_brazier", Vector3(82.4, 0.0, 10.4), 0.0, 1.2],
		["hall_brazier", Vector3(101.6, 0.0, 10.4), 0.0, 1.2],
		["hall_brazier", Vector3(86.4, -3.2, 23.2), 0.0, 1.1],
		["hall_brazier", Vector3(97.6, -3.2, 23.2), 0.0, 1.1],
		["hall_torch", Vector3(80.05, 0.0, 32.9), 90.0, 1.0],
		["hall_torch", Vector3(80.05, 0.0, 48.9), 90.0, 1.0],
		["hall_torch", Vector3(80.05, -0.5, 64.6), 90.0, 1.0],
		["hall_torch", Vector3(96.0, 0.0, 71.95), 180.0, 1.0],
		["oath_banner_a", Vector3(85.0, 7.7, 8.12), 0.0, 1.4],
		["oath_banner_b", Vector3(99.0, 7.7, 8.12), 0.0, 1.4],
		["halls_plinth", Vector3(87.2, 0.0, 9.7), 0.0, 1.0],
		["halls_plinth", Vector3(96.8, 0.0, 9.7), 0.0, 1.0],
		["fallen_lying", Vector3(95.3, -3.2, 52.2), 168.0, 1.0],
	],
	"Star chamber":
	[
		["floor_rosette", Vector3(76.0, 3.2, -20.0), 0.0, 1.0],
		["halls_armillary", Vector3(76.0, 3.28, -20.0), 20.0, 1.25],
		["halls_corona", Vector3(60.0, 20.8, -20.0), 0.0, 1.1],
		["halls_corona", Vector3(92.0, 20.8, -20.0), 30.0, 1.1],
		["hall_brazier", Vector3(59.0, 3.2, -8.0), 0.0, 1.2],
		["hall_brazier", Vector3(59.0, 3.2, -32.0), 0.0, 1.2],
		["hall_brazier", Vector3(93.0, 3.2, -32.0), 0.0, 1.2],
		["hall_torch", Vector3(88.7, 6.1, -4.05), 180.0, 1.0],
		["hall_torch", Vector3(95.3, 6.1, -4.05), 180.0, 1.0],
		["hall_torch", Vector3(56.05, 6.1, -16.7), 90.0, 1.0],
		["hall_torch", Vector3(56.05, 6.1, -23.3), 90.0, 1.0],
		["oath_banner_a", Vector3(56.12, 12.2, -10.5), 90.0, 1.5],
		["oath_banner_b", Vector3(56.12, 12.2, -29.5), 90.0, 1.5],
		["oath_banner_a", Vector3(95.85, 12.6, -10.5), -90.0, 1.5],
		["oath_banner_b", Vector3(95.85, 12.6, -29.5), -90.0, 1.5],
		["halls_plinth", Vector3(64.0, 3.2, -34.1), 0.0, 1.0],
		["halls_plinth", Vector3(88.0, 3.2, -34.1), 0.0, 1.0],
		["halls_plinth", Vector3(64.0, 3.2, -5.9), 180.0, 1.0],
		["halls_plinth", Vector3(80.0, 3.2, -5.9), 180.0, 1.0],
		["hall_candles", Vector3(81.3, 3.3, -18.0), 0.0, 1.3],
		["hall_candles", Vector3(78.2, 3.3, -14.8), 60.0, 1.3],
		["hall_candles", Vector3(73.6, 3.3, -14.8), 100.0, 1.3],
		["hall_candles", Vector3(70.7, 3.3, -17.8), 170.0, 1.3],
		["hall_candles", Vector3(70.7, 3.3, -22.3), 200.0, 1.3],
		["hall_candles", Vector3(73.8, 3.3, -25.3), 250.0, 1.3],
		["hall_candles", Vector3(78.4, 3.3, -25.2), 300.0, 1.3],
		["hall_candles", Vector3(81.4, 3.3, -22.1), 340.0, 1.3],
	],
	"King's way":
	[
		["fallen_seated", Vector3(54.0, 3.2, -23.84), 0.0, 1.0],
	],
	"Throne hall":
	[
		["keep_dais", HallsGround.DAIS, HallsGround.DAIS_TURN, 1.0],
		["halls_corona", Vector3(0.0, 20.8, -20.0), 0.0, 1.15],
		["halls_corona", Vector3(16.0, 20.8, -20.0), 20.0, 1.15],
		["halls_corona", Vector3(32.0, 20.8, -20.0), 40.0, 1.15],
		["hall_brazier", Vector3(1.4, 3.2, -30.4), 0.0, 1.3],
		["hall_brazier", Vector3(1.4, 3.2, -9.6), 0.0, 1.3],
		["hall_brazier", Vector3(16.0, 3.2, -34.2), 0.0, 1.3],
		["hall_brazier", Vector3(16.0, 3.2, -5.8), 0.0, 1.3],
		["hall_brazier", Vector3(32.0, 3.2, -34.2), 0.0, 1.3],
		["hall_brazier", Vector3(32.0, 3.2, -5.8), 0.0, 1.3],
		["hall_torch", Vector3(43.95, 6.1, -16.7), -90.0, 1.0],
		["hall_torch", Vector3(43.95, 6.1, -23.3), -90.0, 1.0],
		["oath_banner_a", Vector3(-11.85, 13.8, -9.0), 90.0, 1.9],
		["oath_banner_b", Vector3(-11.85, 13.8, -31.0), 90.0, 1.9],
		["oath_banner_a", Vector3(43.85, 12.2, -8.6), -90.0, 1.6],
		["oath_banner_b", Vector3(43.85, 12.2, -31.4), -90.0, 1.6],
		["hall_candles", Vector3(-7.2, 4.64, -24.4), 0.0, 1.3],
		["hall_candles", Vector3(-7.2, 4.64, -15.6), 90.0, 1.3],
		["hall_candles", Vector3(-6.0, 4.64, -23.0), 40.0, 1.3],
		["hall_candles", Vector3(-6.0, 4.64, -17.0), 200.0, 1.3],
	],
}
## Os tapetes, tramos de 4 m em fila: [cômodo, primeiro, passo, quantos, giro].
const CARPETS: Array[Array] = [
	["Hall of oaths", Vector3(26.0, 0.0, 12.0), Vector3(4.0, 0.0, 0.0), 8, 90.0],
	["Long gallery", Vector3(82.0, -3.2, 68.0), Vector3(4.0, 0.0, 0.0), 3, 90.0],
	["Long gallery", Vector3(92.0, -3.2, 28.0), Vector3(0.0, 0.0, 4.0), 10, 0.0],
	["Throne hall", Vector3(2.0, 3.2, -20.0), Vector3(4.0, 0.0, 0.0), 11, 90.0],
]
const CARPET: String = "keep_carpet"
## Os treze do juramento, de pé ao longo do salão do trono, com o dobro do tamanho; o pedestal do
## décimo quarto está vazio. [lugar, giro]; o último é o vazio.
const SWORN_SIZE: float = 1.9
const SWORN_PLINTH: float = 1.45
const SWORN: Array[Array] = [
	[Vector3(-4.0, 3.2, -34.0), 0.0],
	[Vector3(4.0, 3.2, -34.0), 0.0],
	[Vector3(12.0, 3.2, -34.0), 0.0],
	[Vector3(20.0, 3.2, -34.0), 0.0],
	[Vector3(28.0, 3.2, -34.0), 0.0],
	[Vector3(36.0, 3.2, -34.0), 0.0],
	[Vector3(-4.0, 3.2, -6.0), 180.0],
	[Vector3(4.0, 3.2, -6.0), 180.0],
	[Vector3(12.0, 3.2, -6.0), 180.0],
	[Vector3(20.0, 3.2, -6.0), 180.0],
	[Vector3(28.0, 3.2, -6.0), 180.0],
	[Vector3(36.0, 3.2, -6.0), 180.0],
	[Vector3(42.2, 3.2, -28.0), -90.0],
	[Vector3(42.2, 3.2, -12.0), -90.0],
]
const PLINTH_TOP: float = 0.5
## Armaduras vazias, que não acordam: [cômodo, classe, pose, lugar, giro, tamanho].
const STATUES: Array[Array] = [
	["Threshold", "warrior", "attention", Vector3(-5.5, 3.7, 1.9), 0.0, 1.0],
	["Threshold", "warrior", "attention", Vector3(5.5, 3.7, 1.9), 0.0, 1.0],
	["Hall of oaths", "warrior", "attention", Vector3(32.0, 0.5, 1.9), 0.0, 1.0],
	["Hall of oaths", "warrior", "attention", Vector3(48.0, 0.5, 1.9), 0.0, 1.0],
	["Hall of oaths", "warrior", "kneel", Vector3(56.0, 0.5, 1.9), 0.0, 1.0],
	["Hall of oaths", "warrior", "attention", Vector3(32.0, 0.5, 22.1), 180.0, 1.0],
	["Hall of oaths", "warrior", "attention", Vector3(48.0, 0.5, 22.1), 180.0, 1.0],
	["Long gallery", "archer", "attention", Vector3(87.2, 0.5, 9.7), 0.0, 1.0],
	["Long gallery", "archer", "attention", Vector3(96.8, 0.5, 9.7), 0.0, 1.0],
	["Star chamber", "mage", "attention", Vector3(64.0, 3.7, -34.1), 0.0, 1.0],
	["Star chamber", "mage", "attention", Vector3(88.0, 3.7, -34.1), 0.0, 1.0],
	["Star chamber", "mage", "attention", Vector3(64.0, 3.7, -5.9), 180.0, 1.0],
	["Star chamber", "mage", "attention", Vector3(80.0, 3.7, -5.9), 180.0, 1.0],
]
## As armaduras vivas: [cômodo, classe, pose, lugar (x, z), giro, até onde vê o herói (0, a da
## classe)]. Cada salão apresenta uma classe, e o seguinte já a mistura com a de antes. No dos
## juramentos são três pares: a guarda de honra do tapete, os que se confundem com as estátuas da
## parede e os ajoelhados ao pé do colosso (eram três ao todo; o dono, 01/01: "poderia ter mais").
const GUARDS: Array[Array] = [
	["Hall of oaths", "warrior", "attention", Vector2(33.0, 7.2), 0.0, 8.5],
	["Hall of oaths", "warrior", "attention", Vector2(33.0, 16.8), 180.0, 8.5],
	["Hall of oaths", "warrior", "attention", Vector2(40.0, 2.2), 0.0, 14.5],
	["Hall of oaths", "warrior", "attention", Vector2(40.0, 21.8), 180.0, 14.5],
	["Hall of oaths", "warrior", "kneel", Vector2(53.2, 10.0), 90.0, 14.0],
	["Hall of oaths", "warrior", "kneel", Vector2(53.2, 14.0), 90.0, 14.0],
	["Crypt", "assassin", "crouch", Vector2(54.6, 56.4), 90.0, 18.0],
	["Crypt", "assassin", "crouch", Vector2(65.4, 55.2), -90.0, 18.0],
	["Crypt", "assassin", "kneel", Vector2(60.0, 71.2), 0.0, 14.0],
	["Long gallery", "assassin", "crouch", Vector2(84.6, 42.6), 0.0, 16.0],
	["Long gallery", "warrior", "attention", Vector2(93.0, 34.0), 0.0, 18.0],
	["Long gallery", "archer", "", Vector2(84.0, 18.2), 0.0, 38.0],
	["Long gallery", "archer", "", Vector2(100.0, 18.2), 0.0, 38.0],
	["Long gallery", "archer", "", Vector2(92.0, 13.0), 0.0, 34.0],
	["Star chamber", "warrior", "attention", Vector2(84.6, -15.0), 45.0, 15.0],
	["Star chamber", "assassin", "crouch", Vector2(70.0, -9.4), 120.0, 13.0],
	["Star chamber", "mage", "", Vector2(70.4, -27.4), 45.0, 26.0],
	["Star chamber", "mage", "", Vector2(83.0, -29.6), 20.0, 26.0],
]
## Até onde anda quem não anda pelo salão inteiro: os arqueiros ficam no patamar enquanto alcançam o
## herói (ArmorPost), e dali o virote vai até REACH_BY_ROLE (m).
const POST_BY_ROLE: Dictionary[String, Dictionary] = {
	"Long gallery": {"archer": Rect2(80.9, 8.9, 22.2, 10.1)},
}
const REACH_BY_ROLE: Dictionary[String, float] = {"archer": 40.0}
## O pé das armaduras não chega à parede: ali há coluna, estátua e braseiro.
const WALL_GAP: float = 1.6
## Quanto de desnível se vê, por cômodo: do patamar se atira em quem corre lá embaixo.
const STOREY_BY_ROOM: Dictionary[String, float] = {"Long gallery": 5.5}
## A grade de saída de cada salão, que só sobe quando as armaduras dele caem: [cômodo, lugar, giro].
const GATES: Array[Array] = [
	["Hall of oaths", Vector3(60.0, 0.0, 24.6), 0.0],
	["Crypt", Vector3(72.6, -3.2, 68.0), 90.0],
	["Long gallery", Vector3(92.0, 0.0, 7.4), 0.0],
	["Star chamber", Vector3(55.4, 3.2, -20.0), 90.0],
]
## A grade da entrada, por onde se vê o trono: abre quando o herói chega a ele pelo outro lado.
const SHORT_CUT: Vector3 = Vector3(0.0, 3.2, -0.6)
const SHORT_CUT_OPENS_IN: String = "Throne hall"
## Onde o herói chega de fora, de costas para a porta, e onde acorda se cair, ao pé do fogo.
const ENTRY: Vector3 = Vector3(0.0, 3.25, 13.6)
const WAKING: Vector3 = Vector3(-1.4, 3.25, 9.6)
const OATH_FIRE: Vector3 = Vector3(-3.6, 3.2, 9.2)
const WAY_OUT: Vector3 = Vector3(0.0, 3.2, 15.6)
const THRONE: Vector3 = Vector3(-9.0, 4.64, -20.0)
const THRONE_TURN: float = 90.0
const THRONE_SIZE: float = 1.15
## [cômodo, peça, lugar, giro, tamanho].
const FIXTURES: Array[Array] = [
	["Threshold", "hall_fire", OATH_FIRE, 0.0, 1.0],
	["Throne hall", "keep_throne", THRONE, THRONE_TURN, THRONE_SIZE],
]
## Luzes de cima, com sombra, onde não há lustre (HallMoon): [cômodo, de onde, para onde, abertura,
## alcance, cor, força]. Na cripta, a rosácea do fundo e a claridade da escada; no trono, o luar que
## recorta quem está sentado nele.
const KEYS: Array[Array] = [
	["Crypt", Vector3(60.0, 8.2, 79.2), Vector3(60.0, -3.2, 60.0), 38.0, 44.0, MOON, 26.0],
	["Crypt", Vector3(60.0, 10.5, 42.0), Vector3(60.0, -3.2, 54.0), 48.0, 32.0, MOON, 12.0],
	["Throne hall", Vector3(3.5, 19.4, -26.0), Vector3(-9.0, 5.6, -20.0), 17.0, 30.0, MOON, 60.0],
	["Grate passage", Vector3(0.0, 9.6, -0.4), Vector3(0.0, 3.2, -3.0), 40.0, 12.0, MOON, 5.0],
]
const MOON: Color = Color(0.68, 0.79, 0.98)
## O chão da luta com Aldric, do trono à porta, sem os pedestais das estátuas.
const ARENA: Rect2 = Rect2(-12.0, -32.4, 54.6, 24.8)
const ARENA_CENTER: Vector3 = Vector3(16.0, 3.2, -20.0)
## [cômodo, lugar, o que está escrito, altura das palavras, aviso].
const WORDS: Array[Array] = [
	[
		"Threshold",
		Vector3(3.0, 3.2, 1.9),
		"FOURTEEN SWORE TO HOLD THIS GATE.\nOne of them shut it and sat down behind it.",
		2.5,
		"Read the inscription"
	],
	[
		"Hall of oaths",
		Vector3(55.4, 0.0, 14.6),
		"THE FIRST OATH\nThe gate, until the last of us.",
		2.6,
		"Read the oath stone"
	],
	[
		"Crypt",
		Vector3(60.0, -3.2, 72.2),
		"ALDRIC\nCarved on the same day as the others.\nHe never came to it.",
		2.4,
		"Read the epitaph"
	],
	[
		"Long gallery",
		Vector3(92.0, -3.2, 60.2),
		(
			"ALL THAT LIES BEYOND THE WALLS\n"
			+ "The keep's lord never left to see it.\n"
			+ "He paid others to bring the world to him."
		),
		2.3,
		"Read the plaque"
	],
	[
		"Long gallery",
		Vector3(99.6, -3.2, 69.7),
		(
			"The last portrait the lord commissioned.\n"
			+ "The knight was called to the gate before it was finished."
		),
		2.6,
		"Inspect the painting"
	],
	[
		"Star chamber",
		Vector3(76.0, 3.2, -16.4),
		"The spheres stopped the night he shut the gate.",
		2.8,
		"Inspect the armillary"
	],
	[
		"Throne hall",
		Vector3(40.6, 3.2, -12.0),
		"THE FOURTEENTH\nNever raised.",
		2.4,
		"Read the plinth"
	],
]
## Os baús: [cômodo, lugar, giro, nome no disco, o que guarda, moedas]. As duas joias são as que
## ficavam nos baús do castelo aberto (DungeonKeep.JEWEL_BY_ROOM): o colar da água debaixo da
## fortaleza, na cripta, e o anel do vigia, no patamar dos arqueiros.
const CHESTS: Array[Array] = [
	[
		"Crypt",
		Vector3(60.0, -3.2, 78.6),
		180.0,
		"sealed_keep_crypt",
		{
			&"clava": 1,
			&"adaga": 1,
			&"colar_lua": 1,
			&"anel_vigia": 1,
			&"health_potion": 3,
			&"mana_potion": 2,
			&"mana_crystal": 3
		},
		300
	],
]


## O que tem lugar próprio na planta e a luta usa: o trono, o fogo do juramento.
static func fixtures_of(title: String) -> Array:
	return FIXTURES.filter(_is_in.bind(title)).map(
		func(one: Array) -> Array: return [one[1], _placed(one[2], one[3], one[4])]
	)


## Tudo que enfeita um cômodo, com os tapetes, os pedestais dos treze e as tochas dos corredores:
## [peça, lugar dela].
static func pieces_of(title: String) -> Array:
	var found: Array = PROPS.get(title, []).map(_as_piece)

	for carpet in CARPETS:
		if carpet[0] == title:
			found.append_array(range(carpet[3]).map(_carpet_at.bind(carpet)))

	if title == HallsGround.DAIS_ROOM:
		found.append_array(SWORN.map(_plinth_of))

	return found + HallsPlan.torches_of(title)


## As estátuas de um cômodo, com os treze: [classe, pose, lugar dela, tamanho].
static func statues_of(title: String) -> Array:
	var found: Array = STATUES.filter(_is_in.bind(title)).map(_as_statue)

	if title == HallsGround.DAIS_ROOM:
		found.append_array(SWORN.slice(0, -1).map(_sworn_at))

	return found


## Os guardas de um cômodo, na ordem de GUARDS.
static func guards_of(title: String) -> Array:
	return GUARDS.filter(_is_in.bind(title))


## O chão (x, z) de onde este guarda não sai; sem dizer a classe, o salão inteiro.
static func post_of(title: String, role: String = "") -> Rect2:
	var hall: Rect2 = (HallsPlan.ROOMS[title]["area"] as Rect2).grow(-WALL_GAP)

	return POST_BY_ROLE.get(title, {}).get(role, hall)


static func _is_in(listed: Array, title: String) -> bool:
	return listed[0] == title


static func _as_piece(prop: Array) -> Array:
	return [prop[0], _placed(prop[1], prop[2], prop[3])]


static func _carpet_at(index: int, carpet: Array) -> Array:
	return [CARPET, _placed(carpet[1] + carpet[2] * index, carpet[4], 1.0)]


static func _plinth_of(sworn: Array) -> Array:
	return ["halls_plinth", _placed(sworn[0], sworn[1], SWORN_PLINTH)]


static func _as_statue(listed: Array) -> Array:
	return [listed[1], listed[2], _placed(listed[3], listed[4], listed[5]), listed[5]]


static func _sworn_at(sworn: Array) -> Array:
	var top: Vector3 = sworn[0] + Vector3.UP * PLINTH_TOP * SWORN_PLINTH

	return ["warrior", "attention", _placed(top, sworn[1], SWORN_SIZE), SWORN_SIZE]


static func _placed(spot: Vector3, turn: float, size: float) -> Transform3D:
	return HallsPlan.placed(spot, turn, Vector3.ONE * size)
