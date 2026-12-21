class_name ItemStats
## The real numbers behind a piece's stats and the piece against the one worn in its place (the
## inventory's detail panel and the hero's board). The stat names and formats are
## ItemCatalog.STAT_FORMATS.

## For these a smaller number is the better one (a lighter piece, a quicker blow).
const LOWER_IS_BETTER: Dictionary[ItemCatalog.Stat, bool] = {
	ItemCatalog.Stat.WEIGHT: true, ItemCatalog.Stat.SPEED: true
}


## The real number behind a raw stat for a weapon of moveset: damage of the first blow (power times
## the blow's energy, as a creature takes it), metres from the body the first blow reaches (reach
## is what the weapon adds to the bare slash), seconds from the click to the hit (speed plays the
## clip faster). Other stats show as they are.
static func shown_value(stat: ItemCatalog.Stat, raw: float, moveset: FighterMoves.Moveset) -> float:
	var first: FighterMoves.Move = FighterMoves.CHAIN_BY_MOVESET[moveset][0]
	var pace: float = FighterMoves.ANIMATION_SPEED_BY_MOVE.get(first, 1.0) * raw
	var real_by_stat: Dictionary[ItemCatalog.Stat, Callable] = {
		ItemCatalog.Stat.POWER:
		func() -> float: return Vitals.damage_from_energy(FighterMoves.ENERGY_BY_MOVE[first] * raw),
		ItemCatalog.Stat.REACH: func() -> float: return _reach_of(first) + raw,
		ItemCatalog.Stat.SPEED:
		func() -> float: return FighterMoves.STRIKE_SECONDS_BY_MOVE[first] / pace,
	}

	return real_by_stat[stat].call() if real_by_stat.has(stat) else raw


static func _reach_of(first: FighterMoves.Move) -> float:
	return (
		UnarmedFighter.STRIKE_REACH_BY_ATTACK[UnarmedFighter.Attack.SLASH]
		+ FighterMoves.EXTRA_REACH_BY_MOVE.get(first, 0.0)
	)


## The shown value of stat on item (0 if the item does not have it).
static func shown_value_of(item: StringName, stat: ItemCatalog.Stat) -> float:
	var stats: Dictionary = ItemCatalog.stats_of(item)

	if not stats.has(stat):
		return 0.0

	return shown_value(stat, stats[stat], ItemCatalog.moveset_of(item))


## The item against the one worn in its place: [line, sign] per stat either has, in STAT_FORMATS
## order, with "worn » this" and sign 1 if the change is better, -1 if worse, 0 if equal. Empty for
## an item that is not worn gear, or that is the worn one. A blade against a shield (the left hand)
## compares only what both have: a shield has no blow to be slower than.
static func compare_lines(item: StringName, worn: StringName) -> Array[Array]:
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
				_compare_line(stat, shown_value_of(worn, stat), shown_value_of(item, stat))
			)

	return lines


static func _compare_line(stat: ItemCatalog.Stat, worn_value: float, new_value: float) -> Array:
	var name: String = ItemCatalog.STAT_FORMATS[stat].get_slice("  ", 0)
	var number: String = ItemCatalog.STAT_FORMATS[stat].get_slice("  ", 1).replace("+", "")
	var better_sign: float = -1.0 if LOWER_IS_BETTER.has(stat) else 1.0
	var gain: float = (new_value - worn_value) * better_sign
	var change: String = "%s  %s  »  %s" % [name, number % worn_value, number % new_value]

	return [change, signi(roundi(gain * 100.0))]
