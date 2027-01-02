class_name GearSounds
extends RefCounted
## Hero gear and body fall cues on the Effects bus: shield raise, weapon draw/sheath/grip switch,
## and the muffled thud when the hero falls. Keeps WeaponHands and PlayerCombat compact.

const BUS: StringName = &"Effects"
const SHIELD_RAISE: AudioStream = preload("res://art/audio/blows/shield_raise.tres")
const WEAPON_DRAW: AudioStream = preload("res://art/audio/blows/weapon_draw.tres")
const WEAPON_SHEATH: AudioStream = preload("res://art/audio/blows/weapon_sheath.tres")
const BODY_FALL: AudioStream = preload("res://art/audio/creatures/body_fall.tres")
const SHIELD_RAISE_DB: float = -4.0
const WEAPON_DRAW_DB: float = -4.0
const WEAPON_SHEATH_DB: float = -4.5
const HERO_FALL_DB: float = -8.0
const HERO_FALL_PITCH: float = 0.92


static func play_shield_raise(host: Node) -> AudioStreamPlayer:
	return _play(host, SHIELD_RAISE, SHIELD_RAISE_DB)


static func play_draw(host: Node) -> AudioStreamPlayer:
	return _play(host, WEAPON_DRAW, WEAPON_DRAW_DB)


static func play_sheath(host: Node) -> AudioStreamPlayer:
	return _play(host, WEAPON_SHEATH, WEAPON_SHEATH_DB)


static func play_switch(host: Node, to_armed: bool) -> AudioStreamPlayer:
	return play_draw(host) if to_armed else play_sheath(host)


static func play_grip_if(host: Node, changed: bool) -> AudioStreamPlayer:
	return play_draw(host) if changed else null


static func play_hero_fall(host: Node) -> AudioStreamPlayer:
	return _play(host, BODY_FALL, HERO_FALL_DB, HERO_FALL_PITCH)


static func _play(
	host: Node, stream: AudioStream, volume_db: float, pitch: float = 1.0
) -> AudioStreamPlayer:
	var player: AudioStreamPlayer

	if host == null or not host.is_inside_tree() or stream == null:
		return null

	player = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = BUS
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	host.add_child(player)
	player.play()

	return player
