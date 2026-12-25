extends Node
## Closes the game. With the renderer on a thread of its own (driver/threads/thread_model=2, worth
## up to a third of the fps) Godot 4.7.2 aborts on every normal exit: the render thread owns the
## RenderingDevice, but the display server frees it from the main one ("finalize can only be called
## from the render thread"). No setting avoids it, so the system ends the process instead, and gives
## the memory back. Nothing is lost: settings, defeated bosses and quests are written when they
## change, and what is written now and then (the explored map) listens to closing.
## Tools and tests that call get_tree().quit() themselves close as before, with their exit code.

## The game is about to end: last chance to write.
signal closing

const THREAD_MODEL: String = "rendering/driver/threads/thread_model"
const SEPARATE_THREAD: int = 2


func _ready() -> void:
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func quit() -> void:
	closing.emit()

	if not is_cut_short():
		get_tree().quit()

		return

	OS.kill(OS.get_process_id())


## Whether the engine's own way out would crash. A film being recorded needs it anyway, to close
## the file; headless there is no RenderingDevice.
func is_cut_short() -> bool:
	return (
		ProjectSettings.get_setting(THREAD_MODEL) == SEPARATE_THREAD
		and RenderingServer.get_rendering_device() != null
		and Engine.get_write_movie_path() == ""
	)
