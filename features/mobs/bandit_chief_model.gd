class_name BanditChiefModel
extends BanditModel
## Body of the leader of a bandit camp (Creature.Species.BANDIT_CHIEF): the bandit's villager, a
## head taller, in stolen iron over blackened cloth, with a cape and the axe in one hand. The
## outline tells him from his men at a glance, as the boss of a camp in Zelda: Breath of the Wild.
## The pieces are the player's own (art/apparel), on the same skeleton. Claude's choice of clothes.

const PIECES: Array[StringName] = [
	&"elmo_ferro", &"peitoral_ferro", &"manoplas_ferro", &"grevas_ferro", &"capa_viagem"
]
const AXE: String = "machado"
const BLACK_CLOTH: Color = Color(0.2, 0.13, 0.13)
const FREE_CLIPS: Dictionary[StringName, StringName] = {
	&"Idle": &"melee/Sword_Idle_Free",
	&"Walk": &"melee/Walk_Armed_Free",
	&"Run": &"melee/Run_Armed_Free",
	&"Hit": &"melee/Hit_Free",
	&"Guard_Walk": &"melee/Walk_Armed_Free",
	&"Guard_Run": &"melee/Run_Armed_Free",
}


func _init() -> void:
	main_weapon = AXE
	off_weapon = ""
	cloth_tint = BLACK_CLOTH
	clip_sources.merge(FREE_CLIPS, true)


func _ready() -> void:
	super()

	for piece in PIECES:
		keep_scene(PlayerOutfit.WORN_PATH % [piece, "male"])
		PlayerOutfit.put_on(piece, _body.get_node(CharacterModel.SKELETON_PATH), "male").layers = 1
