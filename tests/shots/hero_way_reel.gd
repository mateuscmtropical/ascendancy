extends "res://tests/shots/sword_reel.gd"
## How the hero goes with every kind of weapon, his own way and round an enemy, how he strikes out
## of a jump, and the fire of Aldric's sword in his hands, filmed as in sword_reel.gd ("CUES take
## first_frame last_frame", "MOVE name frame", "HIT name frame").
## Argument: --takes=<weapons_take_view>, as `short_walk_side` or `great_leap_front` (`HANDS`,
## `WAYS`, `EYES`).

const HANDS: Dictionary[String, Array] = {
	"short": [&"espada_curta", &"broquel"],
	"free": [&"espada_curta", &""],
	"gripped": [&"espada_curta", &"", true],
	"axe": [&"machado", &"", true],
	"swords": [&"espada_curta", &"espada_curta"],
	"great": [&"oathbreaker", &""],
}
const EYES: Dictionary[String, Array] = {
	"front": [Vector3(-2.2, 1.4, 4.7), 0.35, CAMERA_FOLLOW],
	"face": [Vector3(0.0, 1.35, 4.6), 0.0, INF],
	"side": [Vector3(-4.6, 1.2, 0.15), 0.15, INF],
	"behind": [Vector3(0.0, 1.7, -4.6), 0.0, INF],
	"wide": [Vector3(-7.6, 1.7, 2.6), 2.6, CAMERA_FOLLOW],
	"over": [Vector3(2.2, 2.3, -5.6), 3.0, CAMERA_FOLLOW],
}
const WAYS: Dictionary[String, Dictionary] = {
	# free: walk, run, sprint and the stop
	"go":
	{
		"seconds": 8.0,
		"behind": 14.0,
		"keys":
		[
			[0.4, &"walk", true],
			[0.4, &"move_forward", true],
			[2.6, &"walk", false],
			[5.2, &"sprint", true],
			[6.8, &"sprint", false],
			[6.8, &"move_forward", false],
		],
	},
	# round an enemy: walking left, right, ahead and back, then the same running
	"round":
	{
		"seconds": 12.4,
		"away": 9.0,
		"keys":
		[
			[0.4, &"walk", true],
			[0.4, &"move_left", true],
			[2.0, &"move_left", false],
			[2.0, &"move_right", true],
			[3.8, &"move_right", false],
			[3.8, &"move_forward", true],
			[5.2, &"move_forward", false],
			[5.2, &"move_back", true],
			[6.6, &"walk", false],
			[6.6, &"move_back", false],
			[6.6, &"move_left", true],
			[7.9, &"move_left", false],
			[7.9, &"move_right", true],
			[9.4, &"move_right", false],
			[9.4, &"move_forward", true],
			[10.2, &"move_forward", false],
			[10.2, &"move_back", true],
			[11.4, &"move_back", false],
		],
	},
	# a blow out of a jump where he stands, and out of a run
	"leap":
	{
		"seconds": 6.6,
		"behind": 4.0,
		"keys":
		[
			[0.5, &"jump"],
			[0.72, &"attack_punch"],
			[3.0, &"move_forward", true],
			[3.7, &"jump"],
			[3.92, &"attack_punch"],
			[4.3, &"move_forward", false],
		],
	},
	# the combo with an enemy far away, the blow that is held and the one on the run
	"blaze":
	{
		"seconds": 9.6,
		"away": 9.0,
		"rounds": 1,
		"keys":
		[
			[4.4, &"attack_punch", true],
			[5.7, &"attack_punch", false],
			[7.4, &"sprint", true],
			[7.4, &"move_forward", true],
			[7.9, &"attack_punch"],
			[8.1, &"move_forward", false],
			[8.1, &"sprint", false],
		],
	},
}


func _asked(take: String) -> Dictionary:
	var words: PackedStringArray = take.split("_")

	if words[1] not in WAYS:
		return super(take)

	var asked: Dictionary = WAYS[words[1]].duplicate()
	var hands: Array = HANDS[words[0]]
	var eye: Array = EYES[words[2]]

	asked["right"] = hands[0]
	asked["left"] = hands[1]
	asked["both"] = hands.size() > 2
	asked["button"] = &"attack_punch"
	asked["camera"] = eye[0]
	asked["ahead"] = eye[1]
	asked["follow"] = eye[2]
	asked["blows"] = asked.get("rounds", 0)

	if asked["blows"] > 0:
		asked["blows"] *= _blows_of(asked)

	return asked
