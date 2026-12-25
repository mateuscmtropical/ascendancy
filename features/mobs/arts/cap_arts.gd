class_name CapArts
extends RefCounted
## O repertório da Murkcap, o cogumelo que arrancou as próprias raízes (ArtBook diz o formato):
## cabeçadas de chapéu, chicotadas de raiz, giro de pião, pulo que esmaga, bolas de esporo e a
## nuvem que fica no chão e tira o herói do lugar bom. Números do Claude.

const SPORE: Color = Color(0.95, 0.55, 0.15, 0.9)

const MURKCAP: Dictionary = {
	"name": "murkcap",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.72,
	"moves":
	{
		&"butt":
		{
			"strikes": [Vector4(0.48, 0.55, 2.1, 90.0), Vector4(0.84, 0.7, 2.2, 90.0)],
			"steps": [Vector3(0.34, 0.48, 1.0), Vector3(0.7, 0.84, 1.2)],
			"stop": 0.9,
			"recover": 0.6,
			"range": Vector2(0.0, 2.4),
			"weight": 1.2,
			"holds": true,
			"then": [&"whip", &"top", &"puff"],
		},
		&"whip":
		{
			"strikes": [Vector4(0.5, 0.5, 2.6, 140.0), Vector4(0.86, 0.6, 2.6, 140.0)],
			"recover": 0.6,
			"range": Vector2(0.0, 2.8),
			"rounds": true,
			"then": [&"butt", &"top", &"hop_back"],
		},
		# O pião: recolhe as raízes, deita a borda do chapéu e vem rodando.
		&"top":
		{
			"strikes":
			[
				Vector4(0.62, 0.45, 1.8, 360.0),
				Vector4(0.92, 0.45, 1.8, 360.0),
				Vector4(1.22, 0.6, 1.8, 360.0)
			],
			"steps": [Vector3(0.44, 1.24, 4.6)],
			"stop": 0.5,
			"spin": Vector3(0.34, 1.34, 1800.0),
			"recover": 0.95,
			"range": Vector2(1.2, 5.6),
			"chases": true,
			"rounds": true,
			"then": [&"puff", &"hop_back"],
		},
		&"stomp":
		{
			"strikes": [Vector4(1.06, 1.2, 2.1, 360.0)],
			"steps": [Vector3(0.42, 1.04, 5.4)],
			"stop": 0.2,
			"hop": 2.0,
			"recover": 0.95,
			"range": Vector2(2.2, 6.6),
			"weight": 1.1,
			"chases": true,
			"breaks": true,
			"slams": true,
			"dust_at": 0.0,
			"then": [&"puff", &"whip"],
		},
		# Fecha o chapéu até o chão e solta a nuvem de uma vez: fechada, a espada resvala.
		&"puff":
		{
			"strikes": [Vector4(0.95, 0.5, 2.0, 360.0)],
			"clouds": true,
			"shut": 0.9,
			"recover": 0.7,
			"range": Vector2(0.0, 2.4),
			"weight": 0.8,
			"rounds": true,
			"then": [&"hop_back"],
		},
		&"lob":
		{
			"strikes":
			[
				Vector4(0.66, 0.55, 0.0, 0.0),
				Vector4(0.98, 0.55, 0.0, 0.0),
				Vector4(1.3, 0.55, 0.0, 0.0)
			],
			"spits": 0.85,
			"tint": SPORE,
			"recover": 0.6,
			"range": Vector2(3.4, 11.0),
			"then": [&"stomp", &"top"],
		},
		&"hop_back":
		{
			"strikes": [],
			"steps": [Vector3(0.12, 0.52, -4.0)],
			"hop": 0.8,
			"recover": 0.35,
			"range": Vector2(0.0, 2.0),
			"weight": 0.35,
			"carry": 0.0,
			"then": [&"lob", &"stomp"],
		},
	},
}
