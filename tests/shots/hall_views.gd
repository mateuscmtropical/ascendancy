class_name HallViews
extends RefCounted
## As vistas dos salões da masmorra fechada que se fotografam e os passeios da câmera por eles
## (keep_halls_film --takes=fotos,passeio,museu), em metros da planta.

## A bola de fogo sozinha: [pés do herói, para onde ela vai até bater, segundos de carga].
const BURSTS: Array[Array] = [
	[Vector3(32.0, 0.05, 12.0), Vector3(43.0, 0.0, 12.0), 1.1],
	[Vector3(38.0, 0.05, 17.0), Vector3(38.0, 1.4, 26.0), 1.1],
	[Vector3(82.0, 3.25, -17.0), Vector3(76.0, 4.0, -20.0), 1.1],
	[Vector3(32.0, 0.05, 12.0), Vector3(35.0, 0.0, 12.0), 2.0],
	[Vector3(32.0, 0.05, 12.0), Vector3(33.4, 0.0, 12.0), 2.0],
]
const BURST_SECONDS: float = 3.4
## [nome, de onde, para onde].
const ALL: Array[Array] = [
	["entrada", Vector3(0.0, 5.3, 14.6), Vector3(0.0, 6.0, 0.0)],
	["fogo", Vector3(5.4, 5.6, 3.4), Vector3(-3.6, 4.4, 10.0)],
	["juramentos", Vector3(25.6, 2.6, 12.0), Vector3(60.0, 5.4, 12.0)],
	["juramentos_volta", Vector3(58.6, 3.2, 19.8), Vector3(28.0, 5.4, 6.0)],
	["cripta", Vector3(60.0, -0.6, 41.4), Vector3(60.0, 0.6, 78.0)],
	["cripta_volta", Vector3(52.4, -0.4, 77.4), Vector3(66.0, 1.2, 46.0)],
	["galeria", Vector3(92.0, -0.6, 70.6), Vector3(92.0, 2.4, 10.0)],
	["galeria_alto", Vector3(92.0, 2.4, 10.4), Vector3(91.0, -1.0, 56.0)],
	["patamar", Vector3(87.0, 1.7, 21.5), Vector3(92.4, 5.6, 8.0)],
	["estrelas", Vector3(92.4, 5.8, -6.4), Vector3(70.0, 6.6, -28.0)],
	["estrelas_volta", Vector3(57.4, 5.6, -20.0), Vector3(90.0, 7.0, -20.0)],
	["trono", Vector3(42.6, 5.6, -20.0), Vector3(-9.0, 8.6, -20.0)],
	["trono_perto", Vector3(12.0, 5.4, -10.0), Vector3(-9.0, 7.0, -20.6)],
	["grade", Vector3(0.6, 5.2, 4.4), Vector3(-3.0, 5.6, -20.0)],
	["morto_tumulo", Vector3(54.5, -2.1, 45.5), Vector3(52.6, -2.8, 44.1)],
	["morto_galeria", Vector3(95.1, -1.8, 51.9), Vector3(93.2, -3.15, 49.8)],
	["morto_rei", Vector3(52.0, 4.5, -21.2), Vector3(53.9, 3.6, -23.5)],
	["ossos", Vector3(64.8, -2.3, 48.6), Vector3(66.2, -3.1, 49.8)],
	["fogueira", Vector3(-0.9, 5.7, 6.9), Vector3(-3.6, 5.3, 9.2)],
	["braseiro", Vector3(51.9, 2.5, 14.9), Vector3(54.6, 1.7, 17.4)],
	["braseiro_dentro", Vector3(53.7, 3.0, 16.0), Vector3(54.6, 1.5, 17.4)],
	["braseiro_longe", Vector3(45.0, 2.4, 13.4), Vector3(54.6, 2.2, 17.4)],
	["tocha", Vector3(42.9, 3.7, 22.0), Vector3(44.0, 3.75, 23.6)],
	["velas", Vector3(-4.5, 5.5, -25.0), Vector3(-6.7, 4.75, -23.6)],
	["colosso", Vector3(55.4, 2.6, 8.8), Vector3(60.2, 3.6, 12.0)],
	["colosso_frente", Vector3(49.8, 1.9, 12.6), Vector3(60.2, 3.5, 12.0)],
	["armeiro", Vector3(38.4, 1.7, 20.4), Vector3(36.6, 0.9, 22.7)],
	["escudos", Vector3(36.6, 4.4, 20.3), Vector3(36.0, 5.0, 23.8)],
	["escudos_portao", Vector3(-5.0, 5.4, 9.5), Vector3(7.8, 8.2, 4.0)],
	["tumulo", Vector3(53.6, -1.5, 49.8), Vector3(50.7, -2.7, 52.0)],
	["figura", Vector3(52.3, -1.2, 50.9), Vector3(50.5, -2.1, 52.1)],
	["tumulo_aberto", Vector3(55.6, -1.3, 57.3), Vector3(52.6, -2.7, 60.0)],
	["parapeito", Vector3(84.0, -1.4, 24.4), Vector3(86.0, -2.4, 20.0)],
	["museu_porta", Vector3(82.0, -1.2, 68.6), Vector3(104.0, 0.2, 64.5)],
	["museu_oeste", Vector3(97.5, -0.8, 54.0), Vector3(80.0, 2.0, 46.0)],
	["museu_leste", Vector3(88.0, -1.0, 52.0), Vector3(104.0, 0.0, 47.0)],
	["museu_sul", Vector3(91.0, -0.8, 58.0), Vector3(91.0, 1.6, 72.0)],
	["quadro_grande", Vector3(86.6, 0.2, 45.5), Vector3(80.2, 3.1, 44.0)],
	["retrato", Vector3(83.4, -1.4, 61.2), Vector3(80.0, -0.9, 62.0)],
	["roc", Vector3(87.6, -1.5, 61.6), Vector3(92.0, 0.2, 57.0)],
	["roc_frente", Vector3(92.4, -1.7, 64.0), Vector3(92.0, 0.0, 57.0)],
	["cavaleiro", Vector3(84.6, -1.5, 50.2), Vector3(86.8, -1.2, 46.5)],
	["maga_pedra", Vector3(95.4, -1.5, 50.4), Vector3(97.2, -1.1, 46.5)],
	["lobo", Vector3(94.3, -1.6, 38.8), Vector3(97.2, -1.5, 35.5)],
	["vitrine", Vector3(89.0, -1.5, 37.3), Vector3(86.8, -2.3, 35.5)],
	["coroa", Vector3(97.3, -1.6, 66.4), Vector3(98.6, -2.0, 64.4)],
	["cavalete", Vector3(97.4, -1.7, 68.4), Vector3(100.1, -2.0, 71.2)],
	["lago", Vector3(85.4, -1.5, 25.2), Vector3(82.1, -1.5, 20.6)],
	["rio", Vector3(99.0, -1.5, 25.0), Vector3(102.1, -1.5, 20.6)],
	["piso", Vector3(89.4, -1.3, 66.5), Vector3(93.6, -3.2, 61.0)],
	["bustos", Vector3(100.4, -1.5, 50.9), Vector3(104.0, -1.4, 50.0)],
	["trono_peca", Vector3(-4.4, 6.5, -17.6), Vector3(-9.0, 6.4, -20.0)],
	["bau", Vector3(61.7, -1.9, 76.4), Vector3(60.0, -2.9, 78.6)],
	["astrolabio", Vector3(71.3, 5.8, -15.6), Vector3(76.0, 5.4, -20.0)],
	["lustre", Vector3(32.8, 9.8, 8.6), Vector3(36.0, 11.6, 12.0)],
	["estatua", Vector3(34.3, 1.9, 4.5), Vector3(32.0, 1.5, 1.9)],
	["porta", Vector3(2.2, 5.1, 10.8), Vector3(0.0, 5.4, 16.6)],
	["entrada_oeste", Vector3(4.6, 5.0, 6.0), Vector3(-8.0, 5.0, 8.6)],
	["entrada_leste", Vector3(-3.4, 5.2, 5.0), Vector3(8.0, 5.2, 4.2)],
	["tapecaria", Vector3(-3.2, 5.6, 5.6), Vector3(-5.2, 8.6, 0.0)],
	["juramentos_norte", Vector3(44.0, 1.9, 17.5), Vector3(44.0, 4.6, 0.0)],
	["juramentos_sul", Vector3(41.0, 1.9, 6.5), Vector3(41.0, 4.6, 24.0)],
	["assento", Vector3(43.4, 1.7, 4.6), Vector3(42.0, 2.0, 0.0)],
	["assento_arrancado", Vector3(55.0, 1.8, 5.6), Vector3(58.2, 4.0, 0.0)],
	["retabulo", Vector3(53.0, 2.4, 8.2), Vector3(64.0, 3.8, 10.6)],
	["estrela_piso", Vector3(40.4, 4.2, 12.0), Vector3(47.6, 0.0, 12.0)],
	["livro", Vector3(53.8, 1.9, 14.2), Vector3(55.8, 1.2, 15.0)],
	["cripta_oeste", Vector3(66.0, -1.2, 56.0), Vector3(48.0, -0.6, 55.0)],
	["cripta_leste", Vector3(54.0, -1.2, 50.0), Vector3(72.0, -0.6, 51.0)],
	["cripta_fundo", Vector3(60.0, -1.1, 66.4), Vector3(60.0, 0.0, 80.0)],
	["ossario", Vector3(52.2, -1.5, 47.4), Vector3(48.0, -1.3, 46.0)],
	["encapuzado", Vector3(55.6, -1.6, 71.4), Vector3(58.1, -1.9, 73.8)],
	["lapide", Vector3(59.0, -0.6, 52.8), Vector3(60.4, -3.2, 56.4)],
	["estrelas_norte", Vector3(74.0, 5.0, -24.6), Vector3(77.0, 5.6, -36.0)],
	["estrelas_sul", Vector3(72.0, 5.0, -15.6), Vector3(71.0, 5.6, -4.0)],
	["estrelas_oeste", Vector3(70.0, 5.4, -22.0), Vector3(56.0, 8.4, -23.0)],
	["mostrador", Vector3(85.0, 9.4, -10.4), Vector3(76.6, 3.2, -19.0)],
	["planetario", Vector3(66.0, 5.0, -13.4), Vector3(76.6, 12.4, -20.6)],
	["abobada", Vector3(68.0, 5.0, -10.0), Vector3(80.0, 19.0, -26.0)],
	["estante", Vector3(67.6, 4.9, -31.8), Vector3(66.0, 4.9, -36.0)],
	["globo", Vector3(71.4, 4.9, -32.0), Vector3(70.0, 4.6, -35.6)],
	["trono_norte", Vector3(18.0, 5.2, -15.0), Vector3(16.0, 7.2, -36.0)],
	["trono_sul", Vector3(20.0, 5.2, -24.0), Vector3(24.0, 7.2, -4.0)],
	["trono_fundo", Vector3(9.0, 5.4, -20.0), Vector3(-12.0, 10.4, -20.0)],
	["mosaico", Vector3(11.0, 5.0, -31.0), Vector3(9.6, 5.3, -36.0)],
	["trono_volta", Vector3(-3.0, 7.0, -13.0), Vector3(40.0, 7.0, -22.0)],
]
## Os passeios: [de onde, para onde, olha para (de), olha para (até), segundos].
const TOURS: Dictionary[String, Array] = {"passeio": TOUR, "museu": MUSEUM}
const TOUR: Array[Array] = [
	[
		Vector3(0.0, 5.0, 14.4),
		Vector3(0.0, 5.4, 4.0),
		Vector3(0.0, 6.4, -4.0),
		Vector3(-4.0, 6.4, -20.0),
		4.5
	],
	[
		Vector3(27.0, 1.9, 13.5),
		Vector3(44.0, 2.6, 15.0),
		Vector3(60.0, 5.0, 12.0),
		Vector3(60.0, 6.0, 11.0),
		5.0
	],
	[
		Vector3(60.0, -0.8, 42.6),
		Vector3(60.0, -1.2, 62.0),
		Vector3(60.0, 0.4, 78.0),
		Vector3(60.0, -1.8, 74.4),
		5.0
	],
	[
		Vector3(86.0, -1.2, 69.0),
		Vector3(88.5, 0.4, 40.0),
		Vector3(92.0, 2.0, 12.0),
		Vector3(92.0, 1.6, 10.0),
		5.5
	],
	[
		Vector3(91.0, 5.4, -7.0),
		Vector3(66.0, 6.6, -10.0),
		Vector3(76.0, 6.6, -20.0),
		Vector3(76.0, 6.4, -21.0),
		5.0
	],
	[
		Vector3(43.0, 5.2, -21.5),
		Vector3(12.0, 5.8, -20.0),
		Vector3(-9.0, 8.4, -20.0),
		Vector3(-9.0, 6.6, -20.0),
		6.0
	],
]
## Pelo museu da galeria: a sala, a ave, os quadros, as estátuas, as vitrines e o cavalete.
const MUSEUM: Array[Array] = [
	[
		Vector3(92.0, -1.2, 71.0),
		Vector3(92.0, -0.5, 65.2),
		Vector3(92.0, 0.6, 40.0),
		Vector3(92.0, 1.0, 30.0),
		6.0
	],
	[
		Vector3(88.4, -1.6, 62.8),
		Vector3(87.0, -1.1, 55.0),
		Vector3(92.0, 0.1, 57.2),
		Vector3(92.0, 0.3, 57.0),
		6.5
	],
	[
		Vector3(91.0, -1.0, 61.0),
		Vector3(91.0, -0.8, 40.0),
		Vector3(80.0, 2.1, 58.5),
		Vector3(80.0, 2.1, 36.5),
		8.0
	],
	[
		Vector3(85.0, -1.5, 61.4),
		Vector3(83.1, -1.3, 61.9),
		Vector3(80.0, -0.8, 62.0),
		Vector3(80.0, -0.9, 62.0),
		3.5
	],
	[
		Vector3(89.6, -1.6, 52.0),
		Vector3(92.2, -1.5, 50.4),
		Vector3(86.8, -1.0, 46.5),
		Vector3(97.2, -0.8, 46.5),
		6.0
	],
	[
		Vector3(93.4, -1.6, 40.4),
		Vector3(91.4, -1.6, 39.4),
		Vector3(97.2, -1.4, 35.5),
		Vector3(86.8, -2.0, 35.5),
		5.5
	],
	[
		Vector3(97.6, -1.4, 41.0),
		Vector3(97.6, -1.4, 59.0),
		Vector3(104.0, -0.6, 42.5),
		Vector3(104.0, -0.6, 61.0),
		7.0
	],
	[
		Vector3(96.2, -1.6, 66.4),
		Vector3(97.3, -1.6, 68.2),
		Vector3(98.6, -1.9, 64.4),
		Vector3(100.0, -1.8, 71.1),
		5.5
	],
	[
		Vector3(92.0, 2.0, 17.0),
		Vector3(92.0, 3.2, 12.0),
		Vector3(92.0, -1.0, 52.0),
		Vector3(92.0, -1.0, 56.0),
		6.0
	],
]


## O que o quadro de agora custa.
static func cost() -> String:
	return (
		"desenhos=%d triangulos=%d video=%d MB"
		% [
			RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
			),
			RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
			),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20,
		]
	)
