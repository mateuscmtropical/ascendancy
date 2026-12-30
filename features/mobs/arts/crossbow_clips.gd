class_name CrossbowClips
extends RefCounted
## Os tiros da armadura da besta em poses (HeroPose): encosta a coronha no ombro, leva o coice no
## corpo inteiro e puxa a corda de novo. O peito vira junto com o quadril e "blade" é contado dele:
## com o peito virado para a direita, a arma que aponta para a frente aponta para a esquerda dele.
## Tempos e poses do Claude.

## De lado, a coronha no ombro.
const AIMED: Dictionary = {
	"hips": Vector3(-2, -26, 0),
	"chest": Vector3(2, -20, 0),
	"@head": Vector3(6, -4, 0),
	"hips_at": Vector3(0, -0.07, -0.05),
	"hand": Vector3(-0.1, 1.38, 0.2),
	"blade": Vector3(0.72, 0.0, 0.69),
	"top": Vector3.UP,
	"free": 0.0,
	"on_shaft": 0.2,
	"left": Vector3(0.05, 1.32, 0.4),
}
## O coice: a ponta sobe e o ombro vai firme para trás (ref: bow-fighting-example).
const KICKED: Dictionary = {
	"hips": Vector3(-14, -32, 0),
	"chest": Vector3(-22, -32, 0),
	"hips_at": Vector3(0, -0.02, -0.19),
	"hand": Vector3(-0.17, 1.5, 0.03),
	"blade": Vector3(0.68, 0.3, 0.6),
}
## A besta baixa, na barriga, para armar de novo.
const LOWERED: Dictionary = {
	"hips": Vector3(6, -10, 0),
	"chest": Vector3(14, -8, 0),
	"@head": Vector3(22, 0, 0),
	"hips_at": Vector3(0, -0.06, -0.03),
	"hand": Vector3(-0.2, 1.12, 0.22),
	"blade": Vector3(0.34, -0.45, 0.82),
	"on_shaft": 0.32,
}
const COCKED: Dictionary = {
	"chest": Vector3(4, -30, 0),
	"hand": Vector3(-0.2, 1.16, 0.2),
	"on_shaft": 0.02,
}
const GUARD: Dictionary = {}

