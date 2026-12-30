class_name ArcherClips
extends RefCounted
## Os golpes do goblin arqueiro em poses (PoseClips): atira de lado, com o braço do arco esticado e
## a corda na bochecha. As mãos seguem o peito, que está virado: "left" para o lado dele é para a
## frente do tiro. Tempos e poses do Claude.

const READY: Dictionary = {
	"hips": Vector3(6, -14, 0),
	"chest": Vector3(4, -10, 0),
	"@head": Vector3(2, 0, 0),
	"hips_at": Vector3(0, -0.04, 0),
	"hand": Vector3(-0.32, 0.6, 0.14),
	"blade": Vector3(0.1, 0.0, 1.0),
	"plane": PoseClips.ACROSS,
	"free": 1.0,
	"left": Vector3(0.3, 0.66, 0.34),
	"foot.L": Vector3(0.04, 0, 0.08),
	"foot.R": Vector3(-0.04, 0, -0.06),
}
## The bow has no sword hilt to brace the wrist. Keep a little turn for
## the nock, but let the elbow carry the fingers through the release.
const DRAW_WRIST: float = 0.88

## A mão vai à aljava, por cima do ombro, e o corpo já vira de lado.
const REACH: Dictionary = {
	"hips": Vector3(-4, -30, 0),
	"chest": Vector3(-8, -18, 0),
	"@head": Vector3(0, 0, 0),
	"hips_at": Vector3(0, -0.02, -0.06),
	"hand": Vector3(-0.29, 1.14, -0.14),
	"left": Vector3(0.46, 0.7, 0.32),
	"foot.L": Vector3(0.0, 0.1, 0.14),
}
## De lado, a mão da corda já no arco, o pé da frente cravado (ref: bow-fighting-example).
const GRAB: Dictionary = {
	"hips": Vector3(6, -48, -5),
	"chest": Vector3(4, -30, -5),
	"@head": Vector3(0, 0, 0),
	"hips_at": Vector3(0, -0.15, 0.06),
	"hand": Vector3(0.26, 0.88, 0.16),
	"blade": Vector3(0.966, 0.0, 0.26),
	"plane": Vector3(-0.26, 0.0, 0.966),
	"left": Vector3(0.56, 0.92, 0.12),
	"foot.L": Vector3(0.0, 0, 0.3),
	"foot.R": Vector3(-0.07, 0, -0.18),
}
## A corda na bochecha, o corpo aberto e tombado para trás, longe do alvo. Tombado (z), a linha
## da flecha sobe: a mão do arco desce o mesmo tanto.
const DRAWN: Dictionary = {
	"hips": Vector3(-2, -52, 6),
	"chest": Vector3(-6, -36, 6),
	"hips_at": Vector3(0, -0.16, -0.11),
	"hand": Vector3(-0.1, 0.96, 0.1),
	"left": Vector3(0.6, 0.85, 0.12),
}
## O fim da puxada: treme mais um dedo para trás.
const FULL: Dictionary = {
	"hips_at": Vector3(0, -0.18, -0.15),
	"hand": Vector3(-0.17, 0.97, 0.08),
	"chest": Vector3(-8, -40, 7),
}
## O solavanco de soltar: a mão da corda voa atrás e o peso cai à frente (ref: bow 0:03/0:13).
const LOOSED: Dictionary = {
	"hips": Vector3(4, -44, -8),
	"chest": Vector3(4, -54, -10),
	"hand": Vector3(-0.38, 1.0, -0.04),
	"left": Vector3(0.62, 1.0, 0.14),
	"hips_at": Vector3(0, -0.08, 0.1),
}
## O arco tomba na mão, a da corda desce aberta ao lado do corpo e o corpo assenta.
const SPENT: Dictionary = {
	"chest": Vector3(6, -34, -4),
	"hand": Vector3(-0.42, 0.76, 0.07),
	"left": Vector3(0.52, 0.72, 0.29),
	"hips_at": Vector3(0, -0.1, 0.05),
}

