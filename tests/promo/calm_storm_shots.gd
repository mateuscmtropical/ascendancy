class_name CalmStormShots
extends RefCounted
## Roteiro de "Calmaria e tempestade" (CalmStormDirector). Cada tomada: nome, segundos no vídeo,
## hora do céu (DayNightCycle), lugar da heroína no chão (x, z), rumo em graus (0 = +Z), duas poses
## de câmera [olho, alvo] no espaço da heroína (+X direita dela, +Y para cima do chão dela, +Z
## frente) e eventos [segundos, ação, argumentos...] (walk, run, stop, charge, release).

const SHOTS: Array[Dictionary] = [
	{
		"name": "scout_west",
		"seconds": 2.0,
		"time": 0.4,
		"spot": Vector2(-200.0, -57.0),
		"facing": -90.0,
		"camera":
		[[Vector3(0, 160, -1), Vector3(0, 0, 0)], [Vector3(0, 160, -1), Vector3(0, 0, 0)]],
	},
	{
		"name": "scout_south",
		"seconds": 2.0,
		"time": 0.4,
		"spot": Vector2(-60.0, -200.0),
		"facing": 0.0,
		"camera":
		[[Vector3(0, 160, -1), Vector3(0, 0, 0)], [Vector3(0, 160, -1), Vector3(0, 0, 0)]],
	},
	{
		"name": "scout_north",
		"seconds": 2.0,
		"time": 0.4,
		"spot": Vector2(-60.0, 120.0),
		"facing": 0.0,
		"camera":
		[[Vector3(0, 160, -1), Vector3(0, 0, 0)], [Vector3(0, 160, -1), Vector3(0, 0, 0)]],
	},
]
