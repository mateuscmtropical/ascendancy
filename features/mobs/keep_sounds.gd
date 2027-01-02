class_name KeepSounds
extends RefCounted
## The keep's guards have ranks. Unranked suits and chests in other dungeons
## keep their own voices. Projectiles remember the choice when they leave.

const PATH: String = "res://art/audio/keep/%s.tres"
const RETREATS: Dictionary[StringName, String] = {
	&"slip_away": "slip", &"blink_back": "blink", &"hop_back": "jaw_hop"
}
const BLOWS: Dictionary[StringName, String] = {
	&"long_thrust": "thrust",
	&"dash_stab": "thrust",
	&"staff_sweep": "staff",
	&"staff_vault": "staff",
	&"orb_fan": "orb_fan",
	&"tongue_lash": "jaw_lash",
	&"tongue_twice": "jaw_lash",
	&"tongue_round": "jaw_lash",
	&"clam": "jaw_lash",
	&"box_drop": "jaw_drop",
}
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
	var artist := creature._artist
	var move := artist.current() if artist != null else &""
	if phase == CreatureVoice.Phase.BOWSTRING:
		return bank("volley" if move == &"three_bolts" else "release")

	var name := role(creature)
	if phase == CreatureVoice.Phase.WINDUP:
		return bank("jaw_shut" if move == &"clam" else name + "_ready")

	return bank(_contact(artist, name, move))


static func _contact(artist: CreatureArtist, name: String, move: StringName) -> String:
	# CreatureArtist counts the landed blow before calling ArtStrike. Follow
	# the same hand, shield or foot as the trail, even mid-combo.
	if artist != null and artist.is_busy():
		match artist.iron_of(maxi(0, artist._done - 1)):
			ArmorIron.FACE:
				return "bash"
			ArmorIron.FOOT:
				return "kick"
			ArmorIron.OFF:
				if name == ArmorTactics.ASSASSIN:
					return "left_knife"
			ArmorIron.BOTH:
				if name == ArmorTactics.ASSASSIN:
					return "twin_knives"
	return BLOWS.get(move, name + "_attack")


## These moves have no strikes, so they never call the voice's combat phases.
static func retreat(body: CreatureBody, move: StringName) -> void:
	if RETREATS.has(move) and body.is_inside_tree() and serves(body.get_parent()):
		BlowSounds.play(body, bank(RETREATS[move]), body.global_position, -3.0)


static func hurt(creature: Creature) -> void:
	if creature._voice is KnightVoice:
		creature._voice.cue(&"hurt")
	elif serves(creature):
		var key := "jaw_hurt" if creature.species == Creature.Species.LOCKJAW else "armor_hurt"
		BlowSounds.play(
			creature.get_parent(), bank(key), creature.global_position + Vector3.UP, -6.0
		)
