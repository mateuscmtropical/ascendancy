class_name FighterMoves
extends RefCounted
## Os golpes do lutador (UnarmedFighter) e as tabelas de cada um: clipe, tempos, energia e estamina.
## Ficam aqui para o lutador caber no arquivo dele; ele repassa as tabelas com os nomes de sempre
## (UnarmedFighter.STRIKE_SECONDS_BY_MOVE...). Golpe novo ganha linha em todas as tabelas
## (tests/unit/test_fighter_moves.gd confere).

enum Move {
	JAB,
	CROSS,
	HOOK,
	UPPERCUT,
	FRONT_KICK,
	ROUNDHOUSE_KICK,
	SIDE_KICK,
	FLYING_FRONT_KICK,
	FLYING_ROUNDHOUSE_KICK,
	FLYING_SIDE_KICK,
	SLASH_DIAGONAL,
	SLASH_HORIZONTAL,
	SLASH_CHOP,
	SLASH_PLUNGE,
	GREAT_DIAGONAL,
	GREAT_HORIZONTAL,
	GREAT_CHOP,
	SLASH_HEAVY,
	GREAT_HEAVY,
	SLASH_SMASH,
	GREAT_SMASH,
	THRUST,
	THRUST_LONG,
	GREAT_THRUST,
	GREAT_THRUST_LONG,
	SLASH_RUNNING,
	GREAT_RUNNING,
	BASH_1,
	BASH_2,
	BASH_HEAVY,
	SLASH_RISING,
	SLASH_CHOP_HIGH,
	STAB_QUICK,
	SLICE,
	SMASH_SIDE,
	THRUST_HEAVY,
	SMASH_HEAVY,
	SLASH_ROLL,
	GREAT_RISING,
	GREAT_CHOP_HIGH,
	GREAT_SMASH_SIDE,
	GREAT_STAB,
	GREAT_THRUST_HEAVY,
	GREAT_ROLL,
	THRUST_RUNNING,
	GREAT_THRUST_RUNNING,
	TWIN_SWEEP,
	TWIN_RETURN,
	TWIN_CROSS,
	TWIN_SCISSOR,
	TWIN_OPEN,
	TWIN_STAB,
	TWIN_THRUST,
	TWIN_JAB,
	TWIN_LUNGE,
	TWIN_SMASH,
	TWIN_SMASH_SWEEP,
	TWIN_SMASH_RETURN,
	TWIN_HEAVY_CUT,
	TWIN_HEAVY_THRUST,
	TWIN_HEAVY_SMASH,
	TWIN_RUNNING_CUT,
	TWIN_RUNNING_THRUST,
	TWIN_ROLL_CUT,
	TWIN_ROLL_THRUST,
	# the other two combos of the sword (tools_src/sword_links.py)
	BACKHAND_FALL,
	LOW_SWEEP,
	TURNING_CUT,
	DRIVING_THRUST,
	SNAP_DOWN,
	SNAP_UP,
	ROUND_CUT,
	FALLING_BACKHAND,
	# the rest of the combos of two weapons (tools_src/twin_flow.py)
	TWIN_WHEEL,
	TWIN_FLAT,
	TWIN_REEL,
	TWIN_QUAKE,
	TWIN_FELL,
	TWIN_HEAVE,
	TWIN_MILL,
}
## What the weapon does with the cut button (ItemCatalog "moveset"): a sword cuts four ways, a spear
## thrusts three times, a mace and an axe come down from overhead and swing back across, a dagger
## stabs twice and slices twice, a club beats from both shoulders and closes across.
enum Moveset { CUT, THRUST, SMASH, STAB, CLUB }

