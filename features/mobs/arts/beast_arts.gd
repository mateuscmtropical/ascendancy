class_name BeastArts
extends RefCounted
## O repertório do lobo e do javali (ArtBook diz o formato). O lobo morde e sai, muda de lado e
## emenda o giro da cauda em quem o contorna; o javali corre, gancha e volta correndo.

const WOLF: Dictionary = {
	"name": "wolf",
	"power": 0.36,
	"baked": "wolf",
	"chain": 3,
	"moves":
	{
		# O bote da espécie, com o salto (CreatureLeap).
		&"throat_bite":
		{
			"strikes": [Vector4(0.42, 0.8, 2.2, 100.0)],
			"steps": [Vector3(0.24, 0.42, 1.4)],
			"stop": 1.2,
			"recover": 0.5,
			"range": Vector2(0.0, 3.0),
			"then": [&"twin_bite", &"tail_whirl", &"back_hop"],
		},
		&"twin_bite":
		{
			"clip": &"twin_bite",
			"pace": 1.55,
			"from": 0.2,
			"link": 0.3,
			"strikes": [Vector4(0.75, 0.5, 2.2, 90.0), Vector4(1.35, 0.55, 2.3, 90.0)],
			"steps": [Vector3(0.6, 0.75, 0.8), Vector3(1.15, 1.35, 1.2)],
			"stop": 1.2,
			"recover": 0.75,
			"range": Vector2(0.0, 2.8),
			"weight": 1.3,
			"then": [&"rake", &"tail_whirl", &"back_hop", &"throat_bite"],
		},
		&"rake":
		{
			"clip": &"rake",
			"pace": 1.6,
			"from": 0.2,
			"link": 0.3,
			"strikes": [Vector4(0.8, 0.5, 2.1, 130.0), Vector4(1.65, 0.7, 2.2, 130.0)],
			"steps": [Vector3(0.66, 0.8, 0.6), Vector3(1.45, 1.65, 1.0)],
			"stop": 1.2,
			"recover": 0.85,
			"range": Vector2(0.0, 2.6),
			"holds": true,
			"then": [&"throat_bite", &"lunge_bite", &"back_hop"],
		},
		&"lunge_bite":
		{
			"clip": &"lunge_bite",
			"strikes": [Vector4(0.44, 0.65, 2.3, 70.0)],
			"steps": [Vector3(0.28, 0.44, 3.4)],
			"stop": 1.2,
			"recover": 0.5,
			"range": Vector2(1.4, 4.4),
			"chases": true,
			"then": [&"twin_bite", &"rake", &"back_hop"],
		},
		&"tail_whirl":
		{
			"clip": &"tail_whirl",
			"pace": 1.5,
			"from": 0.2,
			"link": 0.25,
			"strikes": [Vector4(0.85, 0.6, 2.2, 360.0)],
			"recover": 0.8,
			"range": Vector2(0.0, 2.2),
			"weight": 0.5,
			"rounds": true,
			"then": [&"lunge_bite", &"back_hop"],
		},
		&"pounce":
		{
			"clip": &"pounce",
			"pace": 1.35,
			"from": 0.25,
			"link": 0.45,
			"strikes": [Vector4(1.15, 0.95, 1.9, 140.0)],
			"steps": [Vector3(0.87, 1.15, 6.0)],
			"stop": 1.0,
			"hop": 1.3,
			"recover": 1.0,
			"range": Vector2(3.0, 7.5),
			"chases": true,
			"then": [&"twin_bite", &"rake", &"tail_whirl"],
		},
		# Sai de perto aos pulos e às vezes volta no mesmo fôlego.
		&"back_hop":
		{
			"clip": &"back_hop",
			"strikes": [],
			"steps": [Vector3(0.14, 0.44, -2.8)],
			"recover": 0.55,
			"range": Vector2(0.0, 3.2),
			"weight": 0.35,
			"carry": 0.0,
			"then": [&"pounce", &"lunge_bite"],
		},
	},
}
const BOAR: Dictionary = {
	"name": "boar",
	"power": 0.65,
	"baked": "boar",
	"chain": 3,
	"moves":
	{
		# O tranco da espécie.
		&"butt":
		{
			"strikes": [Vector4(0.45, 0.75, 2.1, 90.0)],
			"steps": [Vector3(0.3, 0.45, 1.2)],
			"stop": 1.2,
			"recover": 0.55,
			"range": Vector2(0.0, 2.6),
			"then": [&"quick_hook", &"tusk_toss"],
		},
		&"quick_hook":
		{
			"clip": &"quick_hook",
			"strikes": [Vector4(0.38, 0.4, 2.1, 120.0), Vector4(0.72, 0.45, 2.1, 120.0)],
			"steps": [Vector3(0.26, 0.38, 0.8), Vector3(0.6, 0.72, 0.8)],
			"stop": 1.2,
			"recover": 0.6,
			"range": Vector2(0.0, 2.6),
			"weight": 1.2,
			"then": [&"tusk_toss", &"back_kick"],
		},
		&"tusk_toss":
		{
			"clip": &"tusk_toss",
			"pace": 1.35,
			"from": 0.2,
			"link": 0.3,
			"strikes": [Vector4(0.82, 0.9, 2.2, 80.0)],
			"steps": [Vector3(0.7, 0.82, 1.0)],
			"stop": 1.2,
			"recover": 1.1,
			"range": Vector2(0.0, 2.6),
			"breaks": true,
			"holds": true,
		},
		&"side_swipe":
		{
			"clip": &"side_swipe",
			"pace": 1.5,
			"from": 0.2,
			"link": 0.3,
			"strikes": [Vector4(0.8, 0.45, 2.1, 150.0), Vector4(1.55, 0.55, 2.2, 150.0)],
			"steps": [Vector3(0.68, 0.8, 0.8), Vector3(1.42, 1.55, 1.0)],
			"stop": 1.2,
			"recover": 0.9,
			"range": Vector2(0.0, 2.6),
			"then": [&"butt", &"back_kick"],
		},
		# A corrida atravessa o lugar onde o herói estava; volta de gancho em quem saiu de lado.
		&"charge":
		{
			"clip": &"long_charge",
			"pace": 1.5,
			"from": 0.35,
			"link": 0.6,
			"strikes": [Vector4(1.6, 1.0, 2.0, 80.0)],
			"steps": [Vector3(1.0, 1.6, 10.0)],
			"stop": 1.0,
			"commit": 0.24,
			"recover": 1.3,
			"range": Vector2(3.2, 10.0),
			"chases": true,
			"weight": 1.4,
			"then": [&"side_swipe", &"quick_hook"],
		},
		&"trample":
		{
			"clip": &"trample",
			"pace": 1.45,
			"from": 0.25,
			"link": 0.4,
			"strikes": [Vector4(1.2, 0.8, 2.2, 360.0)],
			"recover": 1.2,
			"range": Vector2(0.0, 2.3),
			"weight": 0.6,
			"slams": true,
			"rounds": true,
		},
		&"back_kick":
		{
			"clip": &"back_kick",
			"strikes": [Vector4(0.4, 0.6, 2.0, 360.0)],
			"recover": 0.7,
			"range": Vector2(0.0, 2.0),
			"weight": 0.3,
			"rounds": true,
			"then": [&"butt"],
		},
	},
}
