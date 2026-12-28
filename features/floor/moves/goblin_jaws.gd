class_name GoblinJaws
extends RefCounted
## A boca de cada golpe do goblin e do rei (o osso "jaw", tools_src/part_goblin_mouth.py): segundo
## do golpe e graus de abertura. Ela abre um instante antes do acerto e fecha devagar. O PoseClips
## lê do campo "jaw" do clipe.

const OPEN: Dictionary[StringName, Array] = {
	&"cleaver_combo":
	[
		Vector2(0.45, 0),
		Vector2(0.72, 20),
		Vector2(1.0, 8),
		Vector2(1.3, 6),
		Vector2(1.46, 27),
		Vector2(1.8, 9),
		Vector2(2.4, 0),
	],
	&"shield_bash": [Vector2(0.4, 0), Vector2(0.7, 24), Vector2(0.95, 9), Vector2(1.4, 0)],
	&"back_sweep": [Vector2(0.4, 0), Vector2(0.74, 24), Vector2(1.1, 13), Vector2(1.6, 0)],
	&"held_chop":
	[
		Vector2(0.4, 0),
		Vector2(0.8, 7),
		Vector2(1.4, 11),
		Vector2(1.56, 32),
		Vector2(1.95, 15),
		Vector2(2.5, 9),
		Vector2(3.1, 0),
	],
	&"bull_charge":
	[
		Vector2(0.5, 0),
		Vector2(0.86, 26),
		Vector2(1.5, 19),
		Vector2(1.7, 32),
		Vector2(2.1, 12),
		Vector2(2.8, 0),
	],
	&"cleaver_hurl": [Vector2(0.6, 0), Vector2(1.02, 27), Vector2(1.4, 8), Vector2(2.0, 0)],
	# Prende o ar de boca fechada e solta tudo na pancada; a goela treme enquanto dura.
	&"king_roar":
	[
		Vector2(0.45, 0),
		Vector2(0.95, 12),
		Vector2(1.17, 34),
		Vector2(1.3, 29),
		Vector2(1.42, 36),
		Vector2(1.54, 30),
		Vector2(1.66, 35),
		Vector2(1.8, 27),
		Vector2(2.15, 9),
		Vector2(2.7, 0),
	],
	&"throne_leap":
	[
		Vector2(0.4, 0),
		Vector2(0.74, 28),
		Vector2(1.1, 17),
		Vector2(1.3, 32),
		Vector2(1.75, 12),
		Vector2(2.4, 0),
	],
	&"chain_haul": [Vector2(0.4, 0), Vector2(0.95, 20), Vector2(3.0, 20), Vector2(3.6, 0)],
	&"rip_up": [Vector2(0.18, 0), Vector2(0.38, 25), Vector2(0.65, 9), Vector2(1.0, 0)],
	&"low_poke": [Vector2(0.2, 0), Vector2(0.4, 19), Vector2(0.65, 7), Vector2(1.0, 0)],
	&"hop_chop": [Vector2(0.15, 0), Vector2(0.42, 26), Vector2(0.8, 9), Vector2(1.2, 0)],
	&"Rise": [Vector2(1.55, 0), Vector2(1.9, 30), Vector2(2.1, 24), Vector2(2.4, 0)],
	&"Broken":
	[
		Vector2(0.05, 0),
		Vector2(0.2, 31),
		Vector2(0.7, 14),
		Vector2(1.6, 17),
		Vector2(2.1, 8),
		Vector2(2.6, 0),
	],
	&"Vow":
	[
		Vector2(1.1, 0),
		Vector2(1.45, 13),
		Vector2(1.6, 34),
		Vector2(1.76, 28),
		Vector2(1.92, 35),
		Vector2(2.1, 26),
		Vector2(2.5, 0),
	],
}


## Os clipes com a boca de cada um.
static func speak(clips: Dictionary) -> Dictionary:
	var spoken: Dictionary = clips.duplicate()

	for clip: StringName in OPEN:
		if spoken.has(clip):
			spoken[clip] = (spoken[clip] as Dictionary).merged({"jaw": OPEN[clip]})

	return spoken


## A abertura no segundo second, como o PoseClips gira os ossos: positivo desce o queixo.
static func turn_at(marks: Array, second: float) -> Vector3:
	var after: int = marks.find_custom(func(mark: Vector2) -> bool: return mark.x >= second)

	if after <= 0:
		return Vector3.RIGHT * (marks[0 if after == 0 else -1] as Vector2).y

	var from: Vector2 = marks[after - 1]
	var to: Vector2 = marks[after]

	return Vector3.RIGHT * lerpf(from.y, to.y, smoothstep(from.x, to.x, second))
