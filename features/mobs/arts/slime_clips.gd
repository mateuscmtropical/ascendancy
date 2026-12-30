class_name SlimeClips
extends RefCounted
## O corpo do slime grande em poses (PoseClips), que não é o do pequeno: ele não pula. Anda pesado,
## o peso caindo num pé de cada vez e a barriga atrás dele; com pressa, finca os braços de lodo no
## chão à frente e se puxa por eles. Os golpes são dele também: derrete e escorrega em poça, arranca
## um naco da barriga e joga, moinho de braços. O Mire é da família e anda igual. Assados por
## tools_src/bake_creature_arts.gd. Tempos e poses do Claude.

## Do passo (Walk, e Guard_Walk rodeando) e da corrida (Run): segundos da volta, a parte dela com o
## pé (ou a mão) no chão, e quanto o corpo anda nela (m/s no tamanho do modelo, CreatureStride).
const WALK_SECONDS: float = 1.1
const WALK_DUTY: float = 0.6
const WALK_SPEED: float = 0.42
const RUN_SECONDS: float = 0.84
const RUN_DUTY: float = 0.5
const RUN_FOOT_DUTY: float = 0.36
const RUN_SPEED: float = 1.25
const IDLE_SECONDS: float = 3.6
## Poses por volta de passo.
const SAMPLES: int = 16
const GAITS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Guard_Walk"]

## The casting hand follows an arc in model space. A chest-relative target
## dives through the floor when the whole trunk folds over the planted foot.
const THROW_GUARD: Dictionary = {
	"swell": Vector3(1.04, 0.96, 1.04),
	"hips": Vector3(6, 0, 0),
	"hips_at": Vector3(0, -0.03, 0),
	"chest": Vector3(6, 0, 0),
	"head": Vector3.ZERO,
	"@hand.L": Vector3(0.4, 0.37, 0.09),
	"@hand.R": Vector3(-0.4, 0.37, 0.09),
	"foot.L": Vector3(0.03, 0, 0.03),
	"foot.R": Vector3(-0.03, 0, -0.02),
}

