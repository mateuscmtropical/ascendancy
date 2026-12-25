class_name BellArts
extends RefCounted
## O repertório da Brinebell, a medusa do templo afundado (ArtBook diz o formato): de longe cospe
## três bolhas de salmoura e vem de jato; de perto chicoteia, gira com os tentáculos abertos e
## solta o choque em volta, com o anel no chão. Recua num jato para abrir de novo. Números do
## Claude.

const BRINE: Color = Color(0.2, 0.85, 0.8, 0.8)

const BRINEBELL: Dictionary = {
	"name": "brinebell",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.68,
	"moves":
	{
		&"lash":
		{
			"strikes": [Vector4(0.5, 0.55, 2.5, 110.0), Vector4(0.86, 0.65, 2.5, 110.0)],
			"steps": [Vector3(0.36, 0.5, 0.6), Vector3(0.7, 0.86, 0.6)],
			"stop": 1.0,
			"recover": 0.6,
			"range": Vector2(0.0, 2.6),
			"holds": true,
			"then": [&"shock", &"whorl", &"ebb"],
		},
		&"whorl":
		{
			"strikes":
			[
				Vector4(0.5, 0.45, 2.0, 360.0),
				Vector4(0.78, 0.45, 2.0, 360.0),
				Vector4(1.06, 0.6, 2.0, 360.0)
			],
			"steps": [Vector3(0.34, 1.06, 2.6)],
			"stop": 0.7,
			"spin": Vector3(0.28, 1.16, 1080.0),
			"recover": 0.75,
			"range": Vector2(0.4, 3.6),
			"weight": 0.8,
			"rounds": true,
			"then": [&"ebb", &"shock"],
		},
		# Encolhe, junta a carga e solta em volta: sai-se do anel ou bate-se antes.
		&"shock":
		{
			"strikes": [Vector4(1.05, 1.25, 3.1, 360.0)],
			"recover": 0.9,
			"range": Vector2(0.0, 2.9),
			"weight": 0.7,
			"rounds": true,
			"breaks": true,
			"then": [&"ebb", &"spit"],
		},
		&"plunge":
		{
			"strikes": [Vector4(1.0, 1.1, 2.1, 360.0)],
			"steps": [Vector3(0.3, 0.96, 3.6)],
			"stop": 0.2,
			"hop": 1.9,
			"recover": 0.9,
			"range": Vector2(1.6, 5.0),
			"weight": 0.7,
			"slams": true,
			"dust_at": 0.0,
			"then": [&"lash", &"shock"],
		},
		&"ram":
		{
			"strikes": [Vector4(0.74, 0.95, 1.6, 90.0)],
			"steps": [Vector3(0.44, 0.76, 5.6)],
			"stop": 0.8,
			"recover": 0.65,
			"range": Vector2(2.4, 6.6),
			"weight": 1.2,
			"chases": true,
			"then": [&"lash", &"whorl", &"shock"],
		},
		&"spit":
		{
			"strikes":
			[
				Vector4(0.6, 0.6, 0.0, 0.0),
				Vector4(0.92, 0.6, 0.0, 0.0),
				Vector4(1.24, 0.6, 0.0, 0.0)
			],
			"spits": 0.8,
			"tint": BRINE,
			"recover": 0.6,
			"range": Vector2(3.4, 10.0),
			"then": [&"ram", &"plunge"],
		},
		&"ebb":
		{
			"strikes": [],
			"steps": [Vector3(0.04, 0.44, -3.4)],
			"hop": 0.4,
			"recover": 0.4,
			"range": Vector2(0.0, 2.0),
			"weight": 0.35,
			"carry": 0.0,
			"then": [&"spit", &"ram"],
		},
	},
}
