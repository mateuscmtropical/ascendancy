class_name TavernVoices
extends RefCounted
## As falas da multidão da taverna: quais clipes (art/audio/voices/tavern_<arquétipo>_<n>.ogg,
## feitos por tools_src/generate_tavern_voices.py) e que voz do catálogo
## (tools_src/voices/voice_catalog.json) cada tipo de freguês usa. Homem fala com os clipes 1 a 4
## e mulher com os 5 a 8; o bardo só tem 1 a 4. Nunca as vozes dos lojistas. Clipe que falta é
## pulado (ResourceLoader.exists), como em ShopCatalog.voice_of.

const PATH: String = "res://art/audio/voices/tavern_%s_%d.ogg"
const LAST_NUMBER: int = 8
const MALE: StringName = &"male"
const FEMALE: StringName = &"female"
const VOICES: Dictionary[StringName, Dictionary] = {
	&"villager":
	{
		MALE: {"role": &"village_man", "numbers": [1, 2, 3, 4]},
		FEMALE: {"role": &"village_woman", "numbers": [5, 6, 7, 8]},
	},
	&"adventurer":
	{
		MALE: {"role": &"young_adventurer", "numbers": [1, 2, 3, 4]},
		FEMALE: {"role": &"tavern_barmaid", "numbers": [5, 6, 7, 8]},
	},
	&"bard":
	{
		MALE: {"role": &"tavern_barmaid", "numbers": [1, 2, 3, 4]},
		FEMALE: {"role": &"tavern_barmaid", "numbers": [1, 2, 3, 4]},
	},
}

static var _cached_clips: Dictionary[StringName, Array] = {}


## O corpo (villager_male, adventurer_female...) diz se a voz é de homem ou de mulher.
static func gender_of(body: StringName) -> StringName:
	return FEMALE if String(body).ends_with("_female") else MALE


## A voz do freguês: o papel no catálogo e os números dos clipes dela.
static func voice_of(archetype: StringName, body: StringName) -> Dictionary:
	return VOICES[archetype][gender_of(body)]


static func path_of(archetype: StringName, number: int) -> String:
	return PATH % [archetype, number]


## O número do clipe, lido do caminho (tavern_villager_3.ogg dá 3); 0 se não for de taverna.
static func number_of(path: String) -> int:
	return path.get_file().get_basename().get_slice("_", 2).to_int()


## Todos os clipes que existem, por arquétipo (os que ainda não foram gerados ficam de fora).
static func load_clips() -> Dictionary[StringName, Array]:
	if _cached_clips.is_empty():
		for archetype: StringName in VOICES:
			_cached_clips[archetype] = _existing_clips(archetype)

	var clips: Dictionary[StringName, Array] = {}

	for archetype: StringName in _cached_clips:
		clips[archetype] = _cached_clips[archetype].duplicate()

	return clips


## Os clipes do arquétipo que a voz do corpo fala, tirados de uma lista de clipes.
static func clips_of_body(clips: Array, archetype: StringName, body: StringName) -> Array:
	var numbers: Array = voice_of(archetype, body)["numbers"]

	return clips.filter(
		func(clip: AudioStream) -> bool: return numbers.has(number_of(clip.resource_path))
	)


static func _existing_clips(archetype: StringName) -> Array:
	var paths: Array = range(1, LAST_NUMBER + 1).map(
		func(number: int) -> String: return path_of(archetype, number)
	)

	return paths.filter(ResourceLoader.exists).map(
		func(path: String) -> AudioStream: return load(path)
	)
