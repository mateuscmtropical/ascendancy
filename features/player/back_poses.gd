class_name BackPoses
extends RefCounted
## O que muda no corpo com uma espada grande demais para a cintura (WeaponMounts.BACK_WEAPONS):
## sacar e guardar por cima do ombro direito, como as espadas colossais do Elden Ring, e os golpes
## cuja ponta entrava no chão com uma lâmina deste tamanho. Os clipes são os de greatsword.glb,
## escritos por tools_src/greatsword_moves.py; WeaponPoses e WeaponHands perguntam aqui.

const PREFIX: String = "great/"
## O gesto da cintura e o que fica no lugar dele. Cada um foi assado uma vez para cada distância
## (cm, o número no fim do nome) a que a capa e o escudo afastam a espada das costas: a mão chega
## no cabo em todas.
const GESTURES: Dictionary[StringName, String] = {
	&"twin/Draw": "great/Draw_Free_%d",
	&"twin/Sheathe": "great/Sheathe_Free_%d",
	&"melee/Draw": "great/Draw_%d",
	&"melee/Sheathe": "great/Sheathe_%d",
	&"melee/Draw_Free": "great/Draw_Free_%d",
	&"melee/Sheathe_Free": "great/Sheathe_Free_%d",
	&"melee/Sword_Out": "great/Sword_Out_%d",
	&"melee/Sword_Away": "great/Sword_Away_%d",
}
const ROOMS_CM: Array[int] = [0, 6, 9, 15]
## Trocando a pegada o escudo está nas mãos: atrás da espada só há a capa.
const SHIELD_IN_HAND: Array[StringName] = [&"melee/Sword_Out", &"melee/Sword_Away"]
const ROOMS_WITHOUT_SHIELD_CM: Array[int] = [0, 6]
## O instante em que a mão pega ou solta o cabo (DRAW_GRAB e SHEATHE_GRAB de greatsword_moves.py):
## mais tarde que na cintura, o caminho é mais longo e a espada pesa. Números do Claude.
const DRAW_GRAB_SECONDS: float = 11.0 / 30.0
const SHEATHE_GRAB_SECONDS: float = 20.0 / 30.0
const GRAB_SECONDS: Dictionary[StringName, float] = {
	&"twin/Draw": DRAW_GRAB_SECONDS,
	&"twin/Sheathe": SHEATHE_GRAB_SECONDS,
	&"melee/Draw": DRAW_GRAB_SECONDS,
	&"melee/Draw_Free": DRAW_GRAB_SECONDS,
	&"melee/Sword_Out": DRAW_GRAB_SECONDS,
	&"melee/Sheathe": SHEATHE_GRAB_SECONDS,
	&"melee/Sheathe_Free": SHEATHE_GRAB_SECONDS,
	&"melee/Sword_Away": SHEATHE_GRAB_SECONDS,
}
const ONE_HAND_CLIPS: Dictionary[FighterMoves.Move, StringName] = {
	FighterMoves.Move.SLASH_RISING: &"great/Slash_Rising",
	FighterMoves.Move.SLASH_HEAVY: &"great/Heavy_Slash",
	FighterMoves.Move.SLASH_RUNNING: &"great/Run_Slash",
	FighterMoves.Move.SLASH_PLUNGE: &"great/Jump_Chop",
	FighterMoves.Move.BACKHAND_FALL: &"links/Backhand_Fall_Long",
	FighterMoves.Move.LOW_SWEEP: &"links/Low_Sweep_Long",
	FighterMoves.Move.FALLING_BACKHAND: &"links/Falling_Backhand_Long",
}
const MOVE_CLIPS_BY_HOLD: Dictionary[WeaponPoses.Hold, Dictionary] = {
	WeaponPoses.Hold.SHIELD: ONE_HAND_CLIPS,
	WeaponPoses.Hold.DUAL: ONE_HAND_CLIPS,
	WeaponPoses.Hold.FREE:
	{
		FighterMoves.Move.SLASH_RISING: &"great/Slash_Rising_Free",
		FighterMoves.Move.SLASH_HEAVY: &"great/Heavy_Slash_Free",
		FighterMoves.Move.SLASH_RUNNING: &"great/Run_Slash_Free",
		FighterMoves.Move.SLASH_PLUNGE: &"great/Jump_Chop_Free",
		FighterMoves.Move.BACKHAND_FALL: &"links/Backhand_Fall_Free_Long",
		FighterMoves.Move.LOW_SWEEP: &"links/Low_Sweep_Free_Long",
		FighterMoves.Move.FALLING_BACKHAND: &"links/Falling_Backhand_Free_Long",
	},
	WeaponPoses.Hold.TWO_HAND:
	{
		FighterMoves.Move.GREAT_DIAGONAL: &"great/Great_Diagonal",
		FighterMoves.Move.GREAT_HEAVY: &"great/Great_Heavy",
		FighterMoves.Move.GREAT_RUNNING: &"great/Great_Run_Slash",
		FighterMoves.Move.GREAT_ROLL: &"great/Great_Roll_Slash",
	},
}


## O gesto que toca no lugar de `clip` (o da cintura) com as armas de `gear` neste corpo.
static func gesture(clip: StringName, gear: HandGear, skeleton: Skeleton3D) -> StringName:
	var is_over_shield: bool = gear.has_shield() and not SHIELD_IN_HAND.has(clip)
	var room_cm: float = WeaponMounts.back_room(skeleton, is_over_shield) * 100.0

	if not _is_on_back(gear.main_weapon()) or not GESTURES.has(clip):
		return clip

	return StringName(GESTURES[clip] % _nearest_room(clip, room_cm))


## Quando a mão pega o cabo nesse gesto; `at_belt` é o instante do gesto da cintura.
static func grab_seconds(clip: StringName, gear: HandGear, at_belt: float) -> float:
	return GRAB_SECONDS.get(clip, at_belt) if _is_on_back(gear.main_weapon()) else at_belt


## Os golpes desta arma que têm clipe próprio na pegada.
static func move_clips(hold: WeaponPoses.Hold, weapon_name: String) -> Dictionary:
	return MOVE_CLIPS_BY_HOLD.get(hold, {}) if _is_on_back(weapon_name) else {}


## Todo clipe de greatsword.glb que o jogo pode pedir (para os testes conferirem que existem).
static func every_clip() -> Array[StringName]:
	var clips: Array[StringName] = []

	for clip in GESTURES:
		clips.append_array(
			_rooms_of(clip).map(
				func(room: int) -> StringName: return StringName(GESTURES[clip] % room)
			)
		)

	for table: Dictionary in MOVE_CLIPS_BY_HOLD.values():
		clips.append_array(table.values())

	return clips


static func _is_on_back(weapon_name: String) -> bool:
	return WeaponMounts.BACK_WEAPONS.has(weapon_name)


static func _rooms_of(clip: StringName) -> Array[int]:
	return ROOMS_WITHOUT_SHIELD_CM if SHIELD_IN_HAND.has(clip) else ROOMS_CM


static func _nearest_room(clip: StringName, room_cm: float) -> int:
	return _rooms_of(clip).reduce(
		func(nearest: int, room: int) -> int:
			return room if absf(room - room_cm) < absf(nearest - room_cm) else nearest
	)
