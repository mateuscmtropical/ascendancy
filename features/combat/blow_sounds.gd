class_name BlowSounds
extends RefCounted
## The sounds of the hero's blows and of what they meet. Until 23/12 a sword that cut a creature
## made no sound of its own and a raised shield held a blow in silence. By matter: the blade in
## flesh, in the jelly of a slime, on steel (plate, a buckler), a fist or a mace on flesh. By
## weight: the last blow of a combo, a held one and a death sound deeper. And the air each weapon
## cuts.
## tools_src/compose_blow_sounds.py makes them out of CC0 recordings already in the project.

enum Matter { FLESH, JELLY, STEEL }

const BUS: StringName = &"Effects"
const UNIT_SIZE: float = 7.0
const HEARING_DISTANCE: float = 50.0
## One blow through a whole pack is heard once per matter within this.
const GAP_SECONDS: float = 0.04
const MATTER_BY_SPECIES: Dictionary[Creature.Species, Matter] = {
	Creature.Species.SLIME: Matter.JELLY,
	Creature.Species.SLIME_BRUTE: Matter.JELLY,
	Creature.Species.LIVING_ARMOR: Matter.STEEL,
	Creature.Species.LINKMITE: Matter.STEEL,
}
const CUT_FLESH: AudioStream = preload("res://art/audio/blows/cut_flesh.tres")
const CUT_HEAVY: AudioStream = preload("res://art/audio/blows/cut_heavy.tres")
const CUT_JELLY: AudioStream = preload("res://art/audio/blows/cut_jelly.tres")
const CUT_STEEL: AudioStream = preload("res://art/audio/blows/cut_steel.tres")
const BLUNT_FLESH: AudioStream = preload("res://art/audio/blows/blunt_flesh.tres")
const KILL: AudioStream = preload("res://art/audio/blows/kill.tres")
const GUARD: AudioStream = preload("res://art/audio/blows/guard.tres")
const GUARD_BROKEN: AudioStream = preload("res://art/audio/blows/guard_broken.tres")
const PERFECT_GUARD: AudioStream = preload("res://art/audio/blows/perfect_guard.tres")
const PERFECT_DODGE: AudioStream = preload("res://art/audio/blows/perfect_dodge.tres")
const SWING_LIGHT: AudioStream = preload("res://art/audio/blows/swing_light.tres")
const SWING_HEAVY: AudioStream = preload("res://art/audio/blows/swing_heavy.tres")
const SWING_PUNCH: AudioStream = preload("res://art/audio/swing_punch.tres")
const SWING_KICK: AudioStream = preload("res://art/audio/swing_kick.tres")
const SOUND_BY_MATTER: Dictionary[Matter, AudioStream] = {
	Matter.FLESH: CUT_FLESH,
	Matter.JELLY: CUT_JELLY,
	Matter.STEEL: CUT_STEEL,
}
const SWING_BY_ATTACK: Dictionary[UnarmedFighter.Attack, AudioStream] = {
	UnarmedFighter.Attack.PUNCH: SWING_PUNCH,
	UnarmedFighter.Attack.KICK: SWING_KICK,
	UnarmedFighter.Attack.BASH: SWING_HEAVY,
}
## The deep layer of a death lies under the sound of the blow that gave it.
const KILL_VOLUME_DB: float = -1.0
const GUARD_VOLUME_DB: float = 1.0
const HERO_HURT_VOLUME_DB: float = -1.0
const GRAZE_VOLUME_DB: float = -5.0
const TWIN_SECOND_VOLUME_DB: float = -4.0
const TWIN_SECOND_PITCH: float = 1.14


## The air the blow of now cuts.
static func swing_of(fighter: UnarmedFighter) -> AudioStream:
	var is_heavy: bool = (
		fighter.is_two_handed
		or fighter.current_attack() == UnarmedFighter.Attack.TWIN
		or fighter.wields_heavy_weapon()
		or FighterMoves.HEAVY_MOVES.has(fighter.current_move())
	)

	return SWING_BY_ATTACK.get(fighter.current_attack(), SWING_HEAVY if is_heavy else SWING_LIGHT)


## Plays the swing on `player`, plus a second lighter blade layer for power stance (`Attack.TWIN`).
static func play_swing(
	world: Node, fighter: UnarmedFighter, player: AudioStreamPlayer3D, point: Vector3
) -> AudioStreamPlayer3D:
	var sound: AudioStream = swing_of(fighter)

	# Trocar o stream corta o som que está tocando: só troca quando muda.
	if player.stream != sound:
		player.stream = sound

	player.play()

	if fighter.current_attack() != UnarmedFighter.Attack.TWIN or world == null:
		return null

	var second: AudioStreamPlayer3D = play(world, SWING_LIGHT, point, TWIN_SECOND_VOLUME_DB)

	if second != null:
		second.pitch_scale = TWIN_SECOND_PITCH

	return second


## The blow of `fighter` meets a creature of that matter.
static func contact_of(
	fighter: UnarmedFighter, matter: Matter, weight: CombatFeel.Weight
) -> AudioStream:
	var is_edged: bool = (
		UnarmedFighter.BLADES_BY_ATTACK.has(fighter.current_attack())
		and not fighter._weapon_of(fighter.current_attack()).is_blunt
	)

	if matter != Matter.FLESH:
		return SOUND_BY_MATTER[matter]

	if not is_edged:
		return BLUNT_FLESH

	return CUT_HEAVY if weight >= CombatFeel.Weight.FINISHER else CUT_FLESH


static func matter_of(creature: Creature, is_blocked: bool) -> Matter:
	# Aldric, Varric and the guardian wear plate; the other bosses are what their species is.
	if is_blocked or (creature is Boss and creature.species == Creature.Species.BANDIT):
		return Matter.STEEL

	return MATTER_BY_SPECIES.get(creature.species, Matter.FLESH)


## Plays stream once at point; null when the same one began an instant ago.
static func play(
	world: Node, stream: AudioStream, point: Vector3, volume_db: float = 0.0
) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D

	if not VoiceBudget.claim(StringName(stream.resource_path), GAP_SECONDS):
		return null

	player = AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS
	player.unit_size = UNIT_SIZE
	player.max_distance = HEARING_DISTANCE
	player.volume_db = volume_db
	player.position = point
	player.top_level = true
	player.finished.connect(player.queue_free)
	world.add_child(player)
	player.play()

	return player
