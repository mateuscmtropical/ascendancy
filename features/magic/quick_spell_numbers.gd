class_name QuickSpellNumbers
extends Resource
## One starter spell in one place: its name, what it costs, how fast it goes and how hard it hits.
## One .tres a spell in this folder, open in the editor. Names and numbers are Claude's: the owner
## asked for starter spells and for charge levels opened by the attribute of the spell, and gave no
## numbers (27/12). What is here is the first level, a tap; `higher` holds the next ones, each with
## its own Cost, Charge and Effect (the rest of the fields of those is not read).

@export var title: String = ""
## The slice of the wheel, the glow of the hand and the light of the effect.
@export var color: Color = Color.WHITE
## The gradient of the glow in the hand, dark to white.
@export var ramp: Texture2D

@export_group("Cost")
@export var intelligence: int = 10
@export var mana: float = 6.0

@export_group("Charge")
## How long the key is held to reach this level (0: a tap).
@export var charge_seconds: float = 0.0
## The levels after this one, from the second on, in order.
@export var higher: Array[QuickSpellNumbers] = []

@export_group("Rhythm")
## From the press to the spell leaving the hand; a roll before it cancels at no cost.
@export var strike_seconds: float = 0.1
## From the press to the next cast; a blow, a roll or a jump may come as soon as it left the hand.
@export var chain_seconds: float = 0.3
## The whole gesture, when nothing follows.
@export var gesture_seconds: float = 0.6
## The clips it alternates between (art/animations/quick_cast.glb, tools_src/quick_cast.py): the
## name with no buckler gets "_Free".
@export var clips: Array[StringName] = []
## The gesture of the whole body, of the last cast of a chain and of the charged ones, and its
## times.
@export var heavy_clip: StringName = &""
@export var heavy_strike_seconds: float = 0.17
@export var heavy_chain_seconds: float = 0.5
@export var heavy_gesture_seconds: float = 1.05
## The coil the hand is held in while it charges (a loop).
@export var charge_clip: StringName = &""
## How far (m) the body steps into it, standing still on the ground.
@export var step_metres: float = 0.0
## How much the camera and the trunk feel it (0 to 1).
@export var kick: float = 0.1
## Cast in the air, the fall slows to this (m/s upward), up to QuickCast.AIR_HANGS times a jump.
@export var air_lift: float = 1.0

@export_group("Effect")
@export var energy: float = 18.0
@export var reach: float = 20.0
@export var radius: float = 0.5
## Darts of a cast, spikes of a line.
@export var count: int = 1
## Enemies a dart leaps on to after the first, waves of a gust, lines of spikes.
@export var repeats: int = 0
## The whole angle (degrees) it opens in front of the body (the gust, and the lines of spikes).
@export var spread_degrees: float = 100.0
## The size of what is seen, against the first level.
@export var size: float = 1.0
## How far it shoves who it hits (m); a boss stays put.
@export var shove: float = 0.0
## Who it hits lives at this pace (1 = untouched) for so long; a boss does not slow.
@export var chill_pace: float = 1.0
@export var chill_seconds: float = 0.0

@export_group("Last effect")
## What only the last level does at its end (the comet, the whirlwind, the crown of ice): 0, none.
@export var finale_energy: float = 0.0
@export var finale_radius: float = 0.0


func level_count() -> int:
	return higher.size() + 1


## The numbers of a level, from 1.
func at(level: int) -> QuickSpellNumbers:
	return self if level <= 1 or higher.is_empty() else higher[mini(level - 2, higher.size() - 1)]


## The highest level that much Intelligence opens (0 = not even the first).
func unlocked_by(points: int) -> int:
	return _count_while(func(step: QuickSpellNumbers) -> bool: return points >= step.intelligence)


## The highest level that much mana pays.
func paid_by(amount: float) -> int:
	return _count_while(func(step: QuickSpellNumbers) -> bool: return amount >= step.mana)


## The level a charge of that many seconds has reached: a tap is already the first.
func reached_after(seconds: float) -> int:
	return maxi(
		_count_while(
			func(step: QuickSpellNumbers) -> bool: return seconds >= step.charge_seconds - 0.001
		),
		1
	)


## "II at 13" for the first level that much Intelligence does not open yet; "" with all open.
func next_text(points: int) -> String:
	var next: int = unlocked_by(points) + 1

	if next > level_count():
		return ""

	return "%s at %d" % [FireballLevels.NUMERALS[next], at(next).intelligence]


func _count_while(is_met: Callable) -> int:
	var met: int = 0

	for level in range(1, level_count() + 1):
		if not is_met.call(at(level)):
			break

		met = level

	return met
