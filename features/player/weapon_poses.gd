class_name WeaponPoses
extends RefCounted
## Que clipe o corpo armado toca em cada pegada (WeaponHands pergunta; os clipes são os de
## melee.glb, escritos por tools_src/sword_moves.py e tools_src/sword_holds.py):
## - SHIELD: espada e broquel, o braço esquerdo atrás do escudo;
## - FREE: espada só numa mão, o braço esquerdo solto (balança no passo, nunca parado no peito
##   como se houvesse escudo);
## - TWO_HAND: as duas mãos no cabo, parado, andando, correndo, pulando, rolando e golpeando.
## Uma tabela explícita por pegada: clipe que não está na tabela fica como veio.
## tests/unit/test_weapon_poses.gd confere que todo clipe citado aqui existe no melee.glb.

## SHIELD_ONLY: só o escudo, a direita solta para socar; SHIELD_TWO_HAND: o escudo nas duas mãos
## (WeaponHands, E + clique direito). Os clipes delas são os de SHIELD até os próprios chegarem.
## DUAL: a weapon in the left hand, alone or with one in the right (P50).
enum Hold { SHIELD, FREE, TWO_HAND, SHIELD_ONLY, SHIELD_TWO_HAND, DUAL }

## Quanto o corte ganha com as duas mãos no cabo (UnarmedFighter.grip_power).
const TWO_HAND_POWER: float = 1.3
const STANCE_CLIPS_BY_HOLD: Dictionary[Hold, Dictionary] = {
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
	# No ar e no pouso as mãos também não largam o cabo.
	Hold.TWO_HAND:
	{
		&"combat/Fight_Idle": &"melee/Sword_Idle_2H",
		&"ual1/Idle": &"melee/Idle_Armed_2H",
		&"ual1/Walk": &"melee/Walk_Armed_2H",
		&"ual1/Jog_Fwd": &"melee/Run_Armed_2H",
		&"ual1/Sprint": &"melee/Sprint_Armed_2H",
		&"combat/Jump_Air": &"melee/Jump_Air_2H",
		&"ual1/Jump_Land": &"melee/Jump_Land_2H",
	},
	# The two holds of the buckler without a sword have their tables in ShieldPoses.
	Hold.SHIELD_ONLY: ShieldPoses.ONLY_STANCE_CLIPS,
	Hold.SHIELD_TWO_HAND: ShieldPoses.TWO_HAND_STANCE_CLIPS,
	# What changes with the weapons and with a locked enemy, HandGear.stance_clip asks there.
	Hold.DUAL: TwinPoses.STANCE_CLIPS,
}
## De escudo erguido as pernas andam e correm como sempre (o passo agachado parecia esgueirar);
## só o tronco segura a guarda.
const BLOCK_CLIP_BY_ANIMATION: Dictionary[StringName, StringName] = {
	&"ual1/Walk": &"melee/Block_Walk",
	&"ual1/Jog_Fwd": &"melee/Block_Run",
}
## Escudo erguido cobrindo peito e queixo, cotovelo colado, espada recolhida e joelhos dobrados.
const BLOCK_ANIMATION: StringName = &"melee/Blocking"
## Os golpes que trocam de clipe com a pegada (UnarmedFighter.clip_by_move). Os três cortes de
## duas mãos são golpes à parte (FighterMoves.GREAT_CHAIN_BY_MOVESET), com clipes só deles.
const MOVE_CLIPS_BY_HOLD: Dictionary[Hold, Dictionary] = {
	Hold.SHIELD: {},
	Hold.FREE:
	{
		FighterMoves.Move.SLASH_DIAGONAL: &"melee/Slash_Diagonal_Free",
		FighterMoves.Move.SLASH_HORIZONTAL: &"melee/Slash_Horizontal_Free",
		FighterMoves.Move.SLASH_CHOP: &"melee/Chop_Free",
		FighterMoves.Move.SLASH_PLUNGE: &"melee/Jump_Chop_Free",
		FighterMoves.Move.SLASH_HEAVY: &"melee/Heavy_Slash_Free",
		FighterMoves.Move.SLASH_SMASH: &"melee/Smash_Free",
		FighterMoves.Move.THRUST: &"melee/Thrust_Free",
		FighterMoves.Move.THRUST_LONG: &"melee/Thrust_Long_Free",
		FighterMoves.Move.SLASH_RUNNING: &"melee/Run_Slash_Free",
		FighterMoves.Move.SLASH_RISING: &"melee/Slash_Rising_Free",
		FighterMoves.Move.SLASH_CHOP_HIGH: &"melee/Chop_High_Free",
		FighterMoves.Move.STAB_QUICK: &"melee/Stab_Quick_Free",
		FighterMoves.Move.SLICE: &"melee/Slice_Free",
		FighterMoves.Move.SMASH_SIDE: &"melee/Smash_Side_Free",
		FighterMoves.Move.THRUST_HEAVY: &"melee/Heavy_Thrust_Free",
		FighterMoves.Move.SMASH_HEAVY: &"melee/Heavy_Smash_Free",
		FighterMoves.Move.SLASH_ROLL: &"melee/Roll_Slash_Free",
		FighterMoves.Move.THRUST_RUNNING: &"melee/Thrust_Long_Free",
		FighterMoves.Move.BACKHAND_FALL: &"links/Backhand_Fall_Free",
		FighterMoves.Move.LOW_SWEEP: &"links/Low_Sweep_Free",
		FighterMoves.Move.TURNING_CUT: &"links/Turning_Cut_Free",
		FighterMoves.Move.DRIVING_THRUST: &"links/Driving_Thrust_Free",
		FighterMoves.Move.SNAP_DOWN: &"links/Snap_Down_Free",
		FighterMoves.Move.SNAP_UP: &"links/Snap_Up_Free",
		FighterMoves.Move.ROUND_CUT: &"links/Round_Cut_Free",
		FighterMoves.Move.FALLING_BACKHAND: &"links/Falling_Backhand_Free",
	},
	Hold.TWO_HAND:
	{
		FighterMoves.Move.SLASH_PLUNGE: &"melee/Jump_Chop_2H",
	},
	Hold.SHIELD_ONLY: ShieldPoses.ONLY_MOVE_CLIPS,
	Hold.SHIELD_TWO_HAND: {},
	# the right hand striking alone: the left weapon waits low at his side (tools_src/twin_solo.py)
	Hold.DUAL:
	{
		FighterMoves.Move.SLASH_DIAGONAL: &"twin_solo/Slash_Diagonal_Dual",
		FighterMoves.Move.SLASH_HORIZONTAL: &"twin_solo/Slash_Horizontal_Dual",
		FighterMoves.Move.SLASH_CHOP: &"twin_solo/Chop_Dual",
		FighterMoves.Move.SLASH_HEAVY: &"twin_solo/Heavy_Slash_Dual",
		FighterMoves.Move.SLASH_SMASH: &"twin_solo/Smash_Dual",
		FighterMoves.Move.THRUST: &"twin_solo/Thrust_Dual",
		FighterMoves.Move.THRUST_LONG: &"twin_solo/Thrust_Long_Dual",
		FighterMoves.Move.SLASH_RUNNING: &"twin_solo/Run_Slash_Dual",
		FighterMoves.Move.SLASH_RISING: &"twin_solo/Slash_Rising_Dual",
		FighterMoves.Move.SLASH_CHOP_HIGH: &"twin_solo/Chop_High_Dual",
		FighterMoves.Move.STAB_QUICK: &"twin_solo/Stab_Quick_Dual",
		FighterMoves.Move.SLICE: &"twin_solo/Slice_Dual",
		FighterMoves.Move.SMASH_SIDE: &"twin_solo/Smash_Side_Dual",
		FighterMoves.Move.THRUST_HEAVY: &"twin_solo/Heavy_Thrust_Dual",
		FighterMoves.Move.SMASH_HEAVY: &"twin_solo/Heavy_Smash_Dual",
		FighterMoves.Move.SLASH_ROLL: &"twin_solo/Roll_Slash_Dual",
		FighterMoves.Move.THRUST_RUNNING: &"twin_solo/Thrust_Long_Dual",
		FighterMoves.Move.BACKHAND_FALL: &"links/Backhand_Fall_Dual",
		FighterMoves.Move.LOW_SWEEP: &"links/Low_Sweep_Dual",
		FighterMoves.Move.TURNING_CUT: &"links/Turning_Cut_Dual",
		FighterMoves.Move.DRIVING_THRUST: &"links/Driving_Thrust_Dual",
		FighterMoves.Move.SNAP_DOWN: &"links/Snap_Down_Dual",
		FighterMoves.Move.SNAP_UP: &"links/Snap_Up_Dual",
		FighterMoves.Move.ROUND_CUT: &"links/Round_Cut_Dual",
		FighterMoves.Move.FALLING_BACKHAND: &"links/Falling_Backhand_Dual",
	},
}
## The dash with the hands on what they hold (tools_src/hero_dash.py).
const ROLL_BY_HOLD: Dictionary[Hold, StringName] = {
	Hold.SHIELD: &"dash/Dash_Armed",
	Hold.FREE: &"dash/Dash_Armed_Free",
	Hold.TWO_HAND: &"dash/Dash_Armed_2H",
	Hold.SHIELD_ONLY: &"dash/Dash_Armed",
	Hold.SHIELD_TWO_HAND: &"dash/Dash_Shield_2H",
	Hold.DUAL: TwinPoses.DASH,
}
## O tranco de quem leva um golpe (só no tronco).
const HIT_BY_HOLD: Dictionary[Hold, StringName] = {
	Hold.SHIELD: &"melee/Hit",
	Hold.FREE: &"melee/Hit_Free",
	Hold.TWO_HAND: &"melee/Hit_2H",
	Hold.SHIELD_ONLY: &"melee/Hit",
	Hold.SHIELD_TWO_HAND: &"melee/Hit",
	Hold.DUAL: TwinPoses.HIT,
}
## Sacar e guardar: sem escudo a mão esquerda começa e acaba solta ao lado do corpo. Quem guarda
## com as duas mãos no cabo solta a esquerda no começo do mesmo clipe de mão livre.
const DRAW_BY_HOLD: Dictionary[Hold, StringName] = {
	Hold.SHIELD: &"melee/Draw",
	Hold.FREE: &"melee/Draw_Free",
	Hold.TWO_HAND: &"melee/Draw_Free",
	Hold.SHIELD_ONLY: ShieldPoses.ONLY_DRAW,
	Hold.SHIELD_TWO_HAND: ShieldPoses.ONLY_DRAW,
	Hold.DUAL: TwinPoses.DRAW,
}
const SHEATHE_BY_HOLD: Dictionary[Hold, StringName] = {
	Hold.SHIELD: &"melee/Sheathe",
	Hold.FREE: &"melee/Sheathe_Free",
	Hold.TWO_HAND: &"melee/Sheathe_Free",
	Hold.SHIELD_ONLY: ShieldPoses.ONLY_SHEATHE,
	Hold.SHIELD_TWO_HAND: ShieldPoses.ONLY_SHEATHE,
	Hold.DUAL: TwinPoses.SHEATHE,
}
## Ritmo do clipe do pouso (WeaponHands.land_on) e onde ele entra (s): no ritmo da biblioteca o
## boneco ficava agachado quase sentado por uns 0,4 s depois de um pulo parado, mais pesado que o
## próprio pulo (comparação A21). Entrando já perto do fundo do clipe, os joelhos dobram o
## mesmo de antes (~0,3 m), mas em ~0,1 s (MotionTuning.landing_blend), e o corpo sobe logo. Só a
## pose: o pouso não segura o controle. Números do Claude, o dono não escolheu.
const LAND_SPEED: float = 1.7
const LAND_AT: float = 0.2
## O instante do clipe em que a mão pega o cabo e a arma troca de lugar (GRAB_FRAMES de
## tools_src/sword_moves.py, a 30 quadros por segundo); o mesmo em toda pegada.
const DRAW_GRAB_SECONDS: float = 9.0 / 30.0
const SHEATHE_GRAB_SECONDS: float = 14.0 / 30.0
## Pela arma que vem à mão (true) ou que é guardada.
const GRAB_SECONDS_BY_ARMING: Dictionary[bool, float] = {
	true: DRAW_GRAB_SECONDS, false: SHEATHE_GRAB_SECONDS
}
## Trocar a pegada com as duas armas de fora: só a arma que muda de lugar faz o gesto (o outro
## braço fica no descanso). A chave diz se ela sai da mão; o instante da troca é o de guardar
## ou o de sacar.
const SHIELD_GRIP_CLIPS: Dictionary[bool, StringName] = {
	true: &"melee/Shield_Away", false: &"melee/Shield_Out"
}
const SWORD_GRIP_CLIPS: Dictionary[bool, StringName] = {
	true: &"melee/Sword_Away", false: &"melee/Sword_Out"
}
const GRAB_SECONDS_BY_GRIP_CLIP: Dictionary[StringName, float] = {
	&"melee/Shield_Away": SHEATHE_GRAB_SECONDS,
	&"melee/Shield_Out": DRAW_GRAB_SECONDS,
	&"melee/Sword_Away": SHEATHE_GRAB_SECONDS,
	&"melee/Sword_Out": DRAW_GRAB_SECONDS,
}