## De joelho quase no chão e tombado, para soltar três de uma vez.
const LOW_DRAWN: Dictionary = {
	"hips": Vector3(-2, -50, 8),
	"chest": Vector3(-8, -34, 8),
	"hips_at": Vector3(0, -0.25, -0.12),
	"hand": Vector3(-0.1, 0.97, 0.1),
	"left": Vector3(0.6, 0.78, 0.12),
}
## No ar, já de lado, puxando (salto atlético, ref: bow-fighting-example 0:01/0:14).
const AIRBORNE: Dictionary = {
	"hips": Vector3(-12, -48, 16),
	"chest": Vector3(-6, -30, 8),
	"@head": Vector3(0, 0, 0),
	"root_at": Vector3(0, 0.42, 0),
	"hips_at": Vector3(0, -0.02, -0.06),
	"hand": Vector3(0.26, 0.9, 0.16),
	"blade": Vector3(0.966, 0.0, 0.26),
	"plane": Vector3(-0.26, 0.0, 0.966),
	"left": Vector3(0.58, 0.8, 0.12),
	"foot.L": Vector3(0.0, 0.14, 0.36),
	"foot.R": Vector3(-0.08, 0.34, 0.1),
}
const LANDED: Dictionary = {
	"hips": Vector3(2, -48, 0),
	"chest": Vector3(-2, -34, 4),
	"root_at": Vector3.ZERO,
	"hips_at": Vector3(0, -0.27, -0.08),
	"hand": Vector3(-0.1, 0.95, 0.1),
	"left": Vector3(0.6, 0.9, 0.12),
	"foot.L": Vector3(0.0, 0, 0.32),
	"foot.R": Vector3(-0.08, 0, -0.22),
}

