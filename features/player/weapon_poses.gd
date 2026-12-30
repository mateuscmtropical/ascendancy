class_name WeaponPoses
extends RefCounted
## Que clipe o corpo armado toca em cada pegada (Hold): espada e broquel, espada só numa mão (a
## esquerda livre) e as duas mãos no cabo. Uma tabela explícita por pegada: clipe que falta numa
## delas é erro de teste (tests/unit/test_weapon_poses.gd confere que todos existem no melee.glb),
## nunca um clipe de outra pegada tocado no lugar (o dono viu o herói correr "como se estivesse
## segurando o escudo, mesmo desequipado"). Os clipes saem de tools_src/sword_moves.py (escudo) e
## tools_src/sword_holds.py (*_Free e *_2H). WeaponHands diz a pegada de agora.

enum Hold { SHIELD, FREE, TWO_HANDS }

## Postura pedida pelo controlador -> clipe com a espada na mão.
const STANCE_BY_HOLD: Dictionary[Hold, Dictionary] = {
	Hold.SHIELD:
	{
		&"combat/Fight_Idle": &"melee/Sword_Idle",
		&"ual1/Idle": &"melee/Idle_Armed",
		&"ual1/Walk": &"melee/Walk_Armed",
		&"ual1/Jog_Fwd": &"melee/Run_Armed",
		&"ual1/Sprint": &"melee/Sprint_Armed",
	},
	Hold.FREE:
	{
		&"combat/Fight_Idle": &"melee/Sword_Idle_Free",
		&"ual1/Idle": &"melee/Idle_Armed_Free",
		&"ual1/Walk": &"melee/Walk_Armed_Free",
		&"ual1/Jog_Fwd": &"melee/Run_Armed_Free",
		&"ual1/Sprint": &"melee/Sprint_Armed_Free",
	},
	# As mãos não largam o cabo nem no ar nem no pouso.
	Hold.TWO_HANDS:
	{
		&"combat/Fight_Idle": &"melee/Sword_Idle_2H",
		&"ual1/Idle": &"melee/Idle_Armed_2H",
		&"ual1/Walk": &"melee/Walk_Armed_2H",
		&"ual1/Jog_Fwd": &"melee/Run_Armed_2H",
		&"ual1/Sprint": &"melee/Sprint_Armed_2H",
		&"combat/Jump_Air": &"melee/Jump_Air_2H",
		&"ual1/Jump_Land": &"melee/Jump_Land_2H",
	},
}
## De escudo erguido as pernas andam e correm como sempre (o passo agachado parecia esgueirar);
## só o tronco segura a guarda. Só existe com escudo.
const BLOCK_STANCE: Dictionary[StringName, StringName] = {
	&"ual1/Walk": &"melee/Block_Walk",
	&"ual1/Jog_Fwd": &"melee/Block_Run",
}
## O clipe de cada golpe da lâmina quando não é o do UnarmedFighter.ANIMATION_BY_MOVE (o de
## espada e broquel): os mesmos tempos, outro braço esquerdo. O combo de duas mãos são golpes
## próprios (Move.GREAT_*), já com o clipe deles.
const MOVE_BY_HOLD: Dictionary[Hold, Dictionary] = {
	Hold.SHIELD: {},
	Hold.FREE:
	{
		UnarmedFighter.Move.SLASH_DIAGONAL: &"melee/Slash_Diagonal_Free",
		UnarmedFighter.Move.SLASH_HORIZONTAL: &"melee/Slash_Horizontal_Free",
		UnarmedFighter.Move.SLASH_CHOP: &"melee/Chop_Free",
		UnarmedFighter.Move.SLASH_PLUNGE: &"melee/Jump_Chop_Free",
	},
	Hold.TWO_HANDS:
	{
		UnarmedFighter.Move.SLASH_PLUNGE: &"melee/Jump_Chop_2H",
	},
}
## O tranco de um golpe levado e a rolagem da esquiva.
const HIT_BY_HOLD: Dictionary[Hold, StringName] = {
	Hold.SHIELD: &"melee/Hit",
	Hold.FREE: &"melee/Hit_Free",
	Hold.TWO_HANDS: &"melee/Hit_2H",
}
const ROLL_BY_HOLD: Dictionary[Hold, StringName] = {
	Hold.SHIELD: &"melee/Roll_Armed",
	Hold.FREE: &"melee/Roll_Armed_Free",
	Hold.TWO_HANDS: &"melee/Roll_Armed_2H",
}


## O clipe da postura nesta pegada; a própria postura quando a espada não a muda.
static func stance_of(hold: Hold, animation: StringName, is_blocking: bool = false) -> StringName:
	var armed: StringName = STANCE_BY_HOLD[hold].get(animation, animation)

	return BLOCK_STANCE.get(animation, armed) if is_blocking and hold == Hold.SHIELD else armed


## Todo clipe que uma pegada pode pedir (para os testes conferirem que existem).
static func clips_of(hold: Hold) -> Array[StringName]:
	var clips: Array[StringName] = [HIT_BY_HOLD[hold], ROLL_BY_HOLD[hold]]

	clips.append_array(STANCE_BY_HOLD[hold].values())
	clips.append_array(MOVE_BY_HOLD[hold].values())

	return clips