## A pegada de quem está armado: uma arma nas duas mãos, as duas juntas ou uma delas sozinha.
static func hold_of(
	has_sword: bool,
	has_shield: bool,
	is_two_handed: bool,
	is_shield_two_handed: bool,
	has_off_blade: bool = false
) -> Hold:
	if is_shield_two_handed:
		return Hold.SHIELD_TWO_HAND

	if is_two_handed:
		return Hold.TWO_HAND

	if has_off_blade:
		return Hold.DUAL

	if not has_sword:
		return Hold.SHIELD_ONLY

	return Hold.SHIELD if has_shield else Hold.FREE


## O clipe de postura (parado, passo, pulo) na pegada; o que a tabela não troca fica como veio.
## Em duas mãos, armas pesadas (WeaponStyles) usam o clipe próprio se ele existir no melee.glb.
static func stance_clip(hold: Hold, animation: StringName, weapon_name: String = "") -> StringName:
	var fallback: StringName = STANCE_CLIPS_BY_HOLD[hold].get(animation, animation)

	if hold == Hold.TWO_HAND and weapon_name != "":
		return WeaponStyles.stance_clip(weapon_name, animation, fallback)

	return fallback


## Os clipes de golpe da pegada; em duas mãos, sobrepõe os do estilo da arma se existirem, e com a
## espada numa mão só os dos três combos dela (SwordFlow).
static func move_clips(
	hold: Hold, weapon_name: String = "", moveset: FighterMoves.Moveset = FighterMoves.Moveset.CUT
) -> Dictionary[FighterMoves.Move, StringName]:
	var clips: Dictionary[FighterMoves.Move, StringName] = {}

	clips.assign(MOVE_CLIPS_BY_HOLD[hold])

	if hold == Hold.TWO_HAND and weapon_name != "":
		clips.merge(WeaponStyles.move_clips(weapon_name), true)

	clips.merge(BackPoses.move_clips(hold, weapon_name), true)
	clips.merge(SwordFlow.move_clips(hold, weapon_name, moveset), true)
	clips.merge(GreatFlow.move_clips(hold, weapon_name), true)

	return clips


