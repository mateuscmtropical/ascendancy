extends RefCounted
## Leap shared by ordinary wolves and Frostmane. The landing clock is
## relative to first contact so it also follows the run through the mist.

const READY: Dictionary = {
	"jaw": Vector3.ZERO,
	"tail_tip": Vector3.ZERO,
	"tail_end": Vector3.ZERO,
	"@forefoot.L": Vector3.ZERO,
	"@forefoot.R": Vector3.ZERO,
	"hips": Vector3(2, 0, 0),
	"chest": Vector3(4, 0, 0),
	"neck": Vector3(4, 0, 0),
	"head": Vector3(-4, 0, 0),
	"tail": Vector3(8, 0, 0),
	"hips_at": Vector3(0, -0.03, 0),
	"forefoot.L": Vector3(0.02, 0, 0.03),
	"forefoot.R": Vector3(-0.02, 0, 0.0),
	"hindfoot.L": Vector3(0.02, 0, 0),
	"hindfoot.R": Vector3(-0.02, 0, 0),
}
const CROUCH: Dictionary = {
	"hips": Vector3(7, 0, 0),
	"chest": Vector3(6, 0, 0),
	"neck": Vector3(-6, 0, 0),
	"head": Vector3(-8, 0, 0),
	"tail": Vector3(-5, 0, 0),
	"hips_at": Vector3(0, -0.2, -0.15),
	"forefoot.L": Vector3(0.05, 0, 0.05),
	"forefoot.R": Vector3(-0.05, 0, 0.05),
	"hindfoot.L": Vector3(0.05, 0, -0.03),
	"hindfoot.R": Vector3(-0.05, 0, -0.03),
}
const LAUNCHED: Dictionary = {
	"hips": Vector3(-34, 0, 0),
	"chest": Vector3(-14, 0, 0),
	"neck": Vector3(14, 0, 0),
	"head": Vector3(6, 0, 0),
	"tail": Vector3(36, 0, 0),
	"jaw": Vector3(34, 0, 0),
	"hips_at": Vector3(0, 0.06, 0.08),
	"forefoot.L": Vector3(0.05, 0.34, 0.26),
	"forefoot.R": Vector3(-0.05, 0.28, 0.32),
	"hindfoot.L": Vector3(0, 0.04, -0.26),
	"hindfoot.R": Vector3(0, 0.08, -0.22),
}
const STRETCHED: Dictionary = {
	"hips": Vector3(12, 0, 0),
	"chest": Vector3(10, 0, 0),
	"neck": Vector3(6, 0, 0),
	"tail": Vector3(24, 0, 0),
	"forefoot.L": Vector3(0.07, 0.08, 0.42),
	"forefoot.R": Vector3(-0.07, 0.05, 0.44),
	"hindfoot.L": Vector3(0, 0.2, -0.36),
	"hindfoot.R": Vector3(0, 0.16, -0.38),
}

