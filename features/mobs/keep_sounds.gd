class_name KeepSounds
extends RefCounted
## The keep's guards have ranks. Unranked suits and chests in other dungeons
## keep their own voices. Projectiles remember the choice when they leave.

const PATH: String = "res://art/audio/keep/%s.tres"
static var _banks: Dictionary[String, AudioStream] = {}


static func serves(who: Node) -> bool:
	if is_instance_valid(who) and who is CreatureArrow:
		return who.from_keep
	if not is_instance_valid(who) or not who is Creature:
		return false

	var creature := who as Creature
	if creature._voice is KnightVoice:
		return true
	if creature.species == Creature.Species.LIVING_ARMOR:
		return ArmorRank.held_by(creature) != null
	if creature.species == Creature.Species.LOCKJAW:
		var room := creature.get_parent()
		while room != null:
			if room is KeepHalls or room is KeepYard or room is SealedKeep:
				return true
			room = room.get_parent()
	return false


static func bank(key: String) -> AudioStream:
	if not _banks.has(key):
		_banks[key] = load(PATH % key) as AudioStream
	return _banks[key]


static func pick(who: Node, key: String, fallback: AudioStream) -> AudioStream:
	return bank(key) if serves(who) else fallback


static func role(creature: Creature) -> String:
	if creature.species == Creature.Species.LOCKJAW:
		return "jaw"
	if creature.tactics.rank.grade == ArmorRank.Grade.RUSTED:
		return "yard"
	return creature.tactics.role


static func voice(creature: Creature, phase: CreatureVoice.Phase) -> AudioStream:
	if phase == CreatureVoice.Phase.BOWSTRING:
		return bank("release")

	var name := role(creature)
	if phase == CreatureVoice.Phase.WINDUP:
		return bank(name + "_ready")

	if creature._artist != null:
		match creature._artist.current():
			&"rim_punch", &"stock_kick":
				return bank("bash")
			&"tongue_lash", &"tongue_twice", &"tongue_round":
				return bank("jaw_lash")
			&"box_drop":
				return bank("jaw_drop")
	return bank(name + "_attack")


static func hurt(creature: Creature) -> void:
	if creature._voice is KnightVoice:
		creature._voice.cue(&"hurt")
	elif serves(creature):
		var key := "jaw_hurt" if creature.species == Creature.Species.LOCKJAW else "armor_hurt"
		BlowSounds.play(
			creature.get_parent(), bank(key), creature.global_position + Vector3.UP, -6.0
		)
