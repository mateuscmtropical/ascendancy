extends GutTest
## O ícone de um item não pode segurar o quadro de quem pede (o saque de uma explosão pede vários).

const ITEMS: Array[StringName] = [&"wood", &"stone", &"hide"]
const MOST_FRAMES: int = 600

var _icons: ItemIcons


func before_each() -> void:
	_icons = ItemIcons.new()
	add_child_autofree(_icons)


func test_the_icon_comes_at_once_and_its_model_later() -> void:
	var icon: Texture2D = _icons.icon_for(&"wood")

	assert_not_null(icon)
	assert_true(_icons.is_busy(), "o modelo fica para a thread")
	await _wait_until_ready()
	assert_eq(_pictures(), 1, "o modelo chegou")
	assert_same(_icons.icon_for(&"wood"), icon, "a mesma textura, agora com o modelo")
	assert_false(_icons.is_busy(), "ícone pronto não é feito de novo")


func test_one_picture_per_frame_and_all_of_them_in_the_end() -> void:
	var most_at_once: int = 0
	var before: int = 0

	ITEMS.map(_icons.icon_for)

	for _frame in MOST_FRAMES:
		await get_tree().process_frame
		most_at_once = maxi(most_at_once, _pictures() - before)
		before = _pictures()

		if not _icons.is_busy():
			break

	assert_eq(_pictures(), ITEMS.size())
	assert_eq(most_at_once, 1)


func _wait_until_ready() -> void:
	for _frame in MOST_FRAMES:
		if not _icons.is_busy():
			return

		await get_tree().process_frame


func _pictures() -> int:
	return _icons.find_children("*", "Camera3D", true, false).size()

class PendingIconScreen:
	extends Node
	var icons: ItemIcons

	func _ready() -> void:
		icons = ItemIcons.shared_in(self)


## A world that closes in the same frame as construction must also release the unattached cache.
## Check the synchronous lifetime boundary so a delayed free does not retain a temporary orphan
## beyond the end of teardown.
func test_closing_owner_before_deferred_add_releases_cache_immediately() -> void:
	var world := Node3D.new()
	var screen := PendingIconScreen.new()
	world.add_child(screen)
	add_child(world)
	var icons: ItemIcons = screen.icons
	assert_false(icons.is_inside_tree(), "the add_child is still deferred")
	world.free()
	assert_false(is_instance_valid(world), "the world was closed")
	assert_false(is_instance_valid(icons), "the detached cache must be released immediately")
	assert_engine_error_count(0)
	await wait_process_frames(2)
	# Keep a failing control from leaving the cache behind.
	if is_instance_valid(icons):
		icons.free()


class PausedIconLoader:
	extends ResourceFormatLoader
	const PATH := "res://pending_icon.regressionicon"
	var entered := Semaphore.new()
	var release := Semaphore.new()

	func _get_recognized_extensions() -> PackedStringArray:
		return PackedStringArray(["regressionicon"])

	func _handles_type(_type: StringName) -> bool:
		return true

	func _get_resource_type(path: String) -> String:
		return "PackedScene" if path == PATH else ""

	func _exists(path: String) -> bool:
		return path == PATH

	func _load(
		_path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int
	) -> Variant:
		entered.post()
		release.wait()
		return PackedScene.new()


## Close the owner while its detached cache is locked by the real threaded model-loading method.
## A synthetic ResourceFormatLoader gates the call rather than racing a particular disk/mesh.
func test_closing_owner_joins_the_detached_caches_pending_model() -> void:
	var loader := PausedIconLoader.new()
	ResourceLoader.add_resource_format_loader(loader, true)
	var world := Node3D.new()
	var screen := PendingIconScreen.new()
	var exiting := Semaphore.new()
	world.tree_exiting.connect(exiting.post, CONNECT_ONE_SHOT)
	world.add_child(screen)
	add_child(world)
	var icons: ItemIcons = screen.icons
	assert_false(icons.is_inside_tree(), "the cache has not joined its owner yet")
	var task: int = OwnThreads.start(icons._load.bind(PausedIconLoader.PATH))
	icons._task = task

	var began: bool = false
	# Avoid hanging the whole suite if a future engine stops recognizing synthetic loaders.
	var deadline: int = Time.get_ticks_msec() + 3000
	while not began and Time.get_ticks_msec() < deadline:
		began = loader.entered.try_wait()
		if not began:
			OS.delay_msec(1)
	assert_true(began, "the actual model-loading method has entered the loader")
	if not began:
		loader.release.post()
		OwnThreads.wait_for(task)
		world.free()
		if is_instance_valid(icons):
			icons.queue_free()
		ResourceLoader.remove_resource_format_loader(loader)
		return

	var finish := Thread.new()
	finish.start(func() -> void:
		exiting.wait()
		# Keep the worker inside the method during tree_exiting. This also lets the fixed
		# teardown join the task; no reliance on the original model's load time.
		OS.delay_msec(200)
		loader.release.post()
	)
	world.free()
	finish.wait_to_finish()
	assert_false(OwnThreads._tasks.has(task), "the pending task was joined by owner teardown")
	assert_false(is_instance_valid(icons), "the detached cache is gone when the owner closes")
	await wait_process_frames(2)
	assert_false(is_instance_valid(icons), "the cache cannot return through the deferred add")
	assert_engine_error_count(0)

	# Leave even a failing negative control without worker/task/resource-loader leaks.
	OwnThreads.wait_for(task)
	if is_instance_valid(icons):
		icons.free()
	ResourceLoader.remove_resource_format_loader(loader)


## In production picture_taken is emitted from _process, after the cache entered the owner.
## A requesting screen can close synchronously in its callback; other screens keep the shared
## texture, and queuing the normal scene closure releases the cache after the signal unwinds.
func test_attached_cache_keeps_its_picture_when_a_requesting_screen_closes() -> void:
	var world := Node3D.new()
	var screen_a := PendingIconScreen.new()
	var screen_b := PendingIconScreen.new()
	var received: Array[bool] = []
	world.add_child(screen_a)
	world.add_child(screen_b)
	add_child(world)
	var icons: ItemIcons = screen_a.icons
	assert_same(screen_b.icons, icons, "both requesting screens share the deferred cache")
	await wait_process_frames(2)
	assert_true(icons.is_inside_tree(), "the real drawing path runs only after attachment")
	assert_same(icons.get_parent(), world)

	icons.picture_taken.connect(func() -> void:
		screen_a.free()
		received.append(is_instance_valid(icons) and screen_b.icons == icons)
	, CONNECT_ONE_SHOT)
	var picture: Texture2D = icons.icon_for(&"wood")
	for _frame in MOST_FRAMES:
		if not icons.is_busy():
			break
		await get_tree().process_frame

	assert_eq(received, [true] as Array[bool], "the real emitted signal closed only its requester")
	assert_false(is_instance_valid(screen_a))
	assert_same(screen_b.icons.icon_for(&"wood"), picture, "the other screen still has the picture")
	assert_false(icons.is_busy())
	world.queue_free()
	await wait_process_frames(2)

	assert_false(is_instance_valid(world))
	assert_false(is_instance_valid(icons))
	assert_engine_error_count(0)
