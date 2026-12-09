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
}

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
}
const FLYING_BY_KICK: Dictionary[Move, Move] = {
	Move.FRONT_KICK: Move.FLYING_FRONT_KICK,
	Move.ROUNDHOUSE_KICK: Move.FLYING_ROUNDHOUSE_KICK,
	Move.SIDE_KICK: Move.FLYING_SIDE_KICK,
}
const ANIMATION_BY_MOVE: Dictionary[Move, StringName] = {
	Move.JAB: &"ual1/Punch_Jab",
	Move.CROSS: &"ual1/Punch_Cross",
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
}
## Os socos da biblioteca são lentos para um combo; os clipes próprios já saem no tempo certo.
const ANIMATION_SPEED_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 1.3,
	Move.CROSS: 1.3,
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
}