const CLIPS: Dictionary = {
	# Encaixa no ombro, segura um instante e leva o coice; arma a corda na volta.
	&"bolt_shot":
	{
		"seconds": 1.05,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.16,
				"out",
				{
					"hips": Vector3(6, -34, 0),
					"chest": Vector3(14, -28, 5),
					"hips_at": Vector3(-0.02, -0.13, -0.08),
					"hand": Vector3(-0.18, 1.2, 0.14),
					"blade": Vector3(0.62, -0.5, 0.6),
					"on_shaft": 0.2,
				}
			],
			[0.29, "out", AIMED],
			[0.4, "ease", {"hips_at": Vector3(0, -0.09, -0.07)}],
			[0.46, "out", KICKED],
			[0.64, "ease", LOWERED],
			[0.78, "in", COCKED],
			[1.05, "ease", "guard"],
		],
	},
	# Um passo à frente, girando para o outro lado, e dispara da cintura com uma mão só.
	&"hip_shot":
	{
		"seconds": 0.85,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.12,
				"out",
				{
					"hips": Vector3(4, -18, 0),
					"chest": Vector3(12, -22, 0),
					"hips_at": Vector3(0, -0.12, -0.04),
					"hand": Vector3(-0.24, 1.08, 0.1),
					"blade": Vector3(0.5, -0.4, 0.77),
					"top": Vector3.UP,
					"free": 0.4,
					"on_shaft": 0.2,
					"left": Vector3(0.2, 1.1, 0.35),
					"foot_r": Vector3(0.02, 0.1, 0.3),
				}
			],
			[
				0.25,
				"out",
				{
					"hips": Vector3(8, 24, 0),
					"chest": Vector3(10, 30, 0),
					"@head": Vector3(8, 0, 0),
					"hips_at": Vector3(0, -0.17, 0.12),
					"hand": Vector3(-0.36, 1.1, 0.14),
					"blade": Vector3(-0.78, 0.0, 0.62),
					"free": 1.0,
					"left": Vector3(0.44, 1.12, -0.2),
					"foot_r": Vector3(0.02, 0.0, 0.62),
				}
			],
			[
				0.33,
				"out",
				{
					"hips": Vector3(-2, 14, 0),
					"chest": Vector3(-10, 14, 0),
					"hips_at": Vector3(0, -0.12, 0.05),
					"hand": Vector3(-0.42, 1.26, -0.06),
					"blade": Vector3(-0.5, 0.62, 0.55),
					"left": Vector3(0.5, 1.2, -0.1),
				}
			],
			[0.55, "ease", {"blade": Vector3(-0.2, 0.0, 0.97), "hand": Vector3(-0.3, 1.16, 0.16)}],
			[0.85, "ease", "guard"],
		],
	},
	# Um joelho quase no chão, a besta deitada: três virotes, e o coice empurra o corpo.
	&"fan_shot":
	{
		"seconds": 1.6,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.24,
				"out",
				{
					"hips": Vector3(10, 16, 0),
					"chest": Vector3(20, 22, 0),
					"@head": Vector3(10, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.02),
					"hand": Vector3(-0.22, 1.12, 0.22),
					"blade": Vector3(-0.3, -0.55, 0.78),
					"top": Vector3.UP,
					"on_shaft": 0.24,
				}
			],
			[
				0.48,
				"out",
				{
					"hips": Vector3(6, -32, 0),
					"chest": Vector3(6, -28, 14),
					"@head": Vector3(6, 0, 10),
					"hips_at": Vector3(0, -0.36, -0.06),
					"hand": Vector3(-0.12, 1.36, 0.2),
					"blade": Vector3(0.86, 0.0, 0.5),
					"top": Vector3(-0.4, 0.4, 0.7),
					"foot_l": Vector3(0.02, 0, 0.26),
					"foot_r": Vector3(-0.04, 0, -0.18),
				}
			],
			[0.65, "ease", {"hips_at": Vector3(0, -0.39, -0.09)}],
			[
				0.73,
				"out",
				{
					"hips": Vector3(-14, -34, 0),
					"chest": Vector3(-24, -30, 6),
					"hips_at": Vector3(0, -0.2, -0.3),
					"hand": Vector3(-0.2, 1.48, 0.02),
					"blade": Vector3(0.6, 0.66, 0.44),
					"free": 1.0,
					"left": Vector3(0.52, 1.5, 0.1),
				}
			],
			[
				1.0,
				"ease",
				{
					"hips": Vector3(8, -14, 0),
					"chest": Vector3(18, -10, 0),
					"@head": Vector3(22, 0, 0),
					"hips_at": Vector3(0, -0.14, -0.1),
					"hand": Vector3(-0.2, 1.12, 0.22),
					"blade": Vector3(0.34, -0.45, 0.82),
					"top": Vector3.UP,
					"free": 0.0,
					"on_shaft": 0.32,
				}
			],
			[1.18, "in", COCKED],
			[1.6, "ease", "guard"],
		],
	},
	# Salta para trás já mirando e dispara no pouso, derrapando.
	&"leap_shot":
	{
		"seconds": 1.0,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.07,
				"out",
				{
					"hips": Vector3(16, -14, 0),
					"chest": Vector3(16, -14, 0),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.24, 0.04),
					"root_at": Vector3.ZERO,
					"hand": Vector3(-0.18, 1.2, 0.2),
					"blade": Vector3(0.45, -0.3, 0.84),
					"top": Vector3.UP,
					"on_shaft": 0.2,
					"foot_l": Vector3.ZERO,
					"foot_r": Vector3.ZERO,
				}
			],
			[
				0.2,
				"out",
				{
					"hips": Vector3(-20, -30, 0),
					"chest": Vector3(-8, -22, 0),
					"hips_at": Vector3(0, -0.04, -0.08),
					"root_at": Vector3(0, 0.42, 0),
					"hand": Vector3(-0.1, 1.38, 0.2),
					"blade": Vector3(0.74, 0.0, 0.67),
					"foot_l": Vector3(0.0, 0.16, 0.34),
					"foot_r": Vector3(0.0, 0.32, 0.12),
				}
			],
			[
				0.34,
				"in",
				{
					"hips": Vector3(8, -30, 0),
					"chest": Vector3(6, -20, 0),
					"hips_at": Vector3(0, -0.3, -0.12),
					"root_at": Vector3.ZERO,
					"foot_l": Vector3(0.0, 0.0, 0.36),
					"foot_r": Vector3(-0.04, 0.0, -0.2),
				}
			],
			[0.45, "ease", {"hips_at": Vector3(0, -0.26, -0.12)}],
			[0.52, "out", KICKED],
			[0.7, "ease", LOWERED],
			[0.8, "in", COCKED],
			[1.0, "ease", "guard"],
		],
	},
}