const BLOWS: Dictionary[StringName, Dictionary] = {
	# O braço abre lá atrás e varre a frente inteira, esticando (ref: Swamp Monster 0:44).
	&"wide_slap":
	{
		"seconds": 1.3,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			[
				0.3,
				"out",
				{
					"swell": Vector3(1.08, 0.92, 1.08),
					"hips": Vector3(4, -32, 0),
					"hips_at": Vector3(-0.07, -0.07, -0.05),
					"chest": Vector3(-6, -48, -6),
					"head": Vector3(0, 44, 0),
					"hand.R": Vector3(-1.08, 0.84, -0.38),
					"hand.L": Vector3(0.42, 0.56, 0.28),
				}
			],
			[
				0.42,
				"in",
				{
					"hips": Vector3(10, 4, 0),
					"chest": Vector3(10, -4, -6),
					"head": Vector3(-6, 6, 0),
					"hand.R": Vector3(-1.12, 0.66, 0.66),
				}
			],
			[
				0.5,
				"line",
				{
					"swell": Vector3(0.92, 1.04, 1.16),
					"hips": Vector3(10, 26, 0),
					"hips_at": Vector3(0.05, -0.09, 0.08),
					"chest": Vector3(12, 38, 6),
					"head": Vector3(-8, -26, 0),
					"hand.R": Vector3(-0.18, 0.6, 1.22),
				}
			],
			[
				0.68,
				"out",
				{
					"hips": Vector3(8, 38, 0),
					"chest": Vector3(10, 56, 8),
					"head": Vector3(-4, -48, 0),
					"hand.R": Vector3(0.36, 0.54, 0.78),
					"hand.L": Vector3(0.56, 0.44, -0.24),
				}
			],
			[1.3, "ease", MireClips.READY],
		],
	},
	# Os dois punhos juntos no alto e o corpo inteiro em cima deles (ref: Swamp Monster 0:41).
	&"double_fist":
	{
		"seconds": 1.9,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			[
				0.4,
				"out",
				{
					"swell": Vector3(0.86, 1.22, 0.86),
					"hips": Vector3(-12, 0, 0),
					"hips_at": Vector3(0, 0.05, -0.06),
					"chest": Vector3(-18, 0, 0),
					"head": Vector3(-12, 0, 0),
					"hand.L": Vector3(0.18, 1.22, -0.06),
					"hand.R": Vector3(-0.18, 1.22, -0.06),
				}
			],
			[
				0.62,
				"ease",
				{
					"swell": Vector3(0.82, 1.28, 0.82),
					"chest": Vector3(-24, 0, 0),
					"hand.L": Vector3(0.14, 1.32, -0.18),
					"hand.R": Vector3(-0.14, 1.32, -0.18)
				}
			],
			[
				0.8,
				"in",
				{
					"swell": Vector3(1.24, 0.74, 1.24),
					"hips": Vector3(24, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.12),
					"chest": Vector3(30, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hand.L": Vector3(0.12, 0.72, 0.92),
					"hand.R": Vector3(-0.12, 0.72, 0.92),
				}
			],
			[0.96, "out", {"swell": Vector3(1.3, 0.7, 1.28), "hips_at": Vector3(0, -0.15, 0.1)}],
			[1.25, "ease", {"swell": Vector3(1.1, 0.88, 1.1)}],
			[1.9, "ease", MireClips.READY],
		],
	},
	# Moinho: um braço, o outro, o primeiro, os dois, sempre andando para cima dele.
	&"windmill":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			[
				0.34,
				"out",
				{
					"hips": Vector3(0, -14, 0),
					"chest": Vector3(-8, -20, 6),
					"head": Vector3(-6, 20, 0),
					"hand.R": Vector3(-0.34, 1.12, -0.12),
					"hand.L": Vector3(0.44, 0.46, 0.2),
				}
			],
			[
				0.5,
				"in",
				{
					"hips": Vector3(14, 12, 0),
					"hips_at": Vector3(0.03, -0.07, 0.06),
					"chest": Vector3(22, 16, -4),
					"head": Vector3(-24, -16, 0),
					"hand.R": Vector3(-0.12, 0.5, 0.86),
					"hand.L": Vector3(0.36, 1.0, -0.1),
					"foot.R": Vector3(-0.03, 0, 0.14),
				}
			],
			[0.68, "out", {"chest": Vector3(-6, 22, -6), "hand.L": Vector3(0.32, 1.14, -0.14)}],
			[
				0.84,
				"in",
				{
					"hips": Vector3(14, -12, 0),
					"hips_at": Vector3(-0.03, -0.07, 0.06),
					"chest": Vector3(22, -16, 4),
					"head": Vector3(-24, 16, 0),
					"hand.L": Vector3(0.12, 0.5, 0.86),
					"hand.R": Vector3(-0.36, 1.0, -0.1),
					"foot.L": Vector3(0.03, 0, 0.14),
					"foot.R": Vector3(-0.03, 0, -0.04),
				}
			],
			[1.02, "out", {"chest": Vector3(-6, -22, 6), "hand.R": Vector3(-0.32, 1.14, -0.14)}],
			[
				1.18,
				"in",
				{
					"hips": Vector3(14, 12, 0),
					"hips_at": Vector3(0.03, -0.07, 0.06),
					"chest": Vector3(22, 16, -4),
					"head": Vector3(-24, -16, 0),
					"hand.R": Vector3(-0.12, 0.5, 0.86),
					"hand.L": Vector3(0.36, 1.0, -0.1),
					"foot.R": Vector3(-0.03, 0, 0.14),
					"foot.L": Vector3(0.03, 0, -0.04),
				}
			],
			# Os dois no alto, esperando um nada, e o corpo inteiro cai com eles.
			[
				1.5,
				"out",
				{
					"swell": Vector3(0.9, 1.16, 0.9),
					"hips": Vector3(-8, 0, 0),
					"hips_at": Vector3(0, 0.02, -0.04),
					"chest": Vector3(-18, 0, 0),
					"head": Vector3(-10, 0, 0),
					"hand.L": Vector3(0.16, 1.22, -0.14),
					"hand.R": Vector3(-0.16, 1.22, -0.14),
				}
			],
			[
				1.72,
				"in",
				{
					"swell": Vector3(1.16, 0.82, 1.2),
					"hips": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.12),
					"chest": Vector3(26, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hand.L": Vector3(0.12, 0.72, 0.88),
					"hand.R": Vector3(-0.12, 0.72, 0.88),
				}
			],
			[1.9, "out", {"swell": Vector3(1.2, 0.78, 1.22)}],
			[2.6, "ease", MireClips.READY],
		],
	},
	# Derrete em poça, escorrega pelo chão e sobe de uma vez com os dois braços.
	&"puddle_rush":
	{
		"seconds": 2.3,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			[
				0.36,
				"in",
				{
					"swell": Vector3(1.55, 0.3, 1.7),
					"hips": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.14, 0),
					"chest": Vector3(8, 0, 0),
					"head": Vector3(4, 0, 0),
					"hand.L": Vector3(0.36, 0.4, 0.14),
					"hand.R": Vector3(-0.36, 0.4, 0.14),
					"foot.L": Vector3(0.08, 0, 0.06),
					"foot.R": Vector3(-0.08, 0, 0.04),
				}
			],
			[0.5, "out", {"swell": Vector3(1.75, 0.15, 2.3)}],
			[0.75, "line", {"swell": Vector3(1.45, 0.19, 3.0)}],
			[1.02, "ease", {"swell": Vector3(1.75, 0.15, 2.4)}],
			[
				1.2,
				"in",
				{
					"swell": Vector3(0.8, 1.34, 0.8),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"chest": Vector3(-12, 0, 0),
					"head": Vector3(-18, 0, 0),
					"hand.L": Vector3(0.18, 1.1, 0.4),
					"hand.R": Vector3(-0.18, 1.1, 0.4),
					"foot.L": Vector3(0.03, 0, 0.03),
					"foot.R": Vector3(-0.03, 0, -0.02),
				}
			],
			[1.36, "out", {"swell": Vector3(0.9, 1.18, 0.9), "hand.L": Vector3(0.4, 1.12, 0.1)}],
			[1.62, "ease", {"swell": Vector3(1.16, 0.84, 1.16), "hand.R": Vector3(-0.5, 0.6, 0.1)}],
			[2.3, "ease", MireClips.READY],
		],
	},
	# Enfia a mão na barriga, arranca um naco e joga por cima, com o braço esticando atrás dele.
	&"glob_throw":
	{
		"seconds": 1.7,
		"keys":
		[
			[0.0, "ease", THROW_GUARD],
			[
				0.26,
				"out",
				{
					"swell": Vector3(1.14, 0.86, 1.14),
					"hips": Vector3(10, 10, 0),
					"hips_at": Vector3(0, -0.1, 0.0),
					"chest": Vector3(24, 18, 0),
					"head": Vector3(20, 0, 0),
					"@hand.R": Vector3(-0.04, 0.48, 0.25),
					"@hand.L": Vector3(0.54, 0.62, 0.1),
				}
			],
			[0.38, "ease", {"swell": Vector3(1.2, 0.84, 1.16), "chest": Vector3(28, 22, 0)}],
			[
				0.64,
				"out",
				{
					"swell": Vector3(0.88, 1.16, 0.88),
					"hips": Vector3(-8, -26, 0),
					"hips_at": Vector3(-0.03, 0.0, -0.12),
					"chest": Vector3(-20, -44, 8),
					"head": Vector3(-4, 56, 0),
					"@hand.R": Vector3(-0.53, 1.07, -0.36),
					"@hand.L": Vector3(0.23, 0.75, 0.61),
					"foot.L": Vector3(0.03, 0.06, 0.14),
				}
			],
			[
				0.78,
				"line",
				{"@hand.R": Vector3(-0.48, 1.01, -0.65), "chest": Vector3(-24, -48, 10)}
			],
			[0.85, "in", {"@hand.R": Vector3(-0.37, 1.23, 0.02), "chest": Vector3(-8, -8, 4)}],
			[
				0.92,
				"line",
				{
					"swell": Vector3(0.96, 0.98, 1.16),
					"hips": Vector3(16, 18, 0),
					"hips_at": Vector3(0, -0.1, 0.2),
					"chest": Vector3(24, 34, 0),
					"head": Vector3(-18, -34, 0),
					"@hand.R": Vector3(-0.09, 0.85, 0.96),
					"@hand.L": Vector3(0.49, 0.52, -0.23),
					"foot.L": Vector3(0.03, 0, 0.3),
				}
			],
			[
				1.06,
				"out",
				{
					"swell": Vector3(1.12, 0.84, 1.14),
					"@hand.R": Vector3(0.32, 0.36, 0.75),
					"chest": Vector3(34, 46, 0),
				}
			],
			# O lodo balança até parar.
			[
				1.22,
				"ease",
				{"swell": Vector3(0.97, 1.06, 0.97), "@hand.R": Vector3(0.11, 0.47, 0.6)}
			],
			[
				1.4,
				"ease",
				{
					"swell": Vector3(1.09, 0.91, 1.09),
					"chest": Vector3(14, 14, 0),
					"@hand.R": Vector3(-0.32, 0.33, 0.46),
					"@hand.L": Vector3(0.48, 0.42, 0.08)
				}
			],
			[1.7, "ease", THROW_GUARD],
		],
	},
}


