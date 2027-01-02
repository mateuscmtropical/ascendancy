class_name HandGear
extends RefCounted
## What the Inventory puts in each hand, as WeaponHands asks for it: the names of the models and
## what the left hand has (a shield, a weapon or nothing).

## With the weapons out, what each button does in each hold (one in the left: dual_attacks).
## The shield alone: the right hand punches. The shield in both hands: the blow is a bash with it.
const ATTACKS_BY_HOLD: Dictionary[WeaponPoses.Hold, Dictionary] = {
	WeaponPoses.Hold.SHIELD: {&"attack_punch": UnarmedFighter.Attack.SLASH},
	WeaponPoses.Hold.FREE: {&"attack_punch": UnarmedFighter.Attack.SLASH},
	WeaponPoses.Hold.TWO_HAND: {&"attack_punch": UnarmedFighter.Attack.SLASH},
	WeaponPoses.Hold.SHIELD_ONLY: {&"attack_punch": UnarmedFighter.Attack.PUNCH},
	WeaponPoses.Hold.SHIELD_TWO_HAND: {&"attack_punch": UnarmedFighter.Attack.BASH},
}
## Sem Inventory irmão (corpo solto, em testes), as armas de sempre.
const DEFAULT_WEAPON_BY_SLOT: Dictionary[ItemCatalog.Slot, String] = {
	ItemCatalog.Slot.MAIN_HAND: WeaponHands.MAIN_WEAPON,
	ItemCatalog.Slot.OFF_HAND: WeaponHands.OFF_WEAPON,
}

var inventory: Inventory
## Someone is locked (WeaponHands.face_foe).
var faces_foe: bool = false


func has_any() -> bool:
	return has_main() or off_weapon() != ""


func has_main() -> bool:
	return main_weapon() != ""


## O nome do glb da arma da direita, ou vazio se não há.
func main_weapon() -> String:
	return _model_in(ItemCatalog.Slot.MAIN_HAND)


## The clips of its blows in that hold, and of those of both hands together. How it strikes is the
## item's word, not the model's: the axe of a boss has a model of its own.
func move_clips(hold: WeaponPoses.Hold) -> Dictionary[FighterMoves.Move, StringName]:
	var moveset: FighterMoves.Moveset = ItemCatalog.moveset_of(_item_in(ItemCatalog.Slot.MAIN_HAND))
	var clips: Dictionary[FighterMoves.Move, StringName] = WeaponPoses.move_clips(
		hold, main_weapon(), moveset
	)

	if hold == WeaponPoses.Hold.DUAL and is_pair():
		clips.merge(TwinFlow.move_clips(moveset, _has_a_long_one()), true)

		if _has_a_long_one():
			clips.merge(LeapChop.move_clips(hold, WeaponMounts.BACK_WEAPONS[0]), true)

	return clips


## The clip these weapons put in the place of `animation` (standing, a step, the air) in that hold.
func stance_clip(hold: WeaponPoses.Hold, animation: StringName) -> StringName:
	if hold == WeaponPoses.Hold.DUAL:
		return TwinPoses.stance_clip(animation, ending(hold), faces_foe)

	var usual: StringName = WeaponPoses.stance_clip(hold, animation, main_weapon())

	if GreatPoses.has(hold, main_weapon()):
		return GreatPoses.stance_clip(hold, animation, usual, faces_foe)

	return usual


## What ends the names of the clips that change with the weapons in that hold.
func ending(hold: WeaponPoses.Hold) -> String:
	if hold != WeaponPoses.Hold.DUAL:
		return ""

	return TwinPoses.ending(
		ItemCatalog.moveset_of(_item_in(ItemCatalog.Slot.MAIN_HAND)),
		ItemCatalog.moveset_of(_item_in(ItemCatalog.Slot.OFF_HAND))
	)


## The name in that table for these weapons in that hold; `great`, with a great sword.
func name_in(by_hold: Dictionary, hold: WeaponPoses.Hold, great: StringName) -> StringName:
	return (
		great if GreatPoses.has(hold, main_weapon()) else StringName(by_hold[hold] + ending(hold))
	)


## The flinch of who takes a blow: a great sword in both hands stays up behind his shoulder.
func hit_clip(hold: WeaponPoses.Hold) -> StringName:
	if hold == WeaponPoses.Hold.TWO_HAND and GreatPoses.has(hold, main_weapon()):
		return GreatPoses.HIT

	return WeaponPoses.HIT_BY_HOLD[hold]


## O da esquerda: um escudo ou uma arma.
func off_weapon() -> String:
	return _model_in(ItemCatalog.Slot.OFF_HAND)


func has_shield() -> bool:
	return off_weapon() != "" and not has_off_blade()


## A weapon, not a shield, in the left hand.
func has_off_blade() -> bool:
	return ItemCatalog.slot_of(_item_in(ItemCatalog.Slot.OFF_HAND)) == ItemCatalog.Slot.MAIN_HAND


## A weapon in each hand, both of a kind: they strike together.
func is_pair() -> bool:
	var right: StringName = _item_in(ItemCatalog.Slot.MAIN_HAND)
	var left: StringName = _item_in(ItemCatalog.Slot.OFF_HAND)

	return (
		right != &""
		and has_off_blade()
		and ItemCatalog.moveset_of(right) == ItemCatalog.moveset_of(left)
	)


## One of the two weapons is one of those worn on the back.
func _has_a_long_one() -> bool:
	return [main_weapon(), off_weapon()].any(WeaponMounts.BACK_WEAPONS.has)


## What each button does in that hold, with the weapons out.
func attacks(hold: WeaponPoses.Hold) -> Dictionary:
	return dual_attacks() if hold == WeaponPoses.Hold.DUAL else ATTACKS_BY_HOLD[hold]


## A weapon in the left hand: two of a kind strike together, of two kinds only the left strikes.
func dual_attacks() -> Dictionary:
	return {
		&"attack_punch": UnarmedFighter.Attack.SLASH if has_main() else UnarmedFighter.Attack.PUNCH,
		WeaponHands.BLOCK_ACTION:
		UnarmedFighter.Attack.TWIN if is_pair() else UnarmedFighter.Attack.OFF_SLASH,
	}


## Duas mãos só numa arma de verdade e que tenha cabo para a segunda mão (a adaga não tem).
func allows_two_hands() -> bool:
	return has_main() and ItemCatalog.allows_two_hands(StringName(main_weapon()))


## A great sword goes to both hands by itself when the left one is empty.
func prefers_two_hands() -> bool:
	return WeaponMounts.BACK_WEAPONS.has(main_weapon()) and off_weapon() == ""


func _item_in(slot: ItemCatalog.Slot) -> StringName:
	return inventory.equipped_in(slot) if inventory != null else &""


func _model_in(slot: ItemCatalog.Slot) -> String:
	if inventory == null:
		return DEFAULT_WEAPON_BY_SLOT[slot]

	# O nome do modelo, não o do item: a arma de um chefe (BossPrizes) pode usar o da arma comum.
	return ItemCatalog.info(_item_in(slot)).get("model", "").get_file().get_basename()
