class_name JawArts
extends RefCounted
## O repertório do Lockjaw, o bicho que mora no baú (ArtBook diz o formato). Três armas que se
## ligam: a mordida (curta e rápida), a língua (longa, reta ou em volta) e a própria caixa, que
## fecha, aguenta o golpe e despenca em cima de quem está perto. O bote de quem abriu a tampa
## (gulp) só sai na emboscada. Números do Claude.
##
## A mais que o ArtBook, para o corpo (LockjawModel):
## - tongue: até onde a língua vai, em metros, em cada acerto;
## - shut: até este segundo a tampa está fechada, e o golpe do herói bate em madeira.

const LOCKJAW: Dictionary = {
	"name": "lockjaw",
	"power": 0.62,
	"chain": 4,
	"go_on": 0.72,
	"moves":
	{
		&"gulp":
		{
			"strikes": [Vector4(0.62, 1.3, 2.1, 110.0)],
			"steps": [Vector3(0.42, 0.6, 1.0)],
			"stop": 0.9,
			"rear": 0.5,
			"recover": 0.7,
			"range": Vector2(-1.0, -1.0),
			"carry": 0.3,
			"then": [&"triple_snap", &"tongue_round"],
		},
		&"chomp":
		{
			"strikes": [Vector4(0.46, 0.85, 2.0, 80.0)],
			"steps": [Vector3(0.3, 0.46, 1.1)],
			"stop": 1.0,
			"rear": 0.3,
			"recover": 0.6,
			"range": Vector2(0.0, 2.3),
			"weight": 1.2,
			"holds": true,
			"then": [&"triple_snap", &"tongue_round", &"box_drop"],
		},
		&"triple_snap":
		{
			"strikes":
			[
				Vector4(0.36, 0.5, 2.0, 80.0),
				Vector4(0.62, 0.5, 2.0, 80.0),
				Vector4(1.06, 0.95, 2.2, 90.0)
			],
			"steps": [Vector3(0.24, 0.36, 0.6), Vector3(0.5, 0.62, 0.6), Vector3(0.88, 1.06, 1.2)],
			"stop": 1.0,
			"rear": 0.22,
			"recover": 0.75,
			"range": Vector2(0.0, 2.3),
			"then": [&"hop_back", &"tongue_lash"],
		},
		# A língua reta: longe, estreita, sai quem anda de lado.
		&"tongue_lash":
		{
			"strikes": [Vector4(0.56, 0.7, 4.4, 24.0)],
			"tongue": 3.9,
			"commit": 0.24,
			"recover": 0.6,
			"range": Vector2(1.9, 4.6),
			"weight": 1.2,
			"holds": true,
			"then": [&"scuttle", &"tongue_twice", &"box_drop"],
		},
		&"tongue_twice":
		{
			"strikes": [Vector4(0.4, 0.5, 4.0, 26.0), Vector4(0.82, 0.6, 4.4, 26.0)],
			"steps": [Vector3(0.5, 0.74, 0.8)],
			"stop": 1.2,
			"tongue": 3.8,
			"recover": 0.7,
			"range": Vector2(1.6, 4.6),
			"weight": 0.8,
			"then": [&"scuttle"],
		},
		&"tongue_round":
		{
			"strikes": [Vector4(0.52, 0.75, 2.7, 360.0)],
			"spin": Vector3(0.22, 0.78, 360.0),
			"tongue": 2.2,
			"recover": 0.75,
			"range": Vector2(0.0, 2.5),
			"weight": 0.6,
			"rounds": true,
			"then": [&"chomp", &"hop_back"],
		},
		# Corre de lado, como caranguejo, e chega mordendo.
		&"scuttle":
		{
			"strikes": [Vector4(0.62, 0.6, 2.0, 80.0), Vector4(0.9, 0.7, 2.0, 80.0)],
			"steps": [Vector3(0.12, 0.6, 4.4), Vector3(0.76, 0.9, 0.8)],
			"stop": 1.0,
			"rear": 0.2,
			"recover": 0.65,
			"range": Vector2(2.4, 5.6),
			"chases": true,
			"then": [&"tongue_round", &"triple_snap"],
		},
		# Fecha a tampa, salta e cai com a caixa toda.
		&"box_drop":
		{
			"strikes": [Vector4(0.98, 1.15, 2.2, 360.0)],
			"steps": [Vector3(0.44, 0.98, 2.6)],
			"stop": 0.3,
			"hop": 1.7,
			"shut": 0.98,
			"recover": 1.0,
			"range": Vector2(1.2, 4.4),
			"weight": 0.7,
			"breaks": true,
			"slams": true,
			"dust_at": 0.0,
		},
		# Vira baú no meio da luta; quem insiste em bater leva a tampa e a língua em volta.
		&"clam":
		{
			"strikes": [Vector4(1.3, 0.9, 2.6, 360.0)],
			"spin": Vector3(1.08, 1.62, 360.0),
			"shut": 1.1,
			"tongue": 2.2,
			"recover": 0.9,
			"range": Vector2(0.0, 2.6),
			"weight": 0.45,
			"breaks": true,
			"rounds": true,
			"then": [&"chomp"],
		},
		&"hop_back":
		{
			"strikes": [],
			"steps": [Vector3(0.05, 0.42, -2.4)],
			"hop": 0.5,
			"recover": 0.5,
			"range": Vector2(0.0, 2.0),
			"weight": 0.35,
			"carry": 0.0,
			"then": [&"tongue_lash", &"scuttle", &"box_drop"],
		},
	},
}


## A caixa se comprime, rebate e assenta. Antes do acerto, age vale INF.
static func rebound(age: float) -> float:
	return exp(-age * 8.5) * cos(age * 22.0) if age < 0.55 else 0.0


## A dobradiça bate no acerto. A terceira mordida abre inteira e segura o fecho.
static func bite(
	artist: CreatureArtist, coil: float, age: float, index: int, rest: float, gape: float
) -> float:
	var final := artist.current() == &"triple_snap" and index == 2
	var peak := gape if final or artist.current() == &"gulp" else gape * 0.82
	var angle := lerpf(rest, peak, smoothstep(0.0, 0.12, coil))
	var close := smoothstep(0.012, 0.095, artist.seconds_to_strike())
	var pause := 0.11 if final else 0.055
	return angle * close * smoothstep(pause, pause + 0.105, age)
