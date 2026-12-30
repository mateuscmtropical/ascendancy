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
## De lado, a mão da corda já no arco.
const GRAB: Dictionary = {
	"hips": Vector3(2, -46, 0),
	"chest": Vector3(0, -28, 0),
	"@head": Vector3(0, 0, 0),
	"hips_at": Vector3(0, -0.06, -0.02),
	"hand": Vector3(0.26, 0.88, 0.16),
	"blade": Vector3(0.966, 0.0, 0.26),
	"plane": Vector3(-0.26, 0.0, 0.966),
	"left": Vector3(0.56, 0.9, 0.12),
	"foot.L": Vector3(0.0, 0, 0.16),
	"foot.R": Vector3(-0.06, 0, -0.12),
}
## A corda na bochecha, o corpo aberto e o peso atrás.
const DRAWN: Dictionary = {
	"hips": Vector3(-4, -48, 0),
	"chest": Vector3(-8, -32, 0),
	"hips_at": Vector3(0, -0.07, -0.06),
	"hand": Vector3(-0.1, 0.94, 0.1),
	"left": Vector3(0.6, 0.94, 0.12),
}
## O solavanco de soltar: a mão da corda voa para trás.
const LOOSED: Dictionary = {
	"chest": Vector3(-2, -40, 0),
	"hand": Vector3(-0.34, 0.92, -0.06),
	"left": Vector3(0.6, 0.88, 0.14),
	"hips_at": Vector3(0, -0.06, -0.02),
}

## Agachado e tombado, para soltar três de uma vez.
const LOW_DRAWN: Dictionary = {
	"hips": Vector3(-4, -48, 0),
	"chest": Vector3(-14, -34, 10),
	"hips_at": Vector3(0, -0.16, -0.08),
	"hand": Vector3(-0.1, 0.94, 0.1),
	"left": Vector3(0.6, 0.94, 0.12),
}
## No ar, a mão já na corda.
const AIRBORNE: Dictionary = {
	"hips": Vector3(2, -46, 0),
	"chest": Vector3(0, -28, 0),
	"hips_at": Vector3(0, 0.02, -0.08),
	"hand": Vector3(0.26, 0.88, 0.16),
	"blade": Vector3(0.966, 0.0, 0.26),
	"plane": Vector3(-0.26, 0.0, 0.966),
	"left": Vector3(0.56, 0.9, 0.12),
	"foot.L": Vector3(0.0, 0.2, 0.24),
	"foot.R": Vector3(-0.06, 0.12, 0.06),
}
const LANDED: Dictionary = {
	"hips": Vector3(-4, -48, 0),
	"chest": Vector3(-8, -32, 0),
	"hips_at": Vector3(0, -0.13, -0.08),
	"hand": Vector3(-0.1, 0.94, 0.1),
	"left": Vector3(0.6, 0.94, 0.12),
	"foot.L": Vector3(0.0, 0, 0.2),
	"foot.R": Vector3(-0.06, 0, -0.16),
}

const GOBLIN: Dictionary = {
	&"bow_shot":
	{
		"seconds": 1.15,
		"keys":
		[
			[0.0, "ease", READY],
			[0.2, "out", GRAB],
			[0.4, "ease", DRAWN],
			[0.5, "ease", {"hand": Vector3(-0.13, 0.94, 0.09)}],
			[0.57, "out", LOOSED],
			[0.72, "ease", {"left": Vector3(0.58, 0.82, 0.16)}],
			[1.15, "ease", READY],
		],
	},
	# Deitado o arco, três flechas de uma vez: baixo e arqueado, demora mais.
	&"bow_fan":
	{
		"seconds": 1.5,
		"keys":
		[
			[0.0, "ease", READY],
			[0.3, "out", GRAB],
			[0.6, "ease", LOW_DRAWN],
			[0.72, "ease", {"hand": Vector3(-0.15, 0.94, 0.08)}],
			[0.8, "out", LOOSED],
			[1.5, "ease", READY],
		],
	},
	# Pula para trás já puxando e solta na queda.
	&"hop_shot":
	{
		"seconds": 1.2,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.14,
				"out",
				{
					"hips": Vector3(14, -30, 0),
					"hips_at": Vector3(0, -0.18, 0.04),
					"hand": Vector3(-0.1, 0.7, 0.3),
				}
			],
			[0.32, "ease", AIRBORNE],
			[0.5, "ease", LANDED],
			[0.6, "ease", {"hand": Vector3(-0.13, 0.94, 0.09)}],
			[0.67, "out", LOOSED],
			[1.2, "ease", READY],
		],
	},
	# Acuado, crava a flecha como faca.
	&"arrow_stab":
	{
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
