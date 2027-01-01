class_name KnightStormMoves
extends RefCounted
## The storm of the forsworn knight (owner, 2026-12-31, on the film he sent: "exemplo de combo do
## Aldric, mas ao invés da lança com a espada grande"): five blows of his berserk that come one
## after the other every time (leads), in the form of the BossCatalog and in the seconds of the
## film. He opens the berserk with them (opens). The clips are of tools_src/knight_storm.py; what
## he does in them besides cutting ("storm") is done by KnightStorm. Numbers of Claude, the owner
## chose none.

## A blow that only ever follows another is in nobody's reach.
const NEVER_FIRST: Vector2 = Vector2(INF, INF)

## He leaps in turning all the way round, sweeps the floor one way and back, rips up, lets it fall.
const ONSET: Dictionary = {
	"strikes":
	[
		Vector4(0.75, 36.0, 3.3, 170.0),
		Vector4(1.25, 32.0, 3.3, 150.0),
		Vector4(1.75, 32.0, 3.3, 150.0),
		Vector4(2.25, 36.0, 3.2, 90.0),
		Vector4(2.75, 40.0, 3.4, 60.0),
	],
	"steps":
	[
		Vector3(0.3, 0.717, 6.0),
		Vector3(1.05, 1.25, 1.0),
		Vector3(1.55, 1.75, 1.0),
		Vector3(2.05, 2.25, 0.8),
		Vector3(2.55, 2.75, 1.0),
	],
	"hops": [0.7, 0.0, 0.0, 0.0, 0.0],
	"recover": 1.2,
	"range": Vector2(0.0, 9.0),
	"weight": 5.0,
	"phases": [3],
	"with": KnightArms.SWORD,
	"carry": 0.15,
	"link": 0.0,
	"steady": true,
	"slams": true,
	"own_dust": true,
	"leads": &"storm_fall",
}
## Out of that crouch he rips the blade up and goes with it, hangs over the prey, and falls.
const FALL: Dictionary = {
	"strikes": [Vector4(0.5, 30.0, 3.2, 80.0), Vector4(1.5, 70.0, 3.6, 120.0)],
	"steps": [Vector3(0.33, 0.5, 0.6), Vector3(0.92, 1.47, 5.0)],
	# where he is on the way up and down: second, metres
	"flight":
	[
		Vector2(0.42, 0.0),
		Vector2(0.5, 0.35),
		Vector2(0.65, 1.6),
		Vector2(0.8, 2.4),
		Vector2(1.0, 2.8),
		Vector2(1.18, 2.6),
		Vector2(1.32, 1.9),
		Vector2(1.47, 0.0),
	],
	"recover": 1.2,
	"range": NEVER_FIRST,
	"phases": [3],
	"with": KnightArms.SWORD,
	"carry": 0.133,
	"link": 0.0,
	"steady": true,
	"slams": true,
	"own_dust": true,
	"leads": &"storm_step",
}
## Lightning: gone, and there again at another side of the prey, three times, a dash and a cut each.
const STEP: Dictionary = {
	"strikes":
	[
		Vector4(0.617, 36.0, 3.3, 100.0),
		Vector4(1.367, 36.0, 3.5, 50.0),
		Vector4(2.117, 44.0, 3.3, 170.0),
	],
	"steps":
	[
		Vector3(0.4, 0.6, 5.0),
		Vector3(1.117, 1.35, 5.0),
		Vector3(1.86, 2.1, 5.0),
	],
	"flight":
	[
		Vector2(0.1, 0.0),
		Vector2(0.267, 1.6),
		Vector2(0.42, 1.6),
		Vector2(0.6, 0.0),
		Vector2(1.117, 0.0),
		Vector2(1.23, 0.25),
		Vector2(1.35, 0.0),
		Vector2(1.86, 0.0),
		Vector2(1.98, 0.25),
		Vector2(2.1, 0.0),
	],
	# when he is gone and when he is back, how far from the prey (m), how far round it (degrees)
	"storm":
	{
		"blinks":
		[
			Vector4(0.1, 0.267, 5.2, 70.0),
			Vector4(0.75, 1.02, 5.2, -95.0),
			Vector4(1.5, 1.76, 5.2, 110.0),
		],
	},
	"recover": 1.2,
	"range": NEVER_FIRST,
	"phases": [3],
	"with": KnightArms.SWORD,
	"carry": 0.15,
	"link": 0.0,
	"steady": true,
	"own_dust": true,
	"leads": &"storm_snare",
}
## The blade planted at three places round the prey, and what is between them bursts.
const SNARE: Dictionary = {
	# nobody is cut: who is between the three is burnt
	"strikes": [Vector4(1.55, 0.0, 0.0, 360.0)],
	"flight":
	[
		Vector2(0.1, 0.0),
		Vector2(0.2, 1.4),
		Vector2(0.36, 0.0),
		Vector2(0.46, 0.0),
		Vector2(0.51, 1.2),
		Vector2(0.65, 0.0),
		Vector2(0.75, 0.0),
		Vector2(0.8, 1.2),
		Vector2(0.94, 0.0),
	],
	# for each corner: when he is gone, when he is back over it and when the blade is in the floor
	"storm":
	{
		"snare":
		{
			"plants":
			[
				Vector3(0.1, 0.2, 0.36),
				Vector3(0.46, 0.51, 0.65),
				Vector3(0.75, 0.8, 0.94),
			],
			"reach": 4.0,
			"bursts": 1.55,
			"energy": 60.0,
		},
	},
	"recover": 1.2,
	"range": NEVER_FIRST,
	"phases": [3],
	"with": KnightArms.SWORD,
	"carry": 0.15,
	"link": 0.0,
	"steady": true,
	"own_dust": true,
	"leads": &"storm_verdict",
}
## Up on two legs of lightning, still, while the sky lends the sword its light; the floor is marked
## under the prey, and he falls on the mark behind the point.
const VERDICT: Dictionary = {
	"strikes": [Vector4(2.1, 0.0, 0.0, 360.0)],
	"flight":
	[
		Vector2(0.4, 0.0),
		Vector2(0.54, 1.3),
		Vector2(0.76, 3.2),
		Vector2(1.02, 4.3),
		Vector2(1.36, 4.6),
		Vector2(1.8, 4.6),
		Vector2(1.88, 4.5),
		Vector2(2.1, 0.0),
	],
	# the mark: when it shows, when it stays where it is, when he leaves the air and when he is down
	"storm":
	{
		"blinks": [Vector4(0.0, 0.17, 6.6, 150.0)],
		"mark":
		{
			"seconds": Vector4(1.0, 1.44, 1.88, 2.1),
			"radius": 3.6,
			"energy": 99.0,
		},
	},
	# he turns no more once the mark stays
	"commit": 0.66,
	"recover": 1.2,
	"range": NEVER_FIRST,
	"phases": [3],
	"with": KnightArms.SWORD,
	"carry": 0.2,
	"link": 0.0,
	"steady": true,
	"slams": true,
	"own_dust": true,
}