## Todo clipe de melee.glb que alguma pegada pode pedir (para os testes conferirem que existem).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = [BLOCK_ANIMATION]
	var tables: Array[Dictionary] = [
		BLOCK_CLIP_BY_ANIMATION,
		ROLL_BY_HOLD,
		HIT_BY_HOLD,
		DRAW_BY_HOLD,
		SHEATHE_BY_HOLD,
		SHIELD_GRIP_CLIPS,
		SWORD_GRIP_CLIPS
	]

	tables.append_array(STANCE_CLIPS_BY_HOLD.values())
	tables.append_array(MOVE_CLIPS_BY_HOLD.values())

	for table in tables:
		clips.append_array(table.values())

	clips.append_array(WeaponStyles.available_clips())
	clips.append_array(BackPoses.every_clip())
	clips.append_array(SwordFlow.every_clip())
	clips.append_array(TwinFlow.every_clip())
	clips.append_array(TwinPoses.every_clip())
	clips.append_array(GreatFlow.every_clip())
	clips.append_array(GreatPoses.every_clip())

	return clips


## The gesture that takes the weapons (true) or puts them away.
static func switch_clip(hold: Hold, should_arm: bool) -> StringName:
	return DRAW_BY_HOLD[hold] if should_arm else SHEATHE_BY_HOLD[hold]


## O clipe da troca de pegada, ou vazio se nenhuma arma muda de lugar. Mudando as duas, o gesto é
## o do escudo.
static func grip_clip(
	is_sword_moving: bool, is_sword_leaving: bool, is_shield_moving: bool, is_shield_leaving: bool
) -> StringName:
	if is_shield_moving:
		return SHIELD_GRIP_CLIPS[is_shield_leaving]

	return SWORD_GRIP_CLIPS[is_sword_leaving] if is_sword_moving else &""
