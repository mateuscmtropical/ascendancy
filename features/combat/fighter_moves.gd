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
}
## What the weapon does with the cut button (ItemCatalog "moveset"): a sword cuts four ways, a spear
## thrusts three times, a mace and an axe come down from overhead and swing back across, a dagger
## stabs twice and slices twice.
enum Moveset { CUT, THRUST, SMASH, STAB }

## O chute de quem vem andando: o corpo todo sai do chão, então não há pé de apoio para escorregar.
## Os golpes da lâmina: só eles mudam com a arma (weapon_speed).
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
}
## The cuts of the cut button, by moveset: with one hand and with both on the hilt. A cut starts on
## the pose the one before it holds (tools_src/weapon_moves.py), so the order is the clips' order.
const CHAIN_BY_MOVESET: Dictionary[Moveset, Array] = {
	Moveset.CUT:
	[Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL, Move.SLASH_RISING, Move.SLASH_CHOP_HIGH],
	Moveset.THRUST: [Move.THRUST, Move.STAB_QUICK, Move.THRUST_LONG],
	Moveset.SMASH: [Move.SLASH_SMASH, Move.SMASH_SIDE, Move.SLASH_RISING, Move.SLASH_CHOP_HIGH],
	Moveset.STAB: [Move.THRUST, Move.STAB_QUICK, Move.SLICE, Move.SLASH_HORIZONTAL],
}
const GREAT_CHAIN_BY_MOVESET: Dictionary[Moveset, Array] = {
	Moveset.CUT: [Move.GREAT_DIAGONAL, Move.GREAT_HORIZONTAL, Move.GREAT_CHOP],
	Moveset.THRUST: [Move.GREAT_THRUST, Move.GREAT_THRUST_LONG, Move.GREAT_HORIZONTAL],
	Moveset.SMASH: [Move.GREAT_SMASH, Move.GREAT_HORIZONTAL, Move.GREAT_CHOP],
	Moveset.STAB: [Move.GREAT_THRUST, Move.GREAT_THRUST_LONG, Move.GREAT_HORIZONTAL],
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
	Move.THRUST_HEAVY: 0.6,
}
## The cut of who comes sprinting (UnarmedFighter.runner): the body keeps its speed into the
## strike and stops there.
const RUNNING_MOVES: Dictionary[Move, bool] = {Move.SLASH_RUNNING: true, Move.GREAT_RUNNING: true}
## The heavy cut of holding the button (UnarmedFighter.is_slash_held): a long wind-up, then
## HEAVY_POWER times the damage of a light cut. With one hand each moveset holds its own way
## (HEAVY_BY_MOVESET); one with both hands, and one for the shield held in two hands (the bash).
const HEAVY_MOVES: Dictionary[Move, bool] = {
	Move.SLASH_HEAVY: true,
	Move.THRUST_HEAVY: true,
	Move.SMASH_HEAVY: true,
	Move.GREAT_HEAVY: true,
	Move.BASH_HEAVY: true,
}
const HEAVY_BY_MOVESET: Dictionary[Moveset, Move] = {
	Moveset.CUT: Move.SLASH_HEAVY,
	Moveset.THRUST: Move.THRUST_HEAVY,
	Moveset.SMASH: Move.SMASH_HEAVY,
	Moveset.STAB: Move.THRUST_HEAVY,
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
}
## Os socos da biblioteca são lentos para um combo; os clipes próprios já saem no tempo certo.
const ANIMATION_SPEED_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 1.3,
	Move.CROSS: 1.3,
	Move.BASH_1: 1.3,
	Move.BASH_2: 1.3,
}
## Tempos em segundos do clipe: quando o golpe acerta, a partir de quando o próximo golpe
## pode cortar a volta à guarda (e as pernas de um chute ficam livres para andar), e quando o
## clipe acaba.
const STRIKE_SECONDS_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 0.21,
	Move.CROSS: 0.29,
	Move.HOOK: 0.2,
	Move.UPPERCUT: 0.23,
	Move.FRONT_KICK: 0.36,
	Move.ROUNDHOUSE_KICK: 0.35,
	Move.SIDE_KICK: 0.4,
	Move.FLYING_FRONT_KICK: 0.36,
	Move.FLYING_ROUNDHOUSE_KICK: 0.35,
	Move.FLYING_SIDE_KICK: 0.4,
	# O quadro em que a lâmina cruza o alvo à frente (tools_src/sword_moves.py, STRIKE_FRAMES); no
	# mergulho, do KayKit, o pico de velocidade da ponta.
	Move.SLASH_DIAGONAL: 0.27,
	Move.SLASH_HORIZONTAL: 0.23,
	Move.SLASH_CHOP: 0.4,
	Move.SLASH_PLUNGE: 0.73,
	# Os cortes de duas mãos (tools_src/sword_holds.py, STRIKE_FRAMES): quadros do clipe a 30 por
	# segundo, mais lentos que os de uma mão.
	Move.GREAT_DIAGONAL: 12.0 / 30.0,
	Move.GREAT_HORIZONTAL: 10.0 / 30.0,
	Move.GREAT_CHOP: 16.0 / 30.0,
	# The heavy cuts strike a second after they start (STRIKE_FRAMES of the same two files).
	Move.SLASH_HEAVY: 30.0 / 30.0,
	Move.GREAT_HEAVY: 31.0 / 30.0,
	Move.SLASH_SMASH: 13.0 / 30.0,
	Move.GREAT_SMASH: 17.0 / 30.0,
	Move.THRUST: 8.0 / 30.0,
	Move.THRUST_LONG: 10.0 / 30.0,
	Move.GREAT_THRUST: 10.5 / 30.0,
	Move.GREAT_THRUST_LONG: 12.0 / 30.0,
	Move.SLASH_RUNNING: 12.0 / 30.0,
	Move.GREAT_RUNNING: 12.0 / 30.0,
	Move.BASH_1: 0.21,
	Move.BASH_2: 0.29,
	Move.BASH_HEAVY: 30.0 / 30.0,
	# STRIKE_FRAMES, CHAIN_FRAMES and the clip lengths of tools_src/weapon_moves.py.
	Move.SLASH_RISING: 8.0 / 30.0,
	Move.SLASH_CHOP_HIGH: 10.0 / 30.0,
	Move.STAB_QUICK: 6.0 / 30.0,
	Move.SLICE: 7.0 / 30.0,
	Move.SMASH_SIDE: 11.0 / 30.0,
	Move.THRUST_HEAVY: 30.0 / 30.0,
	Move.SMASH_HEAVY: 30.0 / 30.0,
	Move.SLASH_ROLL: 8.0 / 30.0,
}
const CHAIN_SECONDS_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 0.36,
	Move.CROSS: 0.46,
	Move.HOOK: 0.34,
	Move.UPPERCUT: 0.38,
	Move.FRONT_KICK: 0.56,
	Move.ROUNDHOUSE_KICK: 0.6,
	Move.SIDE_KICK: 0.66,
	# O chute voador só solta as pernas com o pé de volta no chão.
	Move.FLYING_FRONT_KICK: 0.62,
	Move.FLYING_ROUNDHOUSE_KICK: 0.68,
	Move.FLYING_SIDE_KICK: 0.74,
	# Fim da continuação segurada (CHAIN_FRAMES): o corte seguinte começa nessa mesma pose. O combo
	# de três dura o mesmo que antes (2,07 s), para a luta não mudar de dificuldade.
	Move.SLASH_DIAGONAL: 0.6,
	Move.SLASH_HORIZONTAL: 0.57,
	Move.SLASH_CHOP: 0.9,
	Move.SLASH_PLUNGE: 0.95,
	# GREAT_CHAIN_FRAMES de tools_src/sword_holds.py.
	Move.GREAT_DIAGONAL: 23.0 / 30.0,
	Move.GREAT_HORIZONTAL: 21.0 / 30.0,
	Move.GREAT_CHOP: 31.0 / 30.0,
	Move.SLASH_HEAVY: 46.0 / 30.0,
	Move.GREAT_HEAVY: 48.0 / 30.0,
	Move.SLASH_SMASH: 28.0 / 30.0,
	Move.GREAT_SMASH: 32.0 / 30.0,
	Move.THRUST: 16.0 / 30.0,
	Move.THRUST_LONG: 20.0 / 30.0,
	Move.GREAT_THRUST: 20.0 / 30.0,
	Move.GREAT_THRUST_LONG: 24.0 / 30.0,
	Move.SLASH_RUNNING: 27.0 / 30.0,
	Move.GREAT_RUNNING: 26.0 / 30.0,
	Move.BASH_1: 0.36,
	Move.BASH_2: 0.46,
	Move.BASH_HEAVY: 46.0 / 30.0,
	Move.SLASH_RISING: 18.0 / 30.0,
	Move.SLASH_CHOP_HIGH: 25.0 / 30.0,
	Move.STAB_QUICK: 13.0 / 30.0,
	Move.SLICE: 15.0 / 30.0,
	Move.SMASH_SIDE: 24.0 / 30.0,
	Move.THRUST_HEAVY: 46.0 / 30.0,
	Move.SMASH_HEAVY: 46.0 / 30.0,
	Move.SLASH_ROLL: 19.0 / 30.0,
}
const LENGTH_SECONDS_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 0.87,
	Move.CROSS: 1.0,
	Move.HOOK: 0.62,
	Move.UPPERCUT: 0.7,
	Move.FRONT_KICK: 0.9,
	Move.ROUNDHOUSE_KICK: 1.0,
	Move.SIDE_KICK: 1.05,
	Move.FLYING_FRONT_KICK: 0.9,
	Move.FLYING_ROUNDHOUSE_KICK: 1.0,
	Move.FLYING_SIDE_KICK: 1.05,
	Move.SLASH_DIAGONAL: 0.9,
	Move.SLASH_HORIZONTAL: 0.87,
	Move.SLASH_CHOP: 1.27,
	Move.SLASH_PLUNGE: 1.33,
	Move.GREAT_DIAGONAL: 34.0 / 30.0,
	Move.GREAT_HORIZONTAL: 30.0 / 30.0,
	Move.GREAT_CHOP: 44.0 / 30.0,
	Move.SLASH_HEAVY: 60.0 / 30.0,
	Move.GREAT_HEAVY: 62.0 / 30.0,
	Move.SLASH_SMASH: 39.0 / 30.0,
	Move.GREAT_SMASH: 45.0 / 30.0,
	Move.THRUST: 26.0 / 30.0,
	Move.THRUST_LONG: 32.0 / 30.0,
	Move.GREAT_THRUST: 32.0 / 30.0,
	Move.GREAT_THRUST_LONG: 38.0 / 30.0,
	Move.SLASH_RUNNING: 38.0 / 30.0,
	Move.GREAT_RUNNING: 38.0 / 30.0,
	Move.BASH_1: 0.87,
	Move.BASH_2: 1.0,
	Move.BASH_HEAVY: 60.0 / 30.0,
	Move.SLASH_RISING: 28.0 / 30.0,
	Move.SLASH_CHOP_HIGH: 36.0 / 30.0,
	Move.STAB_QUICK: 23.0 / 30.0,
	Move.SLICE: 24.0 / 30.0,
	Move.SMASH_SIDE: 36.0 / 30.0,
	Move.THRUST_HEAVY: 60.0 / 30.0,
	Move.SMASH_HEAVY: 60.0 / 30.0,
	Move.SLASH_ROLL: 30.0 / 30.0,
}
## Energia que cada golpe leva ao cenário (Destruction): soco e chute quebram madeira, nunca pedra;
## o chute voador leva o peso do corpo todo e arrebenta até porta de tábua grossa.
const ENERGY_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 30.0,
	Move.CROSS: 36.0,
	Move.HOOK: 42.0,
	Move.UPPERCUT: 44.0,
	Move.FRONT_KICK: 55.0,
	Move.ROUNDHOUSE_KICK: 60.0,
	Move.SIDE_KICK: 65.0,
	Move.FLYING_FRONT_KICK: 95.0,
	Move.FLYING_ROUNDHOUSE_KICK: 100.0,
	Move.FLYING_SIDE_KICK: 110.0,
	# A espada curta de começo corta tábua; o golpe de cima, com o peso do corpo, racha mais, e o
	# mergulho leva o corpo todo caindo.
	Move.SLASH_DIAGONAL: 50.0,
	Move.SLASH_HORIZONTAL: 55.0,
	Move.SLASH_CHOP: 75.0,
	Move.SLASH_PLUNGE: 100.0,
	# Com as duas mãos o corpo todo entra no corte (e grip_power ainda multiplica).
	Move.GREAT_DIAGONAL: 58.0,
	Move.GREAT_HORIZONTAL: 64.0,
	Move.GREAT_CHOP: 88.0,
	# HEAVY_POWER times the mean light cut of the grip (60 with one hand, 70 with two).
	Move.SLASH_HEAVY: 60.0 * HEAVY_POWER,
	Move.GREAT_HEAVY: 70.0 * HEAVY_POWER,
	Move.SLASH_SMASH: 75.0,
	Move.GREAT_SMASH: 88.0,
	Move.THRUST: 48.0,
	Move.THRUST_LONG: 58.0,
	Move.GREAT_THRUST: 56.0,
	Move.GREAT_THRUST_LONG: 68.0,
	Move.SLASH_RUNNING: 70.0,
	Move.GREAT_RUNNING: 82.0,
	Move.BASH_1: 30.0,
	Move.BASH_2: 36.0,
	Move.BASH_HEAVY: 30.0 * HEAVY_POWER,
	Move.SLASH_RISING: 58.0,
	Move.SLASH_CHOP_HIGH: 75.0,
	Move.STAB_QUICK: 42.0,
	Move.SLICE: 46.0,
	Move.SMASH_SIDE: 66.0,
	Move.THRUST_HEAVY: 50.0 * HEAVY_POWER,
	Move.SMASH_HEAVY: 68.0 * HEAVY_POWER,
	Move.SLASH_ROLL: 60.0,
}
## Estamina de cada golpe (o voador leva o corpo todo e cansa mais).
const STAMINA_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 6.0,
	Move.CROSS: 6.0,
	Move.HOOK: 7.0,
	Move.UPPERCUT: 7.0,
	Move.FRONT_KICK: 10.0,
	Move.ROUNDHOUSE_KICK: 10.0,
	Move.SIDE_KICK: 11.0,
	Move.FLYING_FRONT_KICK: 14.0,
	Move.FLYING_ROUNDHOUSE_KICK: 14.0,
	Move.FLYING_SIDE_KICK: 15.0,
	Move.SLASH_DIAGONAL: 8.0,
	Move.SLASH_HORIZONTAL: 9.0,
	Move.SLASH_CHOP: 12.0,
	Move.SLASH_PLUNGE: 16.0,
	Move.GREAT_DIAGONAL: 10.0,
	Move.GREAT_HORIZONTAL: 11.0,
	Move.GREAT_CHOP: 15.0,
	Move.SLASH_HEAVY: 18.0,
	Move.GREAT_HEAVY: 22.0,
	Move.SLASH_SMASH: 12.0,
	Move.GREAT_SMASH: 15.0,
	Move.THRUST: 8.0,
	Move.THRUST_LONG: 10.0,
	Move.GREAT_THRUST: 10.0,
	Move.GREAT_THRUST_LONG: 12.0,
	Move.SLASH_RUNNING: 12.0,
	Move.GREAT_RUNNING: 15.0,
	Move.BASH_1: 6.0,
	Move.BASH_2: 6.0,
	Move.BASH_HEAVY: 18.0,
	Move.SLASH_RISING: 9.0,
	Move.SLASH_CHOP_HIGH: 12.0,
	Move.STAB_QUICK: 6.0,
	Move.SLICE: 7.0,
	Move.SMASH_SIDE: 11.0,
	Move.THRUST_HEAVY: 16.0,
	Move.SMASH_HEAVY: 20.0,
	Move.SLASH_ROLL: 10.0,
}
