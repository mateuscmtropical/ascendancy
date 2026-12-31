class_name SpellFacts
extends RefCounted
## What the wheel tells of a spell to who holds `player`: the Intelligence it asks for, its levels
## and his mana.

const LEGENDARY: String = "Legendary"
const IN_THE_AIR: String = "Already in the air"
const NEEDS_THE_SKY: String = "Needs the open sky"

var player: Node


func _init(hero: Node) -> void:
	player = hero


## A inteligência do herói chega à que spell pede; sem PlayerCombat, sabe todas.
func knows(spell: Node3D) -> bool:
	var combat: PlayerCombat = _combat()

	return (
		combat == null
		or combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE) >= intelligence_of(spell)
	)


static func intelligence_of(spell: Node3D) -> int:
	if spell is QuickSpell:
		return (spell as QuickSpell).numbers.intelligence

	return HeroAttributes.intelligence_for(spell.get_script().get_global_name())


## Por que spell não sai agora, com a mana e a inteligência dela em dia.
static func refusal_of(spell: Node3D) -> String:
	return NEEDS_THE_SKY if spell is DragonSpell and spell.is_indoors() else IN_THE_AIR


## A inteligência que spell pede quando o herói ainda não tem; nas que têm níveis, o que ele alcança
## e o que o próximo pede.
func note_of(spell: Node3D) -> String:
	var levels: Resource = _table_of(spell)

	if not knows(spell):
		return "Needs Intelligence %d" % intelligence_of(spell)

	if spell is EclipseSpell:
		return LEGENDARY

	if _combat() == null or levels == null:
		return ""

	var level: String = FireballLevels.NUMERALS[levels.call(&"unlocked_by", _points())]
	var next: String = levels.call(&"next_text", _points())

	return "Level %s" % level if next.is_empty() else "Level %s, %s" % [level, next]


## O nível de spell que o herói alcança e quantos ela tem; (1, 1) na que não tem níveis.
func levels_of(spell: Node3D) -> Vector2i:
	var levels: Resource = _table_of(spell)

	if levels == null:
		return Vector2i.ONE

	var most: int = (
		(levels as FireballLevels).count()
		if levels is FireballLevels
		else (levels as QuickSpellNumbers).level_count()
	)

	return Vector2i(levels.call(&"unlocked_by", _points()), most)


## A mana que ele tem e a que cabe nele; sem barra de mana, sobra.
func mana() -> Vector2:
	var vitals: Vitals = player.get_node_or_null(^"Vitals") as Vitals

	if vitals == null:
		return Vector2.ONE

	return Vector2(vitals.value(Vitals.Pool.MANA), vitals.maximum(Vitals.Pool.MANA))


static func _table_of(spell: Node3D) -> Resource:
	if spell is FireballSpell:
		return FireballLevels.table()

	if spell is QuickSpell and not spell is EclipseSpell and spell.call(&"level_count") > 1:
		return (spell as QuickSpell).numbers

	return null


func _points() -> int:
	var combat: PlayerCombat = _combat()

	return combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE) if combat != null else 0


func _combat() -> PlayerCombat:
	return player.get_node_or_null(^"PlayerCombat") as PlayerCombat
