class_name GoblinArts
extends RefCounted
## O repertório dos goblins (ArtBook diz o formato). O goblin 2 luta como o rei em miniatura, de
## cimitarra e escudo; o de tanguinha bate depressa e foge aos pulos; o arqueiro varia o tiro e,
## acuado, crava a flecha e bate com o arco.

const GOBLIN: Dictionary = {
	"name": "goblin",
	"power": 0.55,
	"baked": "goblin",
	"chain": 3,
	"moves":
	{
		&"slash_pair":
		{
			"clip": &"cleaver_combo",
			"pace": 1.55,
			"from": 0.25,
			"link": 0.36,
			"strikes": [Vector4(0.8, 0.5, 2.3, 140.0), Vector4(1.5, 0.6, 2.3, 140.0)],
			"steps": [Vector3(0.66, 0.8, 0.8), Vector3(1.34, 1.5, 1.1)],
			"stop": 1.2,
			"recover": 0.95,
			"range": Vector2(0.0, 2.6),
			"weight": 1.3,
			"then": [&"shield_bash", &"back_sweep", &"rip_up", &"back_hop"],
		},
		&"shield_bash":
		{
			"clip": &"shield_bash",
			"pace": 1.5,
			"from": 0.2,
			"link": 0.32,
			"strikes": [Vector4(0.75, 0.45, 2.1, 90.0)],
			"steps": [Vector3(0.62, 0.75, 1.0)],
			"stop": 1.1,
			"recover": 0.8,
			"range": Vector2(0.0, 2.4),
			"breaks": true,
			"then": [&"rip_up", &"slash_pair", &"low_poke"],
		},
		&"low_poke":
		{
			"clip": &"low_poke",
			"strikes": [Vector4(0.42, 0.55, 2.6, 60.0)],
			"steps": [Vector3(0.28, 0.42, 1.8)],
			"stop": 1.4,
			"recover": 0.6,
			"range": Vector2(0.8, 3.6),
			"then": [&"rip_up", &"slash_pair", &"back_hop"],
		},
		&"rip_up":
		{
			"clip": &"rip_up",
			"strikes": [Vector4(0.4, 0.6, 2.2, 90.0)],
			"steps": [Vector3(0.28, 0.4, 0.8)],
			"stop": 1.2,
			"recover": 0.65,
			"range": Vector2(0.0, 2.4),
			"weight": 0.8,
			"then": [&"hop_chop", &"shield_bash", &"back_hop"],
		},
		&"back_sweep":
		{
			"clip": &"back_sweep",
			"pace": 1.4,
			"from": 0.2,
			"link": 0.3,
			"strikes": [Vector4(0.8, 0.6, 2.2, 360.0)],
			"recover": 1.0,
			"range": Vector2(0.0, 2.2),
			"weight": 0.45,
			"rounds": true,
			"then": [&"low_poke", &"back_hop"],
		},
		&"hop_chop":
		{
			"clip": &"hop_chop",
			"strikes": [Vector4(0.72, 0.95, 2.1, 90.0)],
			"steps": [Vector3(0.36, 0.72, 4.6)],
			"stop": 1.1,
			"hop": 1.0,
			"recover": 0.85,
			"range": Vector2(1.8, 5.8),
			"chases": true,
			"slams": true,
			"then": [&"shield_bash", &"rip_up"],
		},
		&"shield_charge":
		{
			"clip": &"bull_charge",
			"pace": 1.7,
			"from": 0.45,
			"link": 0.6,
			"strikes": [Vector4(1.7, 0.7, 2.0, 90.0)],
			"steps": [Vector3(0.84, 1.7, 8.0)],
			"stop": 1.1,
			"recover": 1.3,
			"range": Vector2(3.4, 8.5),
			"breaks": true,
			"chases": true,
			"then": [&"slash_pair", &"rip_up"],
		},
		&"high_chop":
		{
			"clip": &"held_chop",
			"pace": 1.75,
			"from": 0.25,
			"link": 0.45,
			"strikes": [Vector4(1.6, 1.1, 2.4, 60.0)],
			"steps": [Vector3(1.42, 1.6, 1.2)],
			"stop": 1.2,
			"recover": 1.5,
			"range": Vector2(0.0, 2.8),
			"weight": 0.6,
			"breaks": true,
			"slams": true,
		},
		&"back_hop":
		{
			"clip": &"back_hop",
			"strikes": [],
			"steps": [Vector3(0.14, 0.44, -2.6)],
			"recover": 0.55,
			"range": Vector2(0.0, 3.0),
			"weight": 0.3,
			"carry": 0.0,
			"then": [&"hop_chop", &"low_poke"],
		},
	},
}
const RAGGED: Dictionary = {
	"name": "goblin_ragged",
	"power": 0.7,
	"baked": "goblin",
	"chain": 4,
	"go_on": 0.7,
	"moves":
	{
		&"flail":
		{
			"clip": &"cleaver_combo",
			"pace": 1.8,
			"from": 0.3,
			"link": 0.42,
			"strikes": [Vector4(0.8, 0.5, 2.1, 140.0), Vector4(1.5, 0.55, 2.1, 140.0)],
			"steps": [Vector3(0.66, 0.8, 0.8), Vector3(1.34, 1.5, 1.0)],
			"stop": 1.1,
			"recover": 0.9,
			"range": Vector2(0.0, 2.3),
			"weight": 1.2,
			"then": [&"poke", &"back_hop", &"whirl"],
		},
		&"poke":
		{
			"clip": &"low_poke",
			"pace": 1.1,
			"strikes": [Vector4(0.42, 0.6, 2.4, 60.0)],
			"steps": [Vector3(0.28, 0.42, 2.0)],
			"stop": 1.3,
			"recover": 0.55,
			"range": Vector2(0.6, 3.4),
			"then": [&"poke_again", &"flail", &"back_hop"],
		},
		&"poke_again":
		{
			"clip": &"low_poke",
			"pace": 1.3,
			"link": 0.12,
			"strikes": [Vector4(0.42, 0.5, 2.4, 60.0)],
			"steps": [Vector3(0.28, 0.42, 1.0)],
			"stop": 1.3,
			"recover": 0.6,
			"range": Vector2(0.0, 2.8),
			"weight": 0.4,
			"then": [&"back_hop", &"leap"],
		},
		&"leap":
		{
			"clip": &"hop_chop",
			"pace": 1.1,
			"strikes": [Vector4(0.72, 1.0, 2.0, 100.0)],
			"steps": [Vector3(0.36, 0.72, 5.0)],
			"stop": 1.0,
			"hop": 1.3,
			"recover": 1.0,
			"range": Vector2(2.0, 6.2),
			"chases": true,
			"then": [&"flail", &"back_hop"],
		},
		&"whirl":
		{
			"clip": &"back_sweep",
			"pace": 1.5,
			"from": 0.2,
			"link": 0.3,
			"strikes": [Vector4(0.8, 0.6, 2.0, 360.0)],
			"recover": 1.3,
			"range": Vector2(0.0, 2.0),
			"weight": 0.4,
			"rounds": true,
		},
		&"back_hop":
		{
			"clip": &"back_hop",
			"pace": 1.1,
			"strikes": [],
			"steps": [Vector3(0.14, 0.44, -3.2)],
			"recover": 0.5,
			"range": Vector2(0.0, 3.0),
			"weight": 0.5,
			"carry": 0.0,
			"then": [&"leap", &"poke"],
		},
	},
}
## Os tiros: o acerto de um tiro é a flecha solta (shoots); de perto, briga e pula para trás. O
## arco (GoblinBow) lê "draws", segundos com a mão na corda, e "cant", o quanto ele deita (rad).
const ARCHER: Dictionary = {
	"name": "goblin_archer",
	"power": 0.7,
	"rest": 2.0,
	"baked": "goblin",
	"chain": 3,
	"moves":
	{
		&"shot":
		{
			"clip": &"bow_shot",
			"draws": 0.24,
			"strikes": [Vector4(0.5, 1.0, 0.0, 0.0)],
			"recover": 0.5,
			"range": Vector2(6.0, 25.0),
			"weight": 1.2,
			"shoots": 1,
			"then": [&"snap_shot", &"fan"],
		},
		# Outra em seguida, antes do que se espera.
		&"snap_shot":
		{
			"clip": &"bow_snap",
			"draws": 0.2,
			"cant": 0.75,
			"pace": 1.4,
			"link": 0.1,
			"strikes": [Vector4(0.5, 0.7, 0.0, 0.0)],
			"recover": 0.5,
			"range": Vector2(4.0, 25.0),
			"weight": 0.5,
			"shoots": 1,
			"then": [&"snap_shot", &"fan"],
		},
		&"fan":
		{
			"clip": &"bow_fan",
			"cant": 1.25,
			"strikes": [Vector4(0.72, 0.6, 0.0, 0.0)],
			"recover": 0.8,
			"range": Vector2(4.0, 16.0),
			"weight": 0.7,
			"shoots": 3,
		},
		# Pula para trás e solta no pouso.
		&"hop_shot":
		{
			"clip": &"hop_shot",
			"draws": 0.35,
			"strikes": [Vector4(0.6, 0.8, 0.0, 0.0)],
			"steps": [Vector3(0.14, 0.44, -4.0)],
			"recover": 0.5,
			"range": Vector2(0.0, 9.0),
			"weight": 0.8,
			"shoots": 1,
			"then": [&"snap_shot", &"hop_shot"],
		},
		# Acuado: a flecha vira faca, e o arco, porrete.
		&"arrow_stab":
		{
			"clip": &"arrow_stab",
			"strikes": [Vector4(0.38, 0.55, 2.1, 70.0)],
			"steps": [Vector3(0.26, 0.38, 0.9)],
			"stop": 1.1,
			"recover": 0.6,
			"range": Vector2(0.0, 2.4),
			"weight": 1.6,
			"chases": true,
			"then": [&"bow_whack", &"hop_shot"],
		},
		&"bow_whack":
		{
			"clip": &"bow_whack",
			"strikes": [Vector4(0.44, 0.5, 2.1, 140.0)],
			"steps": [Vector3(0.3, 0.44, 0.5)],
			"stop": 1.1,
			"recover": 0.7,
			"range": Vector2(0.0, 2.3),
			"rounds": true,
			"then": [&"arrow_stab", &"hop_shot"],
		},
	},
}
