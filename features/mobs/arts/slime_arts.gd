class_name SlimeArts
extends RefCounted
## O repertório dos slimes (ArtBook diz o formato). O pequeno tem quatro ossos e luta aos pulos, com
## o corpo que amassa e estica; o grande não pula: estica os braços, derrete e escorrega, joga
## pedaços dele mesmo (as poses próprias em SlimeClips, as outras do Mire).

## De onde sai o naco: a ponta da mão direita, no modelo em repouso.
const GLOB_LEAVES: Array = ["forearm.R", Vector3(-0.47, 0.66, 0.0), true]

const BLOB: Dictionary = {
	"name": "slime_blob",
	"power": 0.4,
	"chain": 3,
	"go_on": 0.55,
	"moves":
	{
		# O encontrão da espécie.
		&"bump":
		{
			"strikes": [Vector4(0.45, 0.8, 1.7, 110.0)],
			"steps": [Vector3(0.32, 0.45, 0.7)],
			"stop": 0.8,
			"squash": [Vector2(0.32, 0.45)],
			"recover": 0.5,
			"range": Vector2(0.0, 1.7),
			"weight": 1.3,
			"then": [&"twin_hop", &"spin_splat"],
		},
		# Dois pulinhos seguidos, um de cada lado do compasso.
		&"twin_hop":
		{
			"still": true,
			"strikes": [Vector4(0.42, 0.4, 1.6, 120.0), Vector4(0.84, 0.5, 1.6, 120.0)],
			"steps": [Vector3(0.22, 0.42, 0.9), Vector3(0.64, 0.84, 0.9)],
			"stop": 0.8,
			"hop": 0.45,
			"squash": [Vector2(0.22, 0.42), Vector2(0.64, 0.84)],
			"recover": 0.6,
			"range": Vector2(0.0, 2.2),
			"then": [&"spin_splat", &"high_drop"],
		},
		# Rasteiro: escorrega como sabão na direção dele.
		&"skid":
		{
			"still": true,
			"strikes": [Vector4(0.6, 0.7, 1.5, 90.0)],
			"steps": [Vector3(0.34, 0.6, 3.6)],
			"stop": 0.8,
			"squash": [Vector2(0.6, 0.62)],
			"recover": 0.6,
			"range": Vector2(1.6, 4.4),
			"chases": true,
			"then": [&"bump", &"spin_splat"],
		},
		# Bem alto, e cai espalhando.
		&"high_drop":
		{
			"still": true,
			"strikes": [Vector4(1.0, 0.85, 1.6, 360.0)],
			"steps": [Vector3(0.45, 1.0, 3.6)],
			"stop": 0.6,
			"hop": 1.9,
			"squash": [Vector2(0.45, 1.0)],
			"recover": 0.9,
			"range": Vector2(1.0, 4.4),
			"weight": 0.8,
			"slams": true,
			"dust_at": 0.0,
		},
		&"spin_splat":
		{
			"still": true,
			"strikes": [Vector4(0.6, 0.55, 1.6, 360.0)],
			"spin": Vector3(0.3, 0.75, 360.0),
			"squash": [Vector2(0.58, 0.6)],
			"recover": 0.7,
			"range": Vector2(0.0, 1.6),
			"weight": 0.5,
			"rounds": true,
		},
	},
}
const BRUTE: Dictionary = {
	"name": "slime_brute",
	"power": 0.6,
	"baked": "slime",
	"gaits": SlimeClips.GAITS,
	"chain": 4,
	"moves":
	{
		# O braço abre atrás e varre a frente inteira.
		&"wide_slap":
		{
			"clip": &"wide_slap",
			"strikes": [Vector4(0.5, 0.7, 3.4, 150.0)],
			"steps": [Vector3(0.36, 0.5, 0.6)],
			"recover": 0.6,
			"range": Vector2(0.0, 3.4),
			"then": [&"arm_jab", &"tendril_lash", &"double_fist", &"windmill"],
		},
		&"double_fist":
		{
			"clip": &"double_fist",
			"strikes": [Vector4(0.8, 1.05, 3.2, 90.0)],
			"steps": [Vector3(0.64, 0.8, 0.8)],
			"recover": 0.9,
			"range": Vector2(0.0, 3.2),
			"weight": 0.8,
			"breaks": true,
			"holds": true,
			"slams": true,
			"then": [&"undertow", &"puddle_rush"],
		},
		# Um braço, o outro, o primeiro, os dois, andando para cima do herói.
		&"windmill":
		{
			"clip": &"windmill",
			"link": 0.14,
			"strikes":
			[
				Vector4(0.5, 0.42, 3.2, 70.0),
				Vector4(0.84, 0.42, 3.2, 70.0),
				Vector4(1.18, 0.46, 3.2, 70.0),
				Vector4(1.72, 0.95, 3.4, 80.0)
			],
			"steps":
			[
				Vector3(0.36, 0.5, 0.9),
				Vector3(0.7, 0.84, 0.9),
				Vector3(1.04, 1.18, 0.9),
				Vector3(1.56, 1.72, 0.9)
			],
			"recover": 1.2,
			"range": Vector2(0.0, 3.8),
			"weight": 0.9,
			"slams": true,
		},
		# Derrete, escorrega em poça pelo chão e sobe com os dois braços.
		&"puddle_rush":
		{
			"clip": &"puddle_rush",
			"strikes": [Vector4(1.2, 0.95, 3.0, 120.0)],
			"steps": [Vector3(0.42, 1.08, 8.0)],
			"stop": 1.1,
			"recover": 0.9,
			"range": Vector2(2.8, 9.5),
			"weight": 1.2,
			"chases": true,
			"then": [&"wide_slap", &"clap", &"windmill"],
		},
		# Arranca um naco da barriga e joga; o anel no chão mostra onde ele cai.
		&"glob_throw":
		{
			"clip": &"glob_throw",
			"leaves": GLOB_LEAVES,
			"strikes": [Vector4(0.92, 0.8, 0.0, 0.0)],
			"spits": 0.85,
			"recover": 0.7,
			"range": Vector2(4.5, 14.0),
			"then": [&"puddle_rush"],
		},
		&"arm_jab":
		{
			"clip": &"arm_jab",
			"strikes": [Vector4(0.44, 0.55, 3.8, 50.0)],
			"recover": 0.6,
			"range": Vector2(0.0, 3.8),
			"then": [&"clap", &"tendril_lash", &"wide_slap"],
		},
		&"clap":
		{
			"clip": &"clap",
			"strikes": [Vector4(0.58, 0.75, 3.0, 130.0)],
			"recover": 0.75,
			"range": Vector2(0.0, 3.0),
			"then": [&"undertow", &"bog_hammer"],
		},
		&"tendril_lash":
		{
			"clip": &"tendril_lash",
			"pace": 1.5,
			"from": 0.2,
			"link": 0.35,
			"strikes": [Vector4(0.9, 0.5, 3.8, 120.0), Vector4(1.78, 0.6, 3.8, 110.0)],
			"steps": [Vector3(0.76, 0.9, 0.6), Vector3(1.62, 1.78, 0.9)],
			"recover": 1.1,
			"range": Vector2(0.0, 4.2),
			"weight": 1.2,
			"then": [&"clap", &"double_fist"],
		},
		&"bog_hammer":
		{
			"clip": &"bog_hammer",
			"pace": 1.45,
			"from": 0.2,
			"link": 0.4,
			"strikes": [Vector4(1.3, 1.1, 3.6, 60.0)],
			"steps": [Vector3(1.08, 1.3, 1.2)],
			"recover": 1.5,
			"range": Vector2(0.0, 3.8),
			"weight": 0.7,
			"breaks": true,
			"holds": true,
			"slams": true,
		},
		&"body_flop":
		{
			"clip": &"body_flop",
			"pace": 1.4,
			"from": 0.2,
			"strikes": [Vector4(1.25, 0.95, 2.8, 360.0)],
			"steps": [Vector3(0.82, 1.25, 7.0)],
			"stop": 1.2,
			"hop": 2.2,
			"recover": 1.6,
			"range": Vector2(3.0, 8.5),
			"weight": 0.35,
			"chases": true,
			"slams": true,
			"dust_at": 0.0,
			"then": [&"wide_slap", &"undertow"],
		},
		# Roda os braços em volta: um anel só, dos três do Mire.
		&"undertow":
		{
			"clip": &"undertow",
			"pace": 1.7,
			"from": 0.35,
			"link": 0.5,
			"strikes": [Vector4(1.4, 0.7, 2.9, 360.0), Vector4(2.1, 0.7, 2.9, 360.0)],
			"recover": 1.4,
			"range": Vector2(0.0, 2.8),
			"weight": 0.5,
			"rounds": true,
			"slams": true,
			"dust_at": 0.0,
		},
	},
}
