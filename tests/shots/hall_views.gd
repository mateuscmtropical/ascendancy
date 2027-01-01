class_name HallViews
extends RefCounted
## As vistas dos salões da masmorra fechada que se fotografam e o passeio da câmera por eles
## (keep_halls_film --takes=fotos,passeio), em metros da planta.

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
	["mureta", Vector3(91.6, -1.7, 60.9), Vector3(89.0, -2.7, 58.5)],
	["trono_peca", Vector3(-4.4, 6.5, -17.6), Vector3(-9.0, 6.4, -20.0)],
	["bau", Vector3(61.7, -1.9, 76.4), Vector3(60.0, -2.9, 78.6)],
	["astrolabio", Vector3(71.3, 5.8, -15.6), Vector3(76.0, 5.4, -20.0)],
	["lustre", Vector3(32.8, 9.8, 8.6), Vector3(36.0, 11.6, 12.0)],
	["estatua", Vector3(34.3, 1.9, 4.5), Vector3(32.0, 1.5, 1.9)],
	["porta", Vector3(2.2, 5.1, 10.8), Vector3(0.0, 5.4, 16.6)],
]
## O passeio: [de onde, para onde, olha para (de), olha para (até), segundos].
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
		Vector3(89.0, -1.2, 69.0),
		Vector3(94.0, 0.4, 40.0),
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
