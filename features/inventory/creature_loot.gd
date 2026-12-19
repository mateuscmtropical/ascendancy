class_name CreatureLoot
## O que um bicho deixa ao cair, na ordem: o material dele (ItemCatalog.LOOT_BY_SPECIES), já
## cozido se o golpe que o matou foi de fogo (COOKED_BY_ITEM: o javali queimado deixa a carne
## assada), o extra raro da espécie com a chance dele (EXTRA_BY_SPECIES: a presa do javali) e, às
## vezes, uma roupa sorteada (GearRoll). Todos os sorteios saem de rng, então a mesma semente deixa
## o mesmo saque.

## O material que o fogo já entrega cozido.
const COOKED_BY_ITEM: Dictionary[StringName, StringName] = {
	&"boar_meat": &"roasted_boar_meat",
	&"raw_beef": &"roast_meat",
	&"raw_pork": &"roast_meat",
}
## O extra raro de cada espécie e a chance dele em cada morte.
const EXTRA_BY_SPECIES: Dictionary[Creature.Species, Dictionary] = {
	Creature.Species.BOAR: {"item": &"boar_tusk", "chance": 0.15},
}


static func drops_of(
	species: Creature.Species, rng: RandomNumberGenerator, burned: bool
) -> Array[StringName]:
	var material: StringName = ItemCatalog.LOOT_BY_SPECIES[species]
	var extra: Dictionary = EXTRA_BY_SPECIES.get(species, {})
	var drops: Array[StringName] = [as_left(material, burned)]
	var gear: StringName

	if not extra.is_empty() and rng.randf() < extra["chance"]:
		drops.append(extra["item"])

	gear = GearRoll.drop_for(species, rng)

	if not gear.is_empty():
		drops.append(gear)

	return drops


## O item como o bicho o deixa: a carne de quem morreu queimado já sai assada.
static func as_left(item: StringName, burned: bool) -> StringName:
	return COOKED_BY_ITEM.get(item, item) if burned else item
