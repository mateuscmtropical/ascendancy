class_name KnightWaltzMoves
extends RefCounted
## One more string of blows of the forsworn knight, with the great sword in one hand (owner,
## 2027-01-02, on the fighter of the film he sent: "acho que pode adicionar aquele combo do vídeo
## como mais um combo do Aldric"): ten cuts in three blows that always lead to one another, in the
## form of the BossCatalog and nearly in the seconds of the film. He opens his second bar with it,
## the sword just come to his hand (opens), and it comes back in the third one. The blade lies on
## his shoulder between the parts, and there it kindles before the last leap: that is the warning,
## there is none on the floor. The clips are of tools_src/knight_waltz.py. Numbers of Claude, the
## owner chose none.

## The wheel round him and the blade let fall from the shoulder; a sweep on one knee, one from over
## the head, one ripped up, and the blade goes back to the shoulder.
const REEL: Dictionary = {
	"strikes":
	[
		Vector4(0.667, 46.0, 3.3, 130.0),
		Vector4(1.133, 40.0, 3.3, 200.0),
		Vector4(1.533, 42.0, 3.3, 110.0),
		Vector4(1.9, 44.0, 3.3, 80.0),
	],
	"steps":
	[
		Vector3(0.467, 0.667, 2.6),
		Vector3(0.933, 1.133, 1.0),
		Vector3(1.4, 1.533, 0.8),
		Vector3(1.767, 1.9, 0.8),
	],
	"recover": 1.2,
	"range": Vector2(0.0, 5.6),
	"weight": 5.0,
	"phases": [2, 3],
	"with": KnightArms.SWORD,
	"carry": 0.4,
	"link": 0.0,
	"steady": true,
	"leads": &"waltz_leap",
}
## Off the shoulder into a turn; a leap with the body lying in the air and the blade over it, a cut
## up from the floor, and the leap again the other way, down into a sweep.
const LEAP: Dictionary = {
	"strikes":
	[
		Vector4(0.6, 42.0, 3.3, 200.0),
		Vector4(1.367, 54.0, 3.4, 110.0),
		Vector4(1.8, 44.0, 3.3, 80.0),
		Vector4(2.3, 50.0, 3.3, 200.0),
	],
	"steps":
	[
		Vector3(0.4, 0.6, 2.0),
		Vector3(1.033, 1.367, 2.4),
		Vector3(1.7, 1.8, 0.6),
		Vector3(1.933, 2.3, 2.0),
	],
	"flight":
	[
		Vector2(1.0, 0.0),
		Vector2(1.1, 0.5),
		Vector2(1.25, 1.5),
		Vector2(1.35, 1.1),
		Vector2(1.483, 0.0),
		Vector2(1.867, 0.0),
		Vector2(1.967, 0.7),
		Vector2(2.083, 1.4),
		Vector2(2.183, 0.9),
		Vector2(2.277, 0.0),
	],
	"recover": 1.2,
	"range": KnightStormMoves.NEVER_FIRST,
	"phases": [2, 3],
	"with": KnightArms.SWORD,
	"carry": 0.267,
	"link": 0.0,
	"steady": true,
	"own_dust": true,
	"leads": &"waltz_fall",
}
## Whirled over his head and all round him; on the shoulder, still, while it catches fire; and both
## hands down with it out of the air. He is up again at once.
const FALL: Dictionary = {
	"strikes": [Vector4(0.5, 46.0, 3.4, 360.0), Vector4(1.933, 90.0, 3.6, 120.0)],
	"steps": [Vector3(0.333, 0.5, 1.0), Vector3(1.4, 1.9, 6.0)],
	"flight":
	[
		Vector2(1.367, 0.0),
		Vector2(1.433, 0.9),
		Vector2(1.567, 2.3),
		Vector2(1.7, 2.6),
		Vector2(1.8, 1.9),
		Vector2(1.913, 0.0),
	],
	"recover": 1.2,
	"range": KnightStormMoves.NEVER_FIRST,
	"phases": [2, 3],
	"with": KnightArms.SWORD,
	"carry": 0.267,
	"link": 0.0,
	"steady": true,
	"slams": true,
	"own_dust": true,
}
