class_name WingArts
extends RefCounted
## O repertório da Gloamwing, a mariposa de caverna (ArtBook diz o formato): leve e nunca parada.
## Mergulha de longe, arranha, bate as asas, gira, sobe e despenca, e recua voando para abrir de
## novo. Bate fraco; o perigo é o bando e o ritmo. Os brilhos das asas acendem antes de cada
## acerto (GloamwingModel). Números do Claude.

const GLOAMWING: Dictionary = {
	"name": "gloamwing",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.7,
	"moves":
	{
		&"swoop":
		{
			"strikes": [Vector4(0.66, 1.0, 1.7, 100.0)],
			"steps": [Vector3(0.36, 0.68, 4.8)],
			"stop": 0.7,
			"recover": 0.55,
			"range": Vector2(2.0, 5.8),
			"weight": 1.3,
			"chases": true,
			"then": [&"rake", &"wing_clap", &"flit_back"],
		},
		&"rake":
		{
			"strikes":
			[
				Vector4(0.38, 0.45, 1.8, 90.0),
				Vector4(0.6, 0.45, 1.8, 90.0),
				Vector4(0.82, 0.6, 1.8, 90.0)
			],
			"steps": [Vector3(0.26, 0.38, 0.5), Vector3(0.7, 0.82, 0.5)],
			"stop": 0.9,
			"recover": 0.55,
			"range": Vector2(0.0, 2.1),
			"then": [&"flit_back", &"spiral"],
		},
		&"wing_clap":
		{
			"strikes": [Vector4(0.52, 0.8, 2.4, 120.0)],
			"recover": 0.6,
			"range": Vector2(0.0, 2.4),
			"holds": true,
			"then": [&"flit_back", &"rake", &"plummet"],
		},
		&"spiral":
		{
			"strikes": [Vector4(0.46, 0.5, 1.9, 360.0), Vector4(0.84, 0.6, 1.9, 360.0)],
			"steps": [Vector3(0.3, 0.84, 1.2)],
			"stop": 0.6,
			"spin": Vector3(0.24, 0.92, 720.0),
			"recover": 0.6,
			"range": Vector2(0.0, 2.6),
			"weight": 0.7,
			"rounds": true,
			"then": [&"flit_back"],
		},
		# Sobe até o escuro e cai de uma vez.
		&"plummet":
		{
			"strikes": [Vector4(1.02, 1.2, 1.9, 360.0)],
			"steps": [Vector3(0.3, 1.02, 3.0)],
			"stop": 0.2,
			"hop": 2.1,
			"recover": 0.95,
			"range": Vector2(1.2, 4.6),
			"weight": 0.7,
			"breaks": true,
			"slams": true,
			"dust_at": 0.0,
		},
		&"flit_back":
		{
			"strikes": [],
			"steps": [Vector3(0.04, 0.4, -2.8)],
			"hop": 0.6,
			"recover": 0.45,
			"range": Vector2(0.0, 2.0),
			"weight": 0.4,
			"carry": 0.0,
			"then": [&"swoop", &"plummet"],
		},
	},
}