## Depois de cair de um salto: o peso todo na frente freando largo (ref: Sif & Red Wolf).
const LANDED: Array = [
	[
		0.0,
		"in",
		{
			"jaw": Vector3.ZERO,
			"hips": Vector3(14, 0, 0),
			"chest": Vector3(10, 0, 0),
			"neck": Vector3(10, 0, 0),
			"hips_at": Vector3(0, -0.14, 0.08),
			"forefoot.L": Vector3(0.09, 0, 0.22),
			"forefoot.R": Vector3(-0.09, 0, 0.16),
			"hindfoot.L": Vector3(0.04, 0.06, 0.08),
			"hindfoot.R": Vector3(-0.04, 0.03, 0.14),
		}
	],
	[
		0.2,
		"out",
		{
			"hips": Vector3(10, 0, 0),
			"chest": Vector3(8, 0, 0),
			"neck": Vector3(12, 0, 0),
			"hips_at": Vector3(0, -0.22, 0.05),
			"hindfoot.L": Vector3(0.04, 0, 0.08),
			"hindfoot.R": Vector3(-0.04, 0, 0.12),
		}
	],
	# The forelegs catch the landing. Release the shoulders before shaking
	# the head, then step back under the chest one paw at a time.
	[
		0.37,
		"out",
		{
			"hips": Vector3(5, 0, 0),
			"chest": Vector3(3, 0, 0),
			"neck": Vector3(2, 6, 0),
			"head": Vector3(-7, 0, 0),
			"hips_at": Vector3(0, -0.09, 0.08),
			"tail": Vector3(13, -12, 0),
			"tail_tip": Vector3(10, -16, 0)
		}
	],
	[
		0.5,
		"ease",
		{
			"neck": Vector3(6, 21, 10),
			"head": Vector3(0, 9, 17),
			"hindfoot.R": Vector3(-0.03, 0.085, 0.06),
			"tail": Vector3(3, -24, 0)
		}
	],
	[0.61, "ease", {"hindfoot.R": READY["hindfoot.R"], "hips_at": Vector3(0, -0.12, 0.04)}],
	[
		0.71,
		"ease",
		{
			"neck": Vector3(7, -20, -10),
			"head": Vector3(0, -8, -16),
			"hindfoot.L": Vector3(0.03, 0.08, 0.04),
			"tail": Vector3(10, 21, 0),
			"tail_tip": Vector3(-4, 9, 0)
		}
	],
	[0.8, "ease", {"hindfoot.L": READY["hindfoot.L"], "hips_at": Vector3(0, -0.06, 0)}],
	[
		0.88,
		"ease",
		{
			"forefoot.R": Vector3(-0.04, 0.085, 0.07),
			"neck": Vector3(6, 5, 4),
			"head": Vector3(-5, 0, 5)
		}
	],
	[0.99, "ease", {"forefoot.R": READY["forefoot.R"], "tail": READY["tail"]}],
	[1.09, "ease", {"forefoot.L": Vector3(0.045, 0.09, 0.09)}],
	[1.2, "ease", READY],
	[1.75, "ease", READY],
]


## Agacha até launch, salta e cai em land.
static func leap(before: Array, from: float, launch: float, land: float) -> Dictionary:
	var keys: Array = before.duplicate()

	if keys.is_empty():
		keys.append([0.0, "ease", READY])

	keys.append([lerpf(from, launch, 0.55), "out", CROUCH])
	keys.append(
		[
			launch - 0.04,
			"ease",
			{
				"hips_at": Vector3(0, -0.23, -0.19),
				"tail": Vector3(13, -9, 0),
				"tail_tip": Vector3(-8, 4, 0),
				"neck": Vector3(-13, 0, 0),
				"jaw": Vector3(14, 0, 0)
			}
		]
	)
	keys.append([launch + 0.08, "in", LAUNCHED])
	keys.append([lerpf(launch, land, 0.65), "line", STRETCHED])

	for key: Array in LANDED:
		keys.append([land + key[0], key[1], key[2]])

	return {"seconds": land + LANDED[-1][0], "keys": keys}


## Some na névoa a galope (BossVeil leva o corpo em volta do herói), para, e salta.
static func mist_hunt() -> Dictionary:
	var keys: Array = [[0.0, "ease", READY], [0.4, "out", CROUCH]]
	var second: float = 0.5
	var stride: float = 0.42

	while second < 2.2:
		keys.append([second, "ease", LAUNCHED.merged({"hips": Vector3(-8, 0, 0)}, true)])
		keys.append([second + stride * 0.25, "line", STRETCHED])
		(
			keys
			. append(
				[
					second + stride * 0.6,
					"line",
					{
						"hips": Vector3(10, 0, 0),
						"hips_at": Vector3(0, -0.07, 0),
						"forefoot.L": Vector3(0.02, 0, -0.16),
						"forefoot.R": Vector3(-0.02, 0.03, -0.1),
						"hindfoot.L": Vector3(0.05, 0.03, 0.24),
						"hindfoot.R": Vector3(-0.05, 0, 0.2),
					}
				]
			)
		)
		second += stride

	return leap(keys, 2.3, 2.95, 3.25)
