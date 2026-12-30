class_name BeastVoice
extends CreatureVoice
## Os sons próprios de um chefe de corpo de bicho: os da espécie, mais graves, e os do golpe pelo
## nome (cue) em BossCatalog "sounds": nome -> [som, volume em dB, tom]. Tudo gravação que já está
## no repositório.

const FAR_UNIT_SIZE: float = 12.0

## Tom das vozes da espécie: chefe é bicho grande.
var pitch: float = 0.72
var sounds: Dictionary = {}

var _cue_players: Dictionary[StringName, AudioStreamPlayer3D] = {}


func _ready() -> void:
	super()

	for phase in _players:
		_players[phase].pitch_scale = pitch
		_players[phase].unit_size = FAR_UNIT_SIZE


func cue(what: StringName) -> void:
	if not sounds.has(what) or not is_inside_tree():
		return

	if not _cue_players.has(what):
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		var sound: Array = sounds[what]

		player.stream = load(sound[0]) as AudioStream
		player.volume_db = VOLUME_DB + sound[1]
		player.pitch_scale = sound[2]
		player.bus = BUS
		player.max_distance = HEARING_DISTANCE
		player.unit_size = FAR_UNIT_SIZE
		player.max_polyphony = 3
		add_child(player)
		_cue_players[what] = player

	_cue_players[what].play()
