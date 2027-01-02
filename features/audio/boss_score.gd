class_name BossScore
extends RefCounted
## Holds the active boss theme, victory coda and death silence for Soundscape so only one music
## stream ever sounds at a time across fight start, phase shifts, hero death and victory.

const FADE_OUT_SECONDS: float = 0.55
const FADE_IN_SECONDS: float = 0.35
const CODA_OUT_SECONDS: float = 0.35
const CODA_IN_SECONDS: float = 0.08
## Boss themes sit 3 dB above generic battle music (still 3 dB below exploration, leaving room
## for sword clashes and roars on Effects).
const MUSIC_OFFSET_DB: float = -3.0

var track: AudioStream
var gain_db: float = 0.0
var coda: AudioStream
var is_silent_until_wake: bool = false
var _opening: AudioStream


func is_active() -> bool:
	return track != null or coda != null or is_silent_until_wake


func desired(world_music: AudioStream) -> AudioStream:
	if track != null:
		return track

	if coda != null:
		return coda

	return null if is_silent_until_wake else world_music


## The previous fight can still save its position while fading out. Ignore it on the
## first actual playback only. A spell within this fight must still resume the theme.
func entry_position(stream: AudioStream, saved: float) -> float:
	if stream != _opening:
		return saved

	_opening = null

	return 0.0


func start(host: Soundscape, stream: AudioStream, gain: float = 1.0) -> void:
	track = stream
	gain_db = linear_to_db(gain)
	coda = null
	is_silent_until_wake = false
	_opening = stream

	if host._spell_theme == null:
		host._play_music(stream, FADE_OUT_SECONDS, FADE_IN_SECONDS)


## Escalates an active boss theme (phase 3 climax), keeping bar sync when past sync_from.
func shift(host: Soundscape, stream: AudioStream, sync_from: float) -> void:
	if track == null or track == stream or stream == null:
		return

	track = stream
	_opening = stream

	if host._spell_theme != null:
		return

	var current: AudioStreamPlayer = host._music_players[host._playing_index]

	if current.playing and sync_from > 0.0 and current.get_playback_position() >= sync_from:
		var at: float = current.get_playback_position() - sync_from

		if at < stream.get_length() - 0.1:
			_opening = null
			current.stream = stream
			current.play(at)
			current.stream_paused = host.is_music_held

			return

	host._play_music(stream, FADE_OUT_SECONDS, FADE_IN_SECONDS)


## Ends the boss theme: plays a one-shot victory coda, silences on fall until wake, or restores.
func stop(host: Soundscape, victory_coda: AudioStream, is_fall: bool) -> void:
	if track == null and coda == null:
		return

	track = null
	gain_db = 0.0
	coda = victory_coda
	_opening = victory_coda
	is_silent_until_wake = victory_coda == null and is_fall

	if host._spell_theme != null:
		return

	if victory_coda != null:
		host._play_music(victory_coda, CODA_OUT_SECONDS, CODA_IN_SECONDS)
	elif is_silent_until_wake:
		host._play_music(null, FADE_OUT_SECONDS)
	else:
		host._play_music(host.music_by_mood.get(host.mood))


func on_finished(host: Soundscape, index: int) -> void:
	if index != host._playing_index or coda == null:
		return

	if host._music_players[index].stream != coda:
		return

	coda = null

	if host._spell_theme == null and not is_active():
		host._play_music(host.music_by_mood.get(host.mood))


func wake(host: Soundscape) -> void:
	if not is_silent_until_wake:
		return

	is_silent_until_wake = false

	if host._spell_theme == null and not is_active():
		host._play_music(host.music_by_mood.get(host.mood))