## Os golpes e os passos, para o assador.
static func clips() -> Dictionary:
	var made: Dictionary = BLOWS.duplicate()

	made[&"Idle"] = _loop(IDLE_SECONDS, _idle)
	made[&"Walk"] = _loop(WALK_SECONDS, _walk)
	made[&"Run"] = _loop(RUN_SECONDS, _run)
	made[&"Guard_Walk"] = _loop(WALK_SECONDS, _stalk)

	return made


## Troca os passos que vieram no modelo (a corrida dele era pular de pés juntos) pelos daqui. A
## biblioteca do glb é uma só para todos: vale para o próximo também.
static func wear(player: AnimationPlayer, baked: AnimationLibrary) -> void:
	var library: AnimationLibrary = player.get_animation_library(&"")

	for gait in GAITS:
		if library.has_animation(gait) and library.get_animation(gait) == baked.get_animation(gait):
			continue

		if library.has_animation(gait):
			library.remove_animation(gait)

		library.add_animation(gait, baked.get_animation(gait))


static func _loop(seconds: float, pose: Callable) -> Dictionary:
	var keys: Array = []

	for index in SAMPLES + 1:
		var share: float = float(index) / SAMPLES

		keys.append([seconds * share, "line", pose.call(share)])

	return {"seconds": seconds, "loop": true, "keys": keys}


