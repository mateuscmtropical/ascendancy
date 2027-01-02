class_name FireballLevels
extends Resource
## The levels of the fireball (owner, 27/12: "conforme o personagem for ficando mais forte nos
## pontos que a magia pede ele conseguir carregar mais para ficar mais forte"): the Intelligence of
## the hero says how long he can go on charging it, and the longer the charge the stronger the ball
## (FireballSpell.energy_for, the same curve at every level). Level CLASSIC is the full charge the
## ball always had. The numbers live in fireball_levels.tres, one entry a level, and are Claude's:
## the owner gave none.

## The level whose top is FireballSpell.FULL_CHARGE_SECONDS: what a ball with no hero behind it
## (a test, a trap) charges to.
const CLASSIC: int = 3
const PATH: String = "res://features/combat/fireball_levels.tres"
const NUMERALS: PackedStringArray = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

static var _table: FireballLevels

## The Intelligence each level asks for.
@export var intelligence: PackedInt32Array = [10, 13, 17, 21, 26]
## Until how many seconds of charge each level goes.
@export var seconds: PackedFloat32Array = [0.8, 1.4, 2.0, 2.6, 3.2]
@export_group("Burst")
## The radius (m) of the ball of fire that is seen at the top of each level; what it hurts goes with
## it (Fireball.HEAT_REACH). The owner asked for the last one, 9 m (27/12): "conforme fica mais
## forte, a bola da explosão tem que ficar maior e durar mais, de forma bem visível em cada nível".
@export var burst_radius: PackedFloat32Array = [3.4, 5.0, 6.6, 7.8, 9.0]
## How long (s) that ball lasts, from the hit to its last smoke.
@export var burst_seconds: PackedFloat32Array = [1.6, 2.2, 3.0, 3.8, 4.8]
## The same with no charge at all: a tap.
@export var spark_radius: float = 1.05
@export var spark_seconds: float = 1.2


## The table of the game. Loaded and not preloaded, and asked here and not of FireballSpell: whoever
## the ball reaches (the hero, his attributes) asks for it while the ball itself is still loading.
static func table() -> FireballLevels:
	if _table == null:
		_table = load(PATH)

	return _table


func count() -> int:
	return seconds.size()


## The highest level that much Intelligence opens (0 = not even the first).
func unlocked_by(points: int) -> int:
	var opened: int = 0
	for asks: int in intelligence:
		if points >= asks:
			opened += 1
	return opened


## The level a charge of that many seconds has reached (0 = below the first).
func reached_after(charged_seconds: float) -> int:
	# A hair of slack: a charge held at the top of its level is on it.
	var reached: int = 0
	for top: float in seconds:
		if charged_seconds >= top - 0.001:
			reached += 1
	return reached


## The charge (seconds) at the top of level.
func top_of(level: int) -> float:
	return seconds[clampi(level, 1, count()) - 1]


## The longest charge there is: the top of the last level.
func last_seconds() -> float:
	return top_of(count())


## The radius (m) of the burst of a ball charged that long: grows all the way from level to level.
func burst_radius_after(charged_seconds: float) -> float:
	return _grown(burst_radius, spark_radius, charged_seconds)


func burst_seconds_after(charged_seconds: float) -> float:
	return _grown(burst_seconds, spark_seconds, charged_seconds)


## "II at 13" for the first level that much Intelligence does not open yet; "" with all open.
func next_text(points: int) -> String:
	var next: int = unlocked_by(points) + 1

	if next > count():
		return ""

	return "%s at %d" % [NUMERALS[next], intelligence[next - 1]]


## Straight from the top of a level to that of the next; past the last one nothing grows.
func _grown(by_level: PackedFloat32Array, from: float, charged_seconds: float) -> float:
	var level: int = reached_after(charged_seconds)
	var before: float = by_level[level - 1] if level > 0 else from
	var start: float = seconds[level - 1] if level > 0 else 0.0

	if level >= count():
		return before

	return lerpf(before, by_level[level], inverse_lerp(start, seconds[level], charged_seconds))
