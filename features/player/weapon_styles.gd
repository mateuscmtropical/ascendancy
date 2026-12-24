class_name WeaponStyles
extends RefCounted
## Estilo de postura em duas mãos por arma: espadas ficam na guarda média à frente do peito
## (clipes melee/*_2H); clava, machado e maça são armas pesadas/contundentes (HEAVY), preparadas
## para clipes próprios apoiados no ombro (melee/*_Heavy_2H, heavy_holds.py). Enquanto um clipe
## pesado não existir no melee.glb, a resolução cai para o clipe padrão da pegada.

enum Style { STANDARD, HEAVY }

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const MELEE_PREFIX: String = "melee/"
const STYLE_BY_WEAPON: Dictionary[String, Style] = {
	"clava": Style.HEAVY,
	"machado": Style.HEAVY,
	"maca": Style.HEAVY,
	"machado_do_rei": Style.HEAVY,
	"clava_da_presa": Style.HEAVY,
	"marreta_do_capataz": Style.HEAVY,
}
const HEAVY_STANCE_CLIPS: Dictionary[StringName, StringName] = {
	&"combat/Fight_Idle": &"melee/Guard_Heavy_2H",
	&"ual1/Idle": &"melee/Idle_Heavy_2H",
	&"ual1/Walk": &"melee/Walk_Heavy_2H",
	&"ual1/Jog_Fwd": &"melee/Run_Heavy_2H",
	&"ual1/Sprint": &"melee/Sprint_Heavy_2H",
	&"combat/Jump_Air": &"melee/Jump_Air_Heavy_2H",
	&"ual1/Jump_Land": &"melee/Jump_Land_Heavy_2H",
}
const HEAVY_MOVE_CLIPS: Dictionary[FighterMoves.Move, StringName] = {
	FighterMoves.Move.GREAT_SMASH: &"melee/Heavy_Smash_2H",
	FighterMoves.Move.GREAT_DIAGONAL: &"melee/Heavy_Diagonal_2H",
	FighterMoves.Move.GREAT_HORIZONTAL: &"melee/Heavy_Sweep_2H",
	FighterMoves.Move.GREAT_CHOP: &"melee/Heavy_Overhead_2H",
	FighterMoves.Move.GREAT_HEAVY: &"melee/Heavy_Charged_2H",
	FighterMoves.Move.GREAT_RUNNING: &"melee/Heavy_Run_2H",
	FighterMoves.Move.SLASH_PLUNGE: &"melee/Jump_Chop_Heavy_2H",
	FighterMoves.Move.GREAT_RISING: &"melee/Heavy_Rising_2H",
	FighterMoves.Move.GREAT_CHOP_HIGH: &"melee/Heavy_Chop_High_2H",
	FighterMoves.Move.GREAT_SMASH_SIDE: &"melee/Heavy_Side_2H",
	FighterMoves.Move.GREAT_ROLL: &"melee/Heavy_Roll_2H",
}
const STANCE_CLIPS_BY_STYLE: Dictionary[Style, Dictionary] = {
	Style.STANDARD: {},
	Style.HEAVY: HEAVY_STANCE_CLIPS,
}
const MOVE_CLIPS_BY_STYLE: Dictionary[Style, Dictionary] = {
	Style.STANDARD: {},
	Style.HEAVY: HEAVY_MOVE_CLIPS,
}


## O estilo de duas mãos da arma equipada (STANDARD para espadas, adaga, lança ou vazio).
static func style_of(weapon_name: String) -> Style:
	return STYLE_BY_WEAPON.get(weapon_name, Style.STANDARD)


## Verdadeiro se `clip` (formato "melee/Nome") já existe no melee.glb atual.
static func has_melee_clip(clip: StringName) -> bool:
	var clip_text: String = String(clip)

	if not clip_text.begins_with(MELEE_PREFIX):
		return false

	return MELEE_LIBRARY.has_animation(StringName(clip_text.trim_prefix(MELEE_PREFIX)))


## O clipe de postura em duas mãos para `weapon_name`, caindo em `fallback` se o clipe do estilo
## ainda não estiver assado na biblioteca.
static func stance_clip(
	weapon_name: String,
	animation: StringName,
	fallback: StringName,
	has_clip: Callable = Callable()
) -> StringName:
	var style: Style = style_of(weapon_name)
	var candidate: StringName = STANCE_CLIPS_BY_STYLE[style].get(animation, &"")
	var check: Callable = has_clip if has_clip.is_valid() else WeaponStyles.has_melee_clip

	if candidate != &"" and check.call(candidate):
		return candidate

	return fallback


## Os clipes de golpe em duas mãos do estilo de `weapon_name` que já existem na biblioteca.
static func move_clips(
	weapon_name: String, has_clip: Callable = Callable()
) -> Dictionary[FighterMoves.Move, StringName]:
	var style: Style = style_of(weapon_name)
	var table: Dictionary = MOVE_CLIPS_BY_STYLE[style]
	var check: Callable = has_clip if has_clip.is_valid() else WeaponStyles.has_melee_clip
	var resolved: Dictionary[FighterMoves.Move, StringName] = {}

	for move: FighterMoves.Move in table:
		var candidate: StringName = table[move]

		if check.call(candidate):
			resolved[move] = candidate

	return resolved


## Clipes de estilo já presentes na biblioteca (usado por WeaponPoses.every_clip).
static func available_clips(has_clip: Callable = Callable()) -> Array[StringName]:
	var check: Callable = has_clip if has_clip.is_valid() else WeaponStyles.has_melee_clip
	var candidates: Array[StringName] = []
	var clips: Array[StringName] = []

	candidates.append_array(HEAVY_STANCE_CLIPS.values())
	candidates.append_array(HEAVY_MOVE_CLIPS.values())

	for candidate in candidates:
		if check.call(candidate):
			clips.append(candidate)

	return clips