## Parado: o peso muda de perna devagar e o lodo escorre e volta.
static func _idle(share: float) -> Dictionary:
	var side: float = sin(share * TAU)
	var late: float = sin(share * TAU - 0.7)
	var sag: float = sin(share * TAU * 2.0) * 0.022

	return {
		"swell": Vector3(1.02 + sag, 0.98 - sag, 1.02 + sag),
		"hips": Vector3(5, 0, -3.0 * side),
		"hips_at": Vector3(0.03 * side, -0.03, 0),
		"chest": Vector3(9, 5.0 * late, -3.0 * late),
		"head": Vector3(-4, -9.0 * late, 4.0 * late),
		"hand.L": Vector3(0.42, 0.33 + 0.02 * late, 0.08 + 0.04 * late),
		"hand.R": Vector3(-0.42, 0.33 - 0.02 * late, 0.08 - 0.04 * late),
		"foot.L": Vector3(0.03, 0, 0.02),
		"foot.R": Vector3(-0.03, 0, -0.02),
	}


## Passo pesado: o corpo cai para o pé de apoio, afunda quando ele pisa, e os braços vêm atrasados.
static func _walk(share: float) -> Dictionary:
	var reach: float = WALK_SPEED * WALK_SECONDS * WALK_DUTY * 0.5
	var side: float = cos((share - WALK_DUTY * 0.5) * TAU)
	var late: float = cos((share - WALK_DUTY * 0.5) * TAU - 0.6)
	var fall: float = cos((share - 0.08) * TAU * 2.0)
	var swing: float = cos(share * TAU - 0.5)

	return {
		"swell": Vector3(1.03 + 0.04 * fall, 0.97 - 0.045 * fall, 1.02 + 0.03 * fall),
		"hips": Vector3(9, 9.0 * -cos(share * TAU), -6.0 * side),
		"hips_at": Vector3(0.055 * side, -0.05 - 0.015 * fall, 0),
		"chest": Vector3(12, 16.0 * swing, -8.0 * late),
		"head": Vector3(-14, -9.0 * swing, 9.0 * late),
		"hand.L": Vector3(0.44, 0.3, 0.08 - 0.2 * swing),
		"hand.R": Vector3(-0.44, 0.3, 0.08 + 0.2 * swing),
		"foot.L": _step(share, WALK_DUTY, reach, 0.07) + Vector3(0.02, 0, 0),
		"foot.R": _step(share + 0.5, WALK_DUTY, reach, 0.07) - Vector3(0.02, 0, 0),
	}


