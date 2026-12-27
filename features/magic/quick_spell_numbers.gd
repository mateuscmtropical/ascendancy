class_name QuickSpellNumbers
extends Resource
## One starter spell in one place: its name, what it costs, how fast it goes and how hard it hits.
## One .tres a spell in this folder, open in the editor. Names and numbers are Claude's: the owner
## asked for starter spells and gave none (27/12).

@export var title: String = ""
## The slice of the wheel, the glow of the hand and the light of the effect.
@export var color: Color = Color.WHITE
## The gradient of the glow in the hand, dark to white.
@export var ramp: Texture2D
@export var intelligence: int = 10
@export var mana: float = 6.0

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
## How far it shoves who it hits (m); a boss stays put.
@export var shove: float = 0.0
## Who it hits lives at this pace (1 = untouched) for so long; a boss does not slow.
@export var chill_pace: float = 1.0
@export var chill_seconds: float = 0.0
