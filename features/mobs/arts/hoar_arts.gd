class_name HoarArts
extends RefCounted
## O repertório da Hoarskull, o frio que veste a caveira de um lobo (ArtBook diz o formato): os
## cacos de gelo dela viram espada, anel, lança, saraivada e fila de espinhos. O maior golpe
## espalha os cacos e a deixa nua por um segundo (a abertura). Números do Claude.

const HOARSKULL: Dictionary = {
	"name": "hoarskull",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.72,
	"moves":
	{
		# A espada: vai, volta e cai de cima.
		&"cleave":
		{
			"strikes":
			[
				Vector4(0.62, 0.55, 2.7, 130.0),
				Vector4(1.02, 0.55, 2.7, 130.0),
				Vector4(1.56, 0.95, 2.9, 60.0)
			],
			"steps": [Vector3(0.44, 0.62, 0.8), Vector3(0.84, 1.02, 0.8), Vector3(1.36, 1.56, 1.0)],
			"stop": 1.2,
			"recover": 0.75,
			"range": Vector2(0.0, 3.0),
			"weight": 1.2,
			"holds": true,
			"then": [&"halo", &"shatter", &"drift"],
		},
		&"halo":
		{
			"strikes": [Vector4(0.6, 0.5, 2.3, 360.0), Vector4(0.98, 0.65, 2.3, 360.0)],
			"steps": [Vector3(0.4, 0.98, 1.4)],
			"stop": 0.7,
			"recover": 0.6,
			"range": Vector2(0.0, 2.8),
			"weight": 0.8,
			"rounds": true,
			"then": [&"drift", &"cleave", &"thorns"],
		},
		&"lance":
		{
			"strikes": [Vector4(0.8, 1.1, 1.9, 70.0)],
			"steps": [Vector3(0.52, 0.84, 7.0)],
			"stop": 0.9,
			"recover": 0.7,
			"range": Vector2(2.8, 7.4),
			"weight": 1.2,
			"chases": true,
			"then": [&"cleave", &"halo", &"shatter"],
		},
		&"volley":
		{
			"strikes":
			[
				Vector4(0.72, 0.5, 0.0, 0.0),
				Vector4(0.94, 0.5, 0.0, 0.0),
				Vector4(1.16, 0.5, 0.0, 0.0)
			],
			"shoots": 1,
			"recover": 0.6,
			"range": Vector2(3.6, 13.0),
			"then": [&"lance", &"thorns"],
		},
		# Crava os cacos no chão, e uma fila de espinhos sai até o herói.
		&"thorns":
		{
			"strikes": [Vector4(0.6, 0.8, 0.0, 0.0)],
			"spikes": Vector4(0.0, 5.0, 0.42, 0.13),
			"recover": 1.0,
			"range": Vector2(1.6, 9.0),
			"weight": 0.8,
			"then": [&"lance"],
		},
		&"shatter":
		{
			"strikes": [Vector4(1.0, 1.35, 2.8, 360.0)],
			"recover": 1.35,
			"range": Vector2(0.0, 2.6),
			"weight": 0.6,
			"rounds": true,
			"breaks": true,
		},
		&"drift":
		{
			"strikes": [],
			"steps": [Vector3(0.06, 0.5, -3.6)],
			"recover": 0.56,
			"range": Vector2(0.0, 2.0),
			"weight": 0.35,
			"carry": 0.0,
			"then": [&"volley", &"thorns", &"lance"],
		},
	},
}


## A cabeça permanece baixa até os espinhos saírem e sobe sem saltar
## 34 cm num único quadro ao acabar a espera.
static func thorn_hold(age: float) -> float:
	return 1.0 - smoothstep(0.4, 0.74, age)


## Brinebell, 2,5–4,5 s. A contração precede o impulso e a volta é longa.
static func drift_lift(phase: float) -> float:
	var dip := smoothstep(0.0, 0.14, phase) * (1.0 - smoothstep(0.14, 0.32, phase))
	var lift := smoothstep(0.16, 0.45, phase) * (1.0 - smoothstep(0.45, 1.0, phase))
	return 0.23 * lift - 0.085 * dip
