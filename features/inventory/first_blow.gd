class_name FirstBlow
extends RefCounted
## What the first blow of a weapon is in the hands of hero: which move, and how strong the grip
## makes it. With both hands on the hilt (UnarmedFighter.is_two_handed) it is another move.

var move: FighterMoves.Move
var grip_power: float = 1.0


## hero null: held in one hand, whoever it is.
func _init(weapon: StringName, hero: Node) -> void:
	var fighter: UnarmedFighter = null
	var chains: Dictionary[FighterMoves.Moveset, Array] = FighterMoves.CHAIN_BY_MOVESET

	if hero != null:
		fighter = hero.get_node_or_null(^"UnarmedFighter") as UnarmedFighter

	if fighter != null and fighter.is_two_handed and ItemCatalog.allows_two_hands(weapon):
		chains = FighterMoves.GREAT_CHAIN_BY_MOVESET
		grip_power = fighter.grip_power

	move = chains[ItemCatalog.moveset_of(weapon)][0]