const GOBLIN: Dictionary = {
	# Um passo à frente, a flecha da aljava à corda, e solta com o corpo inteiro.
	&"bow_shot":
	{
		"loose_wrist": DRAW_WRIST,
		"seconds": 1.15,
		"keys":
		[
			[0.0, "ease", READY],
			[0.13, "out", REACH],
			[0.27, "ease", GRAB],
			[0.41, "out", DRAWN],
			[0.5, "line", FULL],
			[0.56, "out", LOOSED],
			[0.74, "ease", SPENT],
			[1.15, "ease", READY],
		],
	},
	# A segunda sai agachada, do quadril, com o arco deitado, e ele salta em pé ao soltar.
	&"bow_snap":
	{
		"loose_wrist": DRAW_WRIST,
		"seconds": 1.15,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.18,
				"out",
				{
					"hips": Vector3(16, 8, 0),
					"chest": Vector3(18, 14, 0),
					"@head": Vector3(4, 0, 0),
					"hips_at": Vector3(0, -0.24, 0.02),
					"hand": Vector3(-0.34, 0.56, 0.06),
					"left": Vector3(0.44, 0.56, 0.34),
					"foot.R": Vector3(-0.1, 0.08, 0.12),
				}
			],
			[
				0.32,
				"ease",
				{
					"hips": Vector3(6, -44, -6),
					"chest": Vector3(6, -28, -4),
					"hips_at": Vector3(0, -0.25, 0.08),
					"hand": Vector3(0.26, 0.82, 0.18),
					"blade": Vector3(0.966, 0.0, 0.26),
					"plane": Vector3(-0.26, 0.0, 0.966),
					"left": Vector3(0.56, 0.88, 0.14),
					"foot.L": Vector3(0.02, 0, 0.3),
					"foot.R": Vector3(-0.12, 0, -0.08),
				}
			],
			[
				0.44,
				"out",
				{
					"hand": Vector3(-0.08, 0.86, 0.12),
					"chest": Vector3(4, -36, 2),
					"left": Vector3(0.6, 0.86, 0.14),
				}
			],
			[0.5, "line", {"hand": Vector3(-0.13, 0.87, 0.1)}],
			[
				0.57,
				"out",
				{
					"hips": Vector3(-4, -36, 0),
					"chest": Vector3(-6, -52, 4),
					"hips_at": Vector3(0, 0.01, -0.02),
					"hand": Vector3(-0.36, 0.98, 0.04),
					"left": Vector3(0.6, 1.0, 0.16),
				}
			],
			[0.76, "ease", SPENT],
			[1.15, "ease", READY],
		],
	},
	# Deitado o arco, três flechas de uma vez: de joelho e arqueado, demora mais, e o coice o
	# levanta.
	&"bow_fan":
	{
		"loose_wrist": DRAW_WRIST,
		"seconds": 1.5,
		"keys":
		[
			[0.0, "ease", READY],
			[0.2, "out", REACH],
			[
				0.42,
				"ease",
				{
					"hips": Vector3(6, -46, -4),
					"chest": Vector3(8, -28, -6),
					"hips_at": Vector3(0, -0.27, 0.04),
					"hand": Vector3(0.26, 0.88, 0.16),
					"blade": Vector3(0.966, 0.0, 0.26),
					"plane": Vector3(-0.26, 0.0, 0.966),
					"left": Vector3(0.56, 0.92, 0.12),
					"foot.L": Vector3(0.0, 0, 0.32),
					"foot.R": Vector3(-0.08, 0, -0.24),
				}
			],
			[0.62, "out", LOW_DRAWN],
			[
				0.72,
				"line",
				{"hand": Vector3(-0.18, 0.98, 0.08), "hips_at": Vector3(0, -0.27, -0.16)}
			],
			[
				0.8,
				"out",
				{
					"hips": Vector3(-6, -48, 10),
					"chest": Vector3(-10, -52, 12),
					"hips_at": Vector3(0, -0.08, -0.17),
					"hand": Vector3(-0.34, 1.08, 0.02),
					"left": Vector3(0.6, 1.08, 0.18),
				}
			],
			[1.05, "ease", SPENT],
			[1.5, "ease", READY],
		],
	},
	# Salta para trás já de lado, puxa no ar, cai agachado e solta.
	&"hop_shot":
	{
		"loose_wrist": DRAW_WRIST,
		"seconds": 1.2,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.12,
				"out",
				{
					"hips": Vector3(22, -16, 0),
					"chest": Vector3(14, -10, 0),
					"hips_at": Vector3(0, -0.26, 0.06),
					"root_at": Vector3.ZERO,
					"hand": Vector3(-0.42, 0.62, -0.14),
					"left": Vector3(0.44, 0.6, 0.1),
				}
			],
			[0.25, "out", AIRBORNE],
			[0.36, "ease", {"hand": Vector3(0.0, 0.93, 0.12), "root_at": Vector3(0, 0.28, 0)}],
			[0.46, "in", LANDED],
			[
				0.6,
				"line",
				{"hand": Vector3(-0.17, 0.96, 0.08), "hips_at": Vector3(0, -0.23, -0.12)}
			],
			[0.67, "out", LOOSED],
			[0.84, "ease", SPENT],
			[1.2, "ease", READY],
		],
	},
	# Acuado, crava a flecha como faca.
	&"arrow_stab":
	{
		"jaw": [Vector2(0.2, 0), Vector2(0.36, 25), Vector2(0.6, 9), Vector2(1.0, 0)],
		"seconds": 1.1,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.24,
				"out",
				{
					"hips": Vector3(6, -34, 0),
					"chest": Vector3(4, -40, 0),
					"hips_at": Vector3(-0.02, -0.1, -0.1),
					"hand": Vector3(-0.42, 0.9, -0.08),
					"left": Vector3(0.34, 0.66, 0.3),
				}
			],
			[
				0.38,
				"in",
				{
					"hips": Vector3(16, 16, 0),
					"chest": Vector3(18, 34, 0),
					"@head": Vector3(0, 0, 0),
					"hips_at": Vector3(0, -0.12, 0.18),
					"hand": Vector3(-0.14, 0.7, 0.56),
					"left": Vector3(0.46, 0.6, -0.02),
					"foot.R": Vector3(-0.03, 0, 0.28),
				}
			],
			[0.52, "out", {"chest": Vector3(20, 38, 0)}],
			[1.1, "ease", READY],
		],
	},
	# Varre com o arco, da direita para a esquerda.
	&"bow_whack":
	{
		"jaw": [Vector2(0.25, 0), Vector2(0.43, 25), Vector2(0.7, 9), Vector2(1.1, 0)],
		"seconds": 1.2,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.28,
				"out",
				{
					"hips": Vector3(4, -40, 0),
					"chest": Vector3(6, -46, 0),
					"hips_at": Vector3(-0.03, -0.08, -0.06),
					"left": Vector3(0.05, 0.86, 0.36),
				}
			],
			[
				0.44,
				"in",
				{
					"hips": Vector3(8, 24, 0),
					"chest": Vector3(12, 40, 0),
					"hips_at": Vector3(0.02, -0.1, 0.14),
					"left": Vector3(0.5, 0.72, 0.3),
					"hand": Vector3(-0.44, 0.66, -0.06),
					"foot.L": Vector3(0.05, 0, 0.26),
				}
			],
			[0.58, "out", {"chest": Vector3(12, 58, 0), "left": Vector3(0.6, 0.66, 0.1)}],
			[1.2, "ease", READY],
		],
	},
}
