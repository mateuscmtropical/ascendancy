class_name CreatureVoice
extends Node3D
## A voz de luta de um bicho: o grito do aviso do golpe (o javali grunhe antes de investir, o lobo
## rosna, o slime borbulha, goblin e bandido gritam), o som do golpe que acerta (marrada, mordida,
## esguicho, esforço) e a corda do arco do goblin arqueiro. Cada fase tem o seu tocador 3D no
## barramento de efeitos, para o golpe não cortar o aviso. Gravações reais em
## art/audio/creatures (tools_src/compose_creature_voices.py).

signal sounded(phase: Phase)

enum Phase { WINDUP, STRIKE, BOWSTRING }

const BUS: StringName = &"Effects"
## Passa daqui o som some (o bando fora de vista não grita).
const HEARING_DISTANCE: float = 45.0
const UNIT_SIZE: float = 6.0
const VOLUME_DB: float = -3.0
## Os ataques ficam à frente dos outros efeitos, sobretudo a corda ouvida de longe.
const BOOST_DB: Dictionary[Phase, float] = {
	Phase.WINDUP: 4.0,
	Phase.STRIKE: 5.0,
	Phase.BOWSTRING: 6.0,
}
## Espera mínima entre dois sons da mesma fase de qualquer bicho (VoiceBudget): o bando grita um
## de cada vez; o acerto pode vir mais junto.
const GAP_BY_PHASE: Dictionary[Phase, float] = {
	Phase.WINDUP: 0.6,
	Phase.STRIKE: 0.15,
	Phase.BOWSTRING: 0.1,
}
const SETS_BY_SPECIES: Dictionary[Creature.Species, StringName] = {
	Creature.Species.BOAR: &"boar",
	Creature.Species.SLIME: &"slime",
	Creature.Species.SLIME_BRUTE: &"brute",
	Creature.Species.WOLF: &"wolf",
	Creature.Species.GOBLIN_RAGGED: &"goblin",
	Creature.Species.GOBLIN: &"goblin",
	Creature.Species.BANDIT: &"bandit",
	Creature.Species.LIVING_ARMOR: &"armor",
	Creature.Species.THRESHER: &"goblin",
	Creature.Species.LINKMITE: &"armor",
	Creature.Species.SHELLTICK: &"slime",
	Creature.Species.LOCKJAW: &"brute",
	Creature.Species.GLOAMWING: &"moth",
	Creature.Species.BRINEBELL: &"jelly",
	Creature.Species.DELVEMAW: &"worm",
	Creature.Species.HOARSKULL: &"rime",
	Creature.Species.MURKCAP: &"cap",
	Creature.Species.BANDIT_CHIEF: &"bandit",
}
const SET_NAME_BY_PHASE: Dictionary[Phase, String] = {
	Phase.WINDUP: "windup",
	Phase.STRIKE: "strike",
	Phase.BOWSTRING: "",
}
## Os conjuntos (AudioStreamRandomizer) por nome de voz e fase, carregados na primeira vez.
static var _streams: Dictionary[String, AudioStream] = {}

var species: Creature.Species = Creature.Species.SLIME

var _players: Dictionary[Phase, AudioStreamPlayer3D] = {}


func _ready() -> void:
	for phase in Phase.values():
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

		player.bus = BUS
		player.volume_db = VOLUME_DB + BOOST_DB[phase]
		player.max_distance = HEARING_DISTANCE
		player.unit_size = UNIT_SIZE
		add_child(player)
		_players[phase] = player


## Toca a fase; o goblin arqueiro usa BOWSTRING no tiro.
func sound(phase: Phase) -> void:
	sounded.emit(phase)

	if not VoiceBudget.claim(&"creature_%d" % phase, GAP_BY_PHASE.get(phase, 0.0)):
		return

	var creature := get_parent() as Creature
	_players[phase].stream = (
		KeepSounds.voice(creature, phase)
		if KeepSounds.serves(creature)
		else stream_for(species, phase)
	)
	_players[phase].play()


## Um som próprio pelo nome (KnightVoice); bicho comum não tem nenhum.
func cue(_what: StringName) -> void:
	pass


## O conjunto de sons da espécie na fase (o mesmo objeto nas próximas chamadas).
static func stream_for(of_species: Creature.Species, phase: Phase) -> AudioStream:
	var path: String = _path_for(of_species, phase)

	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream

	return _streams[path]


## Lê já do disco as vozes da espécie: o primeiro rosnado do jogo não espera por elas.
static func warm(of_species: Creature.Species) -> void:
	if SETS_BY_SPECIES.has(of_species):
		for phase: Phase in SET_NAME_BY_PHASE:
			stream_for(of_species, phase)


static func _path_for(of_species: Creature.Species, phase: Phase) -> String:
	if phase == Phase.BOWSTRING:
		return "res://art/audio/creatures/creature_bowstring.tres"

	return (
		"res://art/audio/creatures/creature_%s_%s.tres"
		% [SETS_BY_SPECIES[of_species], SET_NAME_BY_PHASE[phase]]
	)
