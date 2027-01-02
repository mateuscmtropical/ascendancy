class_name ItemStats
## The real numbers behind a piece's stats and the piece against the one worn in its place (the
## inventory's detail panel and the hero's board). The stat names and formats are
## ItemCatalog.STAT_FORMATS.

## For these a smaller number is the better one (a lighter piece, a quicker blow).
const LOWER_IS_BETTER: Dictionary[ItemCatalog.Stat, bool] = {
	ItemCatalog.Stat.WEIGHT: true, ItemCatalog.Stat.SPEED: true
}


## The real number behind a raw stat of weapon in the hands of hero, as he grips it now (null: no
## one's): damage of the first blow, as a creature takes it, with his level and strength, rounded as
## it is written; metres from the body that blow reaches (reach is what the weapon adds to the bare
## slash); seconds from the click to the hit (speed plays the clip faster). Other stats show as they
## are.
static func shown_value(
	stat: ItemCatalog.Stat, raw: float, weapon: StringName, hero: Node
) -> float:
	var blow: FirstBlow = FirstBlow.new(weapon, hero)
	var pace: float = FighterMoves.ANIMATION_SPEED_BY_MOVE.get(blow.move, 1.0) * raw
	var real_by_stat: Dictionary[ItemCatalog.Stat, Callable] = {
		ItemCatalog.Stat.POWER:
		func() -> float: return _damage_of(blow.move, raw * blow.grip_power, hero),
		ItemCatalog.Stat.REACH: func() -> float: return _reach_of(blow.move) + raw,
		ItemCatalog.Stat.SPEED:
		func() -> float: return FighterMoves.STRIKE_SECONDS_BY_MOVE[blow.move] / pace,
	}

	return real_by_stat[stat].call() if real_by_stat.has(stat) else raw


static func _damage_of(
	move: FighterMoves.Move, power: float, hero: Node, room: float = 1.0
) -> float:
	return roundf(
		(
			Vitals.damage_from_energy(FighterMoves.ENERGY_BY_MOVE[move] * power, room)
			* CreatureBlows.hero_scale(hero, HeroAttributes.Stat.STRENGTH)
		)
	)


## The damage of the first blow of the right hand of the hero who carries inventory; empty, it
## punches.
static func right_hand_damage(inventory: Inventory) -> float:
	var weapon: StringName = inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND)
	var hero: Node = inventory.get_parent()

	if weapon.is_empty():
		return _damage_of(FighterMoves.Move.JAB, 1.0, hero)

	return shown_value_of(weapon, ItemCatalog.Stat.POWER, hero)


## The damage of the first blow of a weapon in his left hand: always one-handed, and of both at
## once when they are of a kind (HandGear.is_pair). 0 with a shield or nothing there, and while both
## hands are on the right one, which puts the left weapon away.
static func left_hand_damage(inventory: Inventory) -> float:
	var weapon: StringName = inventory.equipped_in(ItemCatalog.Slot.OFF_HAND)
	var power: float = ItemCatalog.stats_of(weapon).get(ItemCatalog.Stat.POWER, 0.0)
	var hero: Node = inventory.get_parent()
	var fighter: UnarmedFighter = hero.get_node_or_null(^"UnarmedFighter") as UnarmedFighter
	var is_put_away: bool = fighter != null and fighter.is_two_handed

	if power == 0.0 or is_put_away:
		return 0.0

	var right: StringName = inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND)
	var moveset: FighterMoves.Moveset = ItemCatalog.moveset_of(weapon)

	if right != &"" and ItemCatalog.moveset_of(right) == moveset:
		var both: WieldedWeapon = WieldedWeapon.pair(
			WieldedWeapon.of(right), WieldedWeapon.of(weapon)
		)

		return _damage_of(
			FighterMoves.TWIN_CHAIN_BY_MOVESET[moveset][0], both.power, hero, both.damage_room
		)

	return _damage_of(FirstBlow.new(weapon, null).move, power, hero)


static func _reach_of(first: FighterMoves.Move) -> float:
	return (
		BlowImpact.STRIKE_REACH_BY_ATTACK[UnarmedFighter.Attack.SLASH]
		+ FighterMoves.EXTRA_REACH_BY_MOVE.get(first, 0.0)
	)


## The shown value of stat on item (0 if the item does not have it).
static func shown_value_of(item: StringName, stat: ItemCatalog.Stat, hero: Node) -> float:
	var stats: Dictionary = ItemCatalog.stats_of(item)

	return shown_value(stat, stats[stat], item, hero) if stats.has(stat) else 0.0


## The item against the one worn in its place: [line, sign] per stat either has, in STAT_FORMATS
## order, with "worn » this" and sign 1 if the change is better, -1 if worse, 0 if equal. Empty for
## an item that is not worn gear, or that is the worn one. A blade against a shield (the left hand)
## compares only what both have: a shield has no blow to be slower than.
static func compare_lines(item: StringName, worn: StringName, hero: Node = null) -> Array[Array]:
	var lines: Array[Array] = []
	var own: Dictionary = ItemCatalog.stats_of(item)
	var worn_stats: Dictionary = ItemCatalog.stats_of(worn)
	var stats: Dictionary = own.merged(worn_stats)
	var is_same_kind: bool = (
		worn.is_empty() or ItemCatalog.slot_of(item) == ItemCatalog.slot_of(worn)
	)

	if ItemCatalog.slot_of(item) == ItemCatalog.Slot.NONE or item == worn:
		return lines

	for stat in ItemCatalog.STAT_FORMATS:
		if stats.has(stat) and (is_same_kind or own.has(stat) and worn_stats.has(stat)):
			lines.append(
				_compare_line(
					stat, shown_value_of(worn, stat, hero), shown_value_of(item, stat, hero)
				)
			)

	return lines


static func _compare_line(stat: ItemCatalog.Stat, worn_value: float, new_value: float) -> Array:
	var name: String = ItemCatalog.STAT_FORMATS[stat].get_slice("  ", 0)
	var number: String = ItemCatalog.STAT_FORMATS[stat].get_slice("  ", 1).replace("+", "")
	var better_sign: float = -1.0 if LOWER_IS_BETTER.has(stat) else 1.0
	var gain: float = (new_value - worn_value) * better_sign
	var change: String = "%s  %s  »  %s" % [name, number % worn_value, number % new_value]

	return [change, signi(roundi(gain * 100.0))]
