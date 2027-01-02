class_name CreatureLoot
## O que um bicho deixa ao cair, na ordem: o material dele (LOOT_BY_SPECIES), já
## cozido se o golpe que o matou foi de fogo (COOKED_BY_ITEM: o javali queimado deixa a carne
## assada), o extra raro da espécie com a chance dele (EXTRA_BY_SPECIES: a presa do javali) e, às
## vezes, uma roupa sorteada (GearRoll). Todos os sorteios saem de rng, então a mesma semente deixa
## o mesmo saque.

## O material de cada espécie.
const LOOT_BY_SPECIES: Dictionary[Creature.Species, StringName] = {
	Creature.Species.BOAR: &"boar_meat",
	Creature.Species.SLIME: &"slime_jelly",
	Creature.Species.SLIME_BRUTE: &"slime_jelly",
	Creature.Species.WOLF: &"wolf_pelt",
	Creature.Species.GOBLIN_RAGGED: &"goblin_charm",
	Creature.Species.GOBLIN: &"goblin_charm",
	Creature.Species.BANDIT: &"espada_curta",
	Creature.Species.COW: &"raw_beef",
	Creature.Species.HORSE: &"hide",
	Creature.Species.PIG: &"raw_pork",
	Creature.Species.ZEBRA: &"zebra_hide",
	# A armadura oca anda por um espírito: caída, sobra o cristal dele.
	Creature.Species.LIVING_ARMOR: &"mana_crystal",
	Creature.Species.THRESHER: &"bread",
	Creature.Species.LINKMITE: &"mana_crystal",
	Creature.Species.SHELLTICK: &"hide",
	Creature.Species.LOCKJAW: &"health_potion",
	Creature.Species.GLOAMWING: &"mana_crystal",
	Creature.Species.BRINEBELL: &"mana_crystal",
	Creature.Species.DELVEMAW: &"health_potion",
	Creature.Species.HOARSKULL: &"mana_crystal",
	Creature.Species.MURKCAP: &"health_potion",
	Creature.Species.BANDIT_CHIEF: &"machado",
}
## O material que o fogo já entrega cozido.
const COOKED_BY_ITEM: Dictionary[StringName, StringName] = {
	&"boar_meat": &"roasted_boar_meat",
	&"raw_beef": &"roast_meat",
	&"raw_pork": &"roast_meat",
}
## O extra raro de cada espécie e a chance dele em cada morte.
const EXTRA_BY_SPECIES: Dictionary[Creature.Species, Dictionary] = {
	Creature.Species.BOAR: {"item": &"boar_tusk", "chance": 0.15},
	Creature.Species.COW: {"item": &"hide", "chance": 0.6},
	# O que havia no baú antes dele.
	Creature.Species.LOCKJAW: {"item": &"stamina_potion", "chance": 1.0},
}


## Todo material e extra que um bicho pode deixar, cru ou cozido (sem as roupas sorteadas).
static func every_material() -> Array[StringName]:
	var found: Dictionary[StringName, bool] = {}
	var extras: Array = EXTRA_BY_SPECIES.values().map(
		func(extra: Dictionary) -> StringName: return extra["item"]
	)

	for item: StringName in LOOT_BY_SPECIES.values() + COOKED_BY_ITEM.values() + extras:
		found[item] = true

	return found.keys()


static func drops_of(
	species: Creature.Species, rng: RandomNumberGenerator, burned: bool, role: String = ""
) -> Array[StringName]:
	var material: StringName = LOOT_BY_SPECIES[species]
	var extra: Dictionary = EXTRA_BY_SPECIES.get(species, {})
	var drops: Array[StringName] = [as_left(material, burned)]
	var gear: StringName

	if not extra.is_empty() and rng.randf() < extra["chance"]:
		drops.append(extra["item"])

	if species == Creature.Species.LIVING_ARMOR:
		gear = GearRoll.KeepSets.drop(role if role != "" else "warrior", rng)
	else:
		gear = GearRoll.drop_for(species, rng)

	if not gear.is_empty():
		drops.append(gear)

	return drops


## O item como o bicho o deixa: a carne de quem morreu queimado já sai assada.
static func as_left(item: StringName, burned: bool) -> StringName:
	return COOKED_BY_ITEM.get(item, item) if burned else item