## O chute de quem vem andando: o corpo todo sai do chão, então não há pé de apoio para escorregar.
## Os golpes da lâmina: só eles mudam com a arma (WieldedWeapon.speed).
const SLASH_MOVES: Dictionary[Move, bool] = {
	Move.SLASH_DIAGONAL: true,
	Move.SLASH_HORIZONTAL: true,
	Move.SLASH_CHOP: true,
	Move.SLASH_PLUNGE: true,
	Move.GREAT_DIAGONAL: true,
	Move.GREAT_HORIZONTAL: true,
	Move.GREAT_CHOP: true,
	Move.SLASH_HEAVY: true,
	Move.GREAT_HEAVY: true,
	Move.SLASH_SMASH: true,
	Move.GREAT_SMASH: true,
	Move.THRUST: true,
	Move.THRUST_LONG: true,
	Move.GREAT_THRUST: true,
	Move.GREAT_THRUST_LONG: true,
	Move.SLASH_RUNNING: true,
	Move.GREAT_RUNNING: true,
	Move.SLASH_RISING: true,
	Move.SLASH_CHOP_HIGH: true,
	Move.STAB_QUICK: true,
	Move.SLICE: true,
	Move.SMASH_SIDE: true,
	Move.THRUST_HEAVY: true,
	Move.SMASH_HEAVY: true,
	Move.SLASH_ROLL: true,
	Move.GREAT_RISING: true,
	Move.GREAT_CHOP_HIGH: true,
	Move.GREAT_SMASH_SIDE: true,
	Move.GREAT_STAB: true,
	Move.GREAT_THRUST_HEAVY: true,
	Move.GREAT_ROLL: true,
	Move.THRUST_RUNNING: true,
	Move.GREAT_THRUST_RUNNING: true,
	Move.TWIN_SWEEP: true,
	Move.TWIN_RETURN: true,
	Move.TWIN_CROSS: true,
	Move.TWIN_SCISSOR: true,
	Move.TWIN_OPEN: true,
	Move.TWIN_STAB: true,
	Move.TWIN_THRUST: true,
	Move.TWIN_JAB: true,
	Move.TWIN_LUNGE: true,
	Move.TWIN_SMASH: true,
	Move.TWIN_SMASH_SWEEP: true,
	Move.TWIN_SMASH_RETURN: true,
	Move.TWIN_HEAVY_CUT: true,
	Move.TWIN_HEAVY_THRUST: true,
	Move.TWIN_HEAVY_SMASH: true,
	Move.TWIN_RUNNING_CUT: true,
	Move.TWIN_RUNNING_THRUST: true,
	Move.TWIN_ROLL_CUT: true,
	Move.TWIN_ROLL_THRUST: true,
	Move.BACKHAND_FALL: true,
	Move.LOW_SWEEP: true,
	Move.TURNING_CUT: true,
	Move.DRIVING_THRUST: true,
	Move.SNAP_DOWN: true,
	Move.SNAP_UP: true,
	Move.ROUND_CUT: true,
	Move.FALLING_BACKHAND: true,
	Move.TWIN_WHEEL: true,
	Move.TWIN_FLAT: true,
	Move.TWIN_REEL: true,
	Move.TWIN_QUAKE: true,
	Move.TWIN_FELL: true,
	Move.TWIN_HEAVE: true,
	Move.TWIN_MILL: true,
}
## The cuts of the cut button, by moveset: with one hand and with both on the hilt. A cut starts on
## the pose the one before it holds (tools_src/weapon_moves.py), so the order is the clips' order.
const CHAIN_BY_MOVESET: Dictionary[Moveset, Array] = {
	Moveset.CUT:
	[Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL, Move.SLASH_RISING, Move.SLASH_CHOP_HIGH],
	Moveset.THRUST: [Move.THRUST, Move.STAB_QUICK, Move.THRUST_LONG],
	Moveset.SMASH: [Move.SLASH_SMASH, Move.SMASH_SIDE, Move.SLASH_RISING, Move.SLASH_CHOP_HIGH],
	Moveset.STAB: [Move.THRUST, Move.STAB_QUICK, Move.SLICE, Move.SLASH_HORIZONTAL],
	Moveset.CLUB: [Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL, Move.SLASH_CHOP, Move.SMASH_SIDE],
}
## The combos the sword of one hand goes round, one after the other: the plain one, one that turns
## with the body and one of quick pairs. Pressing on, the end of one opens the next. Numbers and
## order of Claude, the owner asked for variety and chose none.
const CUT_ROUTES: Array[Array] = [
	[Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL, Move.SLASH_RISING, Move.SLASH_CHOP_HIGH],
	[Move.BACKHAND_FALL, Move.LOW_SWEEP, Move.TURNING_CUT, Move.DRIVING_THRUST],
	[Move.SNAP_DOWN, Move.SNAP_UP, Move.ROUND_CUT, Move.FALLING_BACKHAND],
]
const GREAT_CHAIN_BY_MOVESET: Dictionary[Moveset, Array] = {
	Moveset.CUT:
	[Move.GREAT_DIAGONAL, Move.GREAT_HORIZONTAL, Move.GREAT_RISING, Move.GREAT_CHOP_HIGH],
	Moveset.THRUST: [Move.GREAT_THRUST, Move.GREAT_STAB, Move.GREAT_THRUST_LONG],
	Moveset.SMASH:
	[Move.GREAT_SMASH, Move.GREAT_SMASH_SIDE, Move.GREAT_RISING, Move.GREAT_CHOP_HIGH],
	Moveset.STAB: [Move.GREAT_THRUST, Move.GREAT_STAB, Move.GREAT_THRUST_LONG],
	Moveset.CLUB:
	[Move.GREAT_DIAGONAL, Move.GREAT_HORIZONTAL, Move.GREAT_CHOP, Move.GREAT_SMASH_SIDE],
}
## The cuts of both weapons at once, of a kind (Elden Ring's power stance), each going on from the
## swing of the one before it (TwinFlow): swords come down crossing, open, come down across him and
## go round over his head; spears go in from the hips, from above and below, and with the whole
## body; axes and clubs are heaved over the head from one side, from the other and from behind him;
## daggers cut twice out of a crouch, open flat and go round with him.
const TWIN_CHAIN_BY_MOVESET: Dictionary[Moveset, Array] = {
	Moveset.CUT: [Move.TWIN_CROSS, Move.TWIN_RETURN, Move.TWIN_SWEEP, Move.TWIN_WHEEL],
	Moveset.THRUST: [Move.TWIN_THRUST, Move.TWIN_JAB, Move.TWIN_LUNGE],
	Moveset.SMASH:
	[Move.TWIN_SMASH, Move.TWIN_SMASH_SWEEP, Move.TWIN_SMASH_RETURN, Move.TWIN_QUAKE],
	Moveset.STAB: [Move.TWIN_SCISSOR, Move.TWIN_OPEN, Move.TWIN_FLAT, Move.TWIN_REEL],
	Moveset.CLUB: [Move.TWIN_FELL, Move.TWIN_HEAVE, Move.TWIN_MILL],
}
## Metres a thrust or a running cut reaches past the weapon's own reach (the body stretches into
## it): the long thrust of the spear gets to 3 m.
const EXTRA_REACH_BY_MOVE: Dictionary[Move, float] = {
	Move.THRUST: 0.3,
	Move.THRUST_LONG: 0.6,
	Move.GREAT_THRUST: 0.3,
	Move.GREAT_THRUST_LONG: 0.6,
	Move.SLASH_RUNNING: 0.3,
	Move.GREAT_RUNNING: 0.3,
	Move.STAB_QUICK: 0.3,
	# Only the dagger slices: without the step in, its blade fell short of what the stab touched.
	Move.SLICE: 0.3,
	Move.THRUST_HEAVY: 0.6,
	Move.GREAT_STAB: 0.3,
	Move.GREAT_THRUST_HEAVY: 0.6,
	Move.THRUST_RUNNING: 0.6,
	Move.GREAT_THRUST_RUNNING: 0.6,
	# EXTRA_REACH of tools_src/dual_moves.py: as far as the one-handed ones.
	Move.TWIN_SCISSOR: 0.3,
	Move.TWIN_OPEN: 0.3,
	Move.TWIN_STAB: 0.3,
	Move.TWIN_THRUST: 0.3,
	Move.TWIN_JAB: 0.3,
	Move.TWIN_LUNGE: 0.6,
	Move.TWIN_HEAVY_THRUST: 0.6,
	Move.TWIN_RUNNING_CUT: 0.3,
	Move.TWIN_RUNNING_THRUST: 0.6,
	Move.TWIN_ROLL_THRUST: 0.6,
	Move.TWIN_FLAT: 0.3,
	Move.TWIN_REEL: 0.3,
	Move.DRIVING_THRUST: 0.6,
}
## The cut out of a roll (UnarmedFighter.ROLL_CUT_SECONDS), with one hand and with two.
const ROLL_MOVES: Dictionary[Move, bool] = {
	Move.SLASH_ROLL: true,
	Move.GREAT_ROLL: true,
	Move.TWIN_ROLL_CUT: true,
	Move.TWIN_ROLL_THRUST: true,
}
## The cut of who comes sprinting (UnarmedFighter.runner): the body keeps its speed into the
## strike and stops there.
const RUNNING_MOVES: Dictionary[Move, bool] = {
	Move.SLASH_RUNNING: true,
	Move.GREAT_RUNNING: true,
	Move.THRUST_RUNNING: true,
	Move.GREAT_THRUST_RUNNING: true,
	Move.TWIN_RUNNING_CUT: true,
	Move.TWIN_RUNNING_THRUST: true,
}
## The heavy cut of holding the button (UnarmedFighter.is_slash_held): a long wind-up, then
## HEAVY_POWER times the damage of a light cut. Each moveset holds its own way (MovesetBlows), and
## the shield held in two hands has the bash.
const HEAVY_MOVES: Dictionary[Move, bool] = {
	Move.SLASH_HEAVY: true,
	Move.THRUST_HEAVY: true,
	Move.SMASH_HEAVY: true,
	Move.GREAT_HEAVY: true,
	Move.BASH_HEAVY: true,
	Move.GREAT_THRUST_HEAVY: true,
	Move.TWIN_HEAVY_CUT: true,
	Move.TWIN_HEAVY_THRUST: true,
	Move.TWIN_HEAVY_SMASH: true,
}
const HEAVY_POWER: float = 1.8
const FLYING_BY_KICK: Dictionary[Move, Move] = {
	Move.FRONT_KICK: Move.FLYING_FRONT_KICK,
	Move.ROUNDHOUSE_KICK: Move.FLYING_ROUNDHOUSE_KICK,
	Move.SIDE_KICK: Move.FLYING_SIDE_KICK,
}
const ANIMATION_BY_MOVE: Dictionary[Move, StringName] = {
	Move.JAB: &"combat/Punch_Jab",
	Move.CROSS: &"combat/Punch_Cross",
	Move.HOOK: &"combat/Punch_Hook",
	Move.UPPERCUT: &"combat/Punch_Uppercut",
	Move.FRONT_KICK: &"combat/Kick_Front",
	Move.ROUNDHOUSE_KICK: &"combat/Kick_Roundhouse",
	Move.SIDE_KICK: &"combat/Kick_Side",
	Move.FLYING_FRONT_KICK: &"combat/Kick_Front_Flying",
	Move.FLYING_ROUNDHOUSE_KICK: &"combat/Kick_Roundhouse_Flying",
	Move.FLYING_SIDE_KICK: &"combat/Kick_Side_Flying",
	Move.SLASH_DIAGONAL: &"melee/Slash_Diagonal",
	Move.SLASH_HORIZONTAL: &"melee/Slash_Horizontal",
	Move.SLASH_CHOP: &"melee/Chop",
	Move.SLASH_PLUNGE: &"melee/Jump_Chop",
	Move.GREAT_DIAGONAL: &"melee/Great_Diagonal",
	Move.GREAT_HORIZONTAL: &"melee/Great_Horizontal",
	Move.GREAT_CHOP: &"melee/Great_Chop",
	Move.SLASH_HEAVY: &"melee/Heavy_Slash",
	Move.GREAT_HEAVY: &"melee/Great_Heavy",
	Move.SLASH_SMASH: &"melee/Smash",
	Move.GREAT_SMASH: &"melee/Great_Smash",
	Move.THRUST: &"melee/Thrust",
	Move.THRUST_LONG: &"melee/Thrust_Long",
	Move.GREAT_THRUST: &"melee/Great_Thrust",
	Move.GREAT_THRUST_LONG: &"melee/Great_Thrust_Long",
	Move.SLASH_RUNNING: &"melee/Run_Slash",
	Move.GREAT_RUNNING: &"melee/Great_Run_Slash",
	# The shield held in two hands shoves (UnarmedFighter.Attack.BASH). Every number of the two
	# light bashes is the jab's and the cross's; the heavy one has the timing of the heavy cut
	# and the jab's energy times HEAVY_POWER.
	Move.BASH_1: &"melee/Bash_Shield_1",
	Move.BASH_2: &"melee/Bash_Shield_2",
	Move.BASH_HEAVY: &"melee/Bash_Shield_Heavy",
	Move.SLASH_RISING: &"melee/Slash_Rising",
	Move.SLASH_CHOP_HIGH: &"melee/Chop_High",
	Move.STAB_QUICK: &"melee/Stab_Quick",
	Move.SLICE: &"melee/Slice",
	Move.SMASH_SIDE: &"melee/Smash_Side",
	Move.THRUST_HEAVY: &"melee/Heavy_Thrust",
	Move.SMASH_HEAVY: &"melee/Heavy_Smash",
	Move.SLASH_ROLL: &"melee/Roll_Slash",
	Move.GREAT_RISING: &"melee/Great_Rising",
	Move.GREAT_CHOP_HIGH: &"melee/Great_Chop_High",
	Move.GREAT_SMASH_SIDE: &"melee/Great_Smash_Side",
	Move.GREAT_STAB: &"melee/Great_Stab",
	Move.GREAT_THRUST_HEAVY: &"melee/Great_Heavy_Thrust",
	Move.GREAT_ROLL: &"melee/Great_Roll_Slash",
	# The running lunge is the long thrust with the body's speed behind it.
	Move.THRUST_RUNNING: &"melee/Thrust_Long",
	Move.GREAT_THRUST_RUNNING: &"melee/Great_Thrust_Long",
	# What two weapons of each kind play in these, TwinFlow has: here are those of swords, of
	# spears in the thrusts and of axes in the blows from above.
	Move.TWIN_SWEEP: &"twin_flow/Scythe",
	Move.TWIN_RETURN: &"twin_flow/Part",
	Move.TWIN_CROSS: &"twin_flow/Fall",
	Move.TWIN_SCISSOR: &"twin_flow/Lash",
	Move.TWIN_OPEN: &"twin_flow/Rise",
	Move.TWIN_STAB: &"melee/Twin_Stab",
	Move.TWIN_THRUST: &"twin_flow/Spit",
	Move.TWIN_JAB: &"twin_flow/Fangs",
	Move.TWIN_LUNGE: &"twin_flow/Drive",
	Move.TWIN_SMASH: &"twin_flow/Hew",
	Move.TWIN_SMASH_SWEEP: &"twin_flow/Hack",
	Move.TWIN_SMASH_RETURN: &"twin_flow/Drop",
	Move.TWIN_HEAVY_CUT: &"twin_flow/Heavy_Cut",
	Move.TWIN_HEAVY_THRUST: &"twin_flow/Heavy_Spear",
	Move.TWIN_HEAVY_SMASH: &"twin_flow/Heavy_Axe",
	Move.TWIN_RUNNING_CUT: &"twin_flow/Run_Cut",
	Move.TWIN_RUNNING_THRUST: &"twin_flow/Run_Spear",
	Move.TWIN_ROLL_CUT: &"twin_flow/Roll_Cut",
	Move.TWIN_ROLL_THRUST: &"twin_flow/Roll_Spear",
	Move.BACKHAND_FALL: &"links/Backhand_Fall",
	Move.LOW_SWEEP: &"links/Low_Sweep",
	Move.TURNING_CUT: &"links/Turning_Cut",
	Move.DRIVING_THRUST: &"links/Driving_Thrust",
	Move.SNAP_DOWN: &"links/Snap_Down",
	Move.SNAP_UP: &"links/Snap_Up",
	Move.ROUND_CUT: &"links/Round_Cut",
	Move.FALLING_BACKHAND: &"links/Falling_Backhand",
	Move.TWIN_WHEEL: &"twin_flow/Wheel",
	Move.TWIN_FLAT: &"twin_flow/Flat",
	Move.TWIN_REEL: &"twin_flow/Reel",
	Move.TWIN_QUAKE: &"twin_flow/Quake",
	Move.TWIN_FELL: &"twin_flow/Fell",
	Move.TWIN_HEAVE: &"twin_flow/Heave",
	Move.TWIN_MILL: &"twin_flow/Mill",
}
## The left hand's weapon alone does the one-handed blows on its own side, in the same times
## (tools_src/twin_solo.py).
const OFF_ANIMATION_BY_MOVE: Dictionary[Move, StringName] = {
	Move.SLASH_DIAGONAL: &"twin_solo/Slash_Diagonal_Off",
	Move.SLASH_HORIZONTAL: &"twin_solo/Slash_Horizontal_Off",
	Move.SLASH_RISING: &"twin_solo/Slash_Rising_Off",
	Move.SLASH_CHOP: &"twin_solo/Chop_Off",
	Move.SLASH_CHOP_HIGH: &"twin_solo/Chop_High_Off",
	Move.SLASH_SMASH: &"twin_solo/Smash_Off",
	Move.SMASH_SIDE: &"twin_solo/Smash_Side_Off",
	Move.THRUST: &"twin_solo/Thrust_Off",
	Move.STAB_QUICK: &"twin_solo/Stab_Quick_Off",
	Move.THRUST_LONG: &"twin_solo/Thrust_Long_Off",
	Move.THRUST_RUNNING: &"twin_solo/Thrust_Long_Off",
	Move.SLICE: &"twin_solo/Slice_Off",
	Move.SLASH_HEAVY: &"twin_solo/Heavy_Slash_Off",
	Move.THRUST_HEAVY: &"twin_solo/Heavy_Thrust_Off",
	Move.SMASH_HEAVY: &"twin_solo/Heavy_Smash_Off",
	Move.SLASH_RUNNING: &"twin_solo/Run_Slash_Off",
	Move.SLASH_ROLL: &"twin_solo/Roll_Slash_Off",
}
## Os socos da biblioteca são lentos para um combo; os clipes próprios já saem no tempo certo.
const ANIMATION_SPEED_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 1.3,
	Move.CROSS: 1.3,
	Move.BASH_1: 1.3,
	Move.BASH_2: 1.3,
}
## The times of each blow (MoveTimes).
const STRIKE_SECONDS_BY_MOVE: Dictionary[Move, float] = MoveTimes.STRIKE_SECONDS_BY_MOVE
const CHAIN_SECONDS_BY_MOVE: Dictionary[Move, float] = MoveTimes.CHAIN_SECONDS_BY_MOVE
const LENGTH_SECONDS_BY_MOVE: Dictionary[Move, float] = MoveTimes.LENGTH_SECONDS_BY_MOVE
## What each blow gives and takes (MoveCosts).
const ENERGY_BY_MOVE: Dictionary[Move, float] = MoveCosts.ENERGY_BY_MOVE
const STAMINA_BY_MOVE: Dictionary[Move, float] = MoveCosts.STAMINA_BY_MOVE
