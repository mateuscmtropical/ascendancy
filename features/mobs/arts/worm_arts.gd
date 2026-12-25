class_name WormArts
extends RefCounted
## O repertório da Delvemaw, o verme do pomar (ArtBook diz o formato): corre por baixo da terra e
## estoura debaixo do herói, morde três vezes, varre rente ao chão, despenca o corpo inteiro e
## fica com a cabeça presa (a abertura), roda feito broca, cospe torrões e some para outro lado.
## Números do Claude.

const CLOD: Color = Color(0.3, 0.2, 0.13)

const DELVEMAW: Dictionary = {
	"name": "delvemaw",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.8,
	"moves":
	{
		# Cava até debaixo do herói, para, e o anel mostra onde sai.
		&"erupt":
		{
			"strikes": [Vector4(1.3, 1.35, 1.75, 360.0)],
			"steps": [Vector3(0.2, 0.82, 8.5)],
			"stop": 0.2,
			"recover": 0.7,
			"range": Vector2(2.4, 9.5),
			"weight": 1.4,
			"chases": true,
			"breaks": true,
			"slams": true,
			"dust_at": 0.0,
			"then": [&"snap", &"scythe", &"gyre"],
		},
		&"snap":
		{
			"strikes":
			[
				Vector4(0.46, 0.5, 2.5, 80.0),
				Vector4(0.76, 0.5, 2.5, 80.0),
				Vector4(1.12, 0.75, 2.8, 80.0)
			],
			"recover": 0.6,
			"range": Vector2(0.0, 2.7),
			"weight": 1.2,
			"holds": true,
			"then": [&"scythe", &"flail", &"delve"],
		},
		&"scythe":
		{
			"strikes": [Vector4(0.78, 0.95, 2.8, 230.0)],
			"recover": 0.6,
			"range": Vector2(0.0, 2.8),
			"rounds": true,
			"then": [&"snap", &"flail", &"delve"],
		},
		# O corpo inteiro no chão, em linha: longe, estreito, e a cabeça fica presa.
		&"flail":
		{
			"strikes": [Vector4(1.0, 1.3, 3.6, 42.0)],
			"recover": 1.25,
			"range": Vector2(0.8, 3.8),
			"weight": 0.9,
			"breaks": true,
			"slams": true,
			"dust_at": 0.75,
		},
		&"gyre":
		{
			"strikes": [Vector4(0.62, 0.6, 2.1, 360.0), Vector4(1.0, 0.75, 2.1, 360.0)],
			"recover": 0.65,
			"range": Vector2(0.0, 2.2),
			"weight": 0.7,
			"rounds": true,
			"then": [&"delve", &"flail"],
		},
		&"spew":
		{
			"strikes":
			[Vector4(0.7, 0.6, 0.0, 0.0), Vector4(1.0, 0.6, 0.0, 0.0), Vector4(1.3, 0.6, 0.0, 0.0)],
			"spits": 0.8,
			"tint": CLOD,
			"recover": 0.6,
			"range": Vector2(3.6, 10.0),
			"weight": 1.4,
			"then": [&"erupt"],
		},
		# Some no buraco e sai mais longe.
		&"delve":
		{
			"strikes": [],
			"steps": [Vector3(0.28, 0.86, -7.0)],
			"recover": 0.94,
			"range": Vector2(0.0, 2.4),
			"weight": 0.4,
			"carry": 0.0,
			"then": [&"erupt", &"spew"],
		},
	},
}