## Rodeando: baixo e largo, com os braços abertos e altos como emboscada (ref: Swamp Monster 0:03).
static func _stalk(share: float) -> Dictionary:
	var pose: Dictionary = _walk(share)
	var sway: float = sin(share * TAU)

	pose["hips_at"] += Vector3(0, -0.05, 0)
	pose["chest"] = Vector3(22, 10.0 * sway, -6.0 * sway)
	pose["head"] = Vector3(-26, -6.0 * sway, 5.0 * sway)
	pose["hand.L"] = Vector3(0.68, 0.74 + 0.08 * sway, 0.36)
	pose["hand.R"] = Vector3(-0.68, 0.74 - 0.08 * sway, 0.36)

	return pose


## Com pressa: finca um braço longo no chão, à frente, e se puxa por ele; depois o outro.
static func _run(share: float) -> Dictionary:
	var reach: float = RUN_SPEED * RUN_SECONDS * RUN_DUTY * 0.5
	var foot_reach: float = RUN_SPEED * RUN_SECONDS * RUN_FOOT_DUTY * 0.5
	var ahead: float = cos(share * TAU)
	var side: float = cos((share - RUN_DUTY * 0.5) * TAU)
	var pull: float = cos((share - 0.06) * TAU * 2.0)
	var center: Vector3 = Vector3(0.3, 0.05, 0.42)
	var left: Vector3 = _step(share, RUN_DUTY, reach, 0.42)
	var right: Vector3 = _step(share + 0.5, RUN_DUTY, reach, 0.42)

	return {
		"swell": Vector3(0.99 - 0.04 * pull, 0.98 - 0.05 * pull, 1.04 + 0.08 * pull),
		"hips": Vector3(30, -10.0 * ahead, -5.0 * side),
		"hips_at": Vector3(0.04 * side, -0.1 - 0.015 * pull, -0.06 + 0.03 * pull),
		"chest": Vector3(24, -18.0 * ahead, -9.0 * side),
		"head": Vector3(-46, 16.0 * ahead, 8.0 * side),
		"@hand.L": center + left + Vector3(left.y * 0.4, 0, 0),
		"@hand.R": center * Vector3(-1, 1, 1) + right - Vector3(right.y * 0.4, 0, 0),
		"foot.L": _step(share + 0.38, RUN_FOOT_DUTY, foot_reach, 0.1) + Vector3(0.04, 0, -0.04),
		"foot.R": _step(share + 0.88, RUN_FOOT_DUTY, foot_reach, 0.1) - Vector3(0.04, 0, 0.04),
	}


## Onde está o pé (ou a mão) neste ponto da volta: em duty dela no chão, indo para trás de reach a
## -reach com o corpo; no resto volta por cima, a até lift.
static func _step(share: float, duty: float, reach: float, lift: float) -> Vector3:
	var turn: float = fposmod(share, 1.0)
	var back: float

	if turn < duty:
		return Vector3(0, 0, lerpf(reach, -reach, turn / duty))

	back = (turn - duty) / (1.0 - duty)

	return Vector3(0, sin(back * PI) * lift, lerpf(-reach, reach, smoothstep(0.0, 1.0, back)))
