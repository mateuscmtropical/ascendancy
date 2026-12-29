class_name EclipseHush
extends Node
## The last blow of the sword of black fire is let go and every sound goes with it, the music too
## (owner, 2026-12-29: "ao soltar tinha que sumir o som total"). It comes back all at once,
## with the blow, when the cut has gone through. It turns the Master bus down by an effect of its
## own: the volume the player chose is never touched, and whatever happens to who struck, the sound
## comes back with this node gone. Under the pause it is lifted. Numbers of Claude.

## The sound is back.
signal broken

const BUS: int = 0
const FALL_SECONDS: float = 0.03
const NOTHING_DB: float = -80.0

var _gain: AudioEffectAmplify = AudioEffectAmplify.new()
var _left: float = 0.0
var _seconds: float = 0.0


static func fall(parent: Node, seconds: float) -> EclipseHush:
	var hush: EclipseHush = EclipseHush.new()

	hush._left = seconds
	parent.add_child(hush)

	return hush


func _enter_tree() -> void:
	_gain.volume_db = 0.0
	AudioServer.add_bus_effect(BUS, _gain)


func _exit_tree() -> void:
	_lift()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_gain.volume_db = 0.0
		NOTIFICATION_UNPAUSED:
			_turn_down()


func _process(delta: float) -> void:
	_seconds += delta
	_left -= delta
	_turn_down()

	if _left <= 0.0:
		_lift()
		set_process(false)
		broken.emit()
		queue_free()


func _turn_down() -> void:
	_gain.volume_db = NOTHING_DB * minf(_seconds / FALL_SECONDS, 1.0)


func _lift() -> void:
	for index in range(AudioServer.get_bus_effect_count(BUS) - 1, -1, -1):
		if AudioServer.get_bus_effect(BUS, index) == _gain:
			AudioServer.remove_bus_effect(BUS, index)
