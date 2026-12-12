extends GutTest
## As vozes da multidão da taverna: cada arquétipo tem falas, cada corpo usa uma voz do catálogo
## que não é de lojista, o clipe que falta não derruba nada e nunca há duas falas juntas.

const CATALOG_PATH: String = "res://tools_src/voices/voice_catalog.json"
const SHOP_ROLES: Array[String] = [
	"gruff_smith",
	"warm_innkeeper",
	"old_alchemist",
	"mystic_shopkeeper",
	"friendly_merchant",
]
const MIDNIGHT: float = 0.75
const DUSK: float = 0.54
const IN_THE_HALL: Vector3 = Vector3(3.0, 0.5, -7.0)
const STEP_SECONDS: float = 0.25
const WATCH_SECONDS: float = 400.0

var _crowd: TavernCrowd
var _listener: Node3D
## O que cada freguês falou: {guest, start, length}.
var _speeches: Array[Dictionary] = []


func before_each() -> void:
	_speeches.clear()
	_listener = Node3D.new()
	_crowd = TavernCrowd.new()
	_crowd.listener = _listener
	add_child_autofree(_crowd)
	add_child_autofree(_listener)
	_crowd.real_seconds_per_day = 1440.0
	_crowd.guest_spoke.connect(_on_spoke)


func test_every_archetype_has_lines() -> void:
	for archetype: StringName in [&"villager", &"adventurer", &"bard"]:
		assert_gt(_crowd.lines_by_archetype[archetype].size(), 3, str(archetype))

	assert_eq(_crowd.lines_by_archetype[&"villager"].size(), 8)
	assert_eq(_crowd.lines_by_archetype[&"adventurer"].size(), 8)
	assert_eq(_crowd.lines_by_archetype[&"bard"].size(), 4)


func test_the_lines_are_short() -> void:
	var lines: Array = _crowd.lines_by_archetype.values().reduce(
		func(all: Array, some: Array) -> Array: return all + some, []
	)

	for line: AudioStream in lines:
		assert_between(line.get_length(), 0.8, 3.6, line.resource_path)


func test_voices_are_catalog_voices_and_not_the_shopkeepers() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var roles: Array = TavernVoices.VOICES.values().reduce(
		func(all: Array, voices: Dictionary) -> Array:
			return (
				all + voices.values().map(func(voice: Dictionary) -> String: return voice["role"])
			),
		[]
	)

	assert_gt(roles.size(), 4)

	for role: String in roles:
		assert_true(catalog.has(role), "%s is in the catalog" % role)
		assert_false(SHOP_ROLES.has(role), "%s is a shopkeeper voice" % role)


func test_men_and_women_use_different_voices() -> void:
	for archetype: StringName in [&"villager", &"adventurer"]:
		var man: Dictionary = TavernVoices.voice_of(archetype, StringName("%s_male" % archetype))
		var woman: Dictionary = TavernVoices.voice_of(
			archetype, StringName("%s_female" % archetype)
		)

		assert_ne(man["role"], woman["role"], str(archetype))
		assert_ne(man["numbers"], woman["numbers"], str(archetype))


func test_voice_for_a_body_gives_that_voices_clips() -> void:
	for body: StringName in [&"villager_male", &"villager_female"]:
		var numbers: Array = TavernVoices.voice_of(&"villager", body)["numbers"]
		var clip: AudioStream = _crowd.voice_for(&"villager", body)

		assert_ne(clip, TavernCrowd.LAUGH_STREAM)
		assert_true(numbers.has(TavernVoices.number_of(clip.resource_path)), str(body))


func test_a_missing_clip_is_skipped_and_the_crowd_laughs() -> void:
	assert_false(ResourceLoader.exists(TavernVoices.path_of(&"villager", 99)))

	_crowd.lines_by_archetype.clear()

	assert_eq(_crowd.voice_for(&"villager", &"villager_male"), TavernCrowd.LAUGH_STREAM)
	assert_eq(_crowd.voice_for(&"stranger", &"stranger_male"), TavernCrowd.LAUGH_STREAM)


func test_nobody_speaks_before_they_are_seated() -> void:
	_listener.global_position = IN_THE_HALL
	_watch(DUSK, 60.0)

	assert_eq(_speeches.size(), 0)


func test_nobody_speaks_when_the_player_is_far() -> void:
	_listener.global_position = Vector3(0.0, 0.0, 300.0)
	_watch(MIDNIGHT, 120.0)

	assert_eq(_speeches.size(), 0)


func test_guests_speak_with_their_own_voice() -> void:
	_listener.global_position = IN_THE_HALL
	_watch(MIDNIGHT, WATCH_SECONDS)

	assert_gt(_speeches.size(), 10)

	for speech in _speeches:
		var guest: TavernGuest = speech["guest"]
		var numbers: Array = TavernVoices.voice_of(guest.archetype, guest.body)["numbers"]

		assert_true(numbers.has(speech["number"]), "%s: %s" % [guest.name, speech["number"]])


func test_never_two_guests_speak_at_once() -> void:
	_listener.global_position = IN_THE_HALL
	_watch(MIDNIGHT, WATCH_SECONDS)

	assert_gt(_speeches.size(), 10)

	for index in range(1, _speeches.size()):
		var before: Dictionary = _speeches[index - 1]

		assert_gte(
			_speeches[index]["start"], before["start"] + before["length"], "speech %d" % index
		)


func test_a_guest_waits_at_least_eight_seconds_between_lines() -> void:
	var last: Dictionary = {}
	var shortest: float = INF

	_listener.global_position = IN_THE_HALL
	_watch(MIDNIGHT, WATCH_SECONDS)

	for speech in _speeches:
		var guest: TavernGuest = speech["guest"]

		shortest = minf(shortest, speech["start"] - last.get(guest, -INF))
		last[guest] = speech["start"]

	assert_gte(shortest, TavernCrowd.VOICE_GAP_SECONDS.x - STEP_SECONDS)


func test_every_seated_guest_has_a_voice_player_in_the_effects_chain() -> void:
	for guest in _crowd.guests():
		var player: AudioStreamPlayer3D = _crowd.get_node("Voice_%s" % guest.name)

		assert_lt(player.volume_db, -6.0, "low volume")
		assert_true(player.bus in [TavernCrowd.REVERB_BUS, TavernCrowd.EFFECTS_BUS])


func _watch(time_of_day: float, seconds: float) -> void:
	_crowd.time_of_day = time_of_day

	for step in int(seconds / STEP_SECONDS):
		_crowd.advance(STEP_SECONDS)
		assert_lte(_crowd.speaking_now(), 1)


func _on_spoke(guest: TavernGuest, stream: AudioStream) -> void:
	(
		_speeches
		. append(
			{
				"guest": guest,
				"start": _crowd.clock(),
				"length": stream.get_length(),
				"number": TavernVoices.number_of(stream.resource_path),
			}
		)
	)
