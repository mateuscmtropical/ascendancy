extends GutTest
## Every quest of the floor from its giver to the hand-in, in the whole game scene: the giver
## stands on the ground somewhere the hero can stand too, talks when the hero is near, takes the
## deed and pays once. The deeds themselves are played in the tests of each place.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const SAVE: String = "user://test_quest_round.cfg"
const BESIDE: float = 1.6
const FALL_FRAMES: int = 40
const LOAD_SECONDS: float = 20.0

var _hub: Node3D
var _player: PlayerController
var _log: QuestLog
var _dialog: QuestDialog
var _kept_path: String


func before_all() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	_player = _hub.get_node("Player")
	_log = _hub.get_node("QuestLog")
	_hub.start_playing(0)


func after_all() -> void:
	_hub.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	BossLedger.path = _kept_path


func test_every_quest_is_taken_done_and_paid_where_its_giver_stands() -> void:
	var givers: Dictionary[QuestCatalog.Quest, QuestGiver] = {}

	for giver: QuestGiver in _hub.find_children("*", "QuestGiver", true, false):
		assert_false(givers.has(giver.quest), "one giver for each quest")
		givers[giver.quest] = giver
		_dialog = giver.dialog

	for quest: QuestCatalog.Quest in QuestCatalog.QUESTS:
		var title: String = QuestCatalog.QUESTS[quest]["title"]

		if not givers.has(quest):
			fail_test("%s: nobody gives it" % title)

			continue

		await _meet(givers[quest], title)
		_take(givers[quest], title)
		_do(quest)
		assert_eq(givers[quest].mark(), "?", "%s: ready to hand in" % title)
		_hand_in(givers[quest], title)


## Brings the hero beside the giver, on whatever the giver stands on.
func _meet(giver: QuestGiver, title: String) -> void:
	var world: OpenWorld = _hub.get_node("OpenWorld")
	var here: Vector3 = giver.global_position

	world.streamer.load_around(here)
	await wait_physics_frames(3)

	for turn in 8:
		here = giver.global_position
		_player.velocity = Vector3.ZERO
		_player.global_position = (
			here
			+ (
				Vector3(cos(TAU * turn / 8.0), 0.25, sin(TAU * turn / 8.0))
				* Vector3(BESIDE, 1.0, BESIDE)
			)
		)
		await wait_physics_frames(FALL_FRAMES)

		if giver.is_prompt_shown() and _player.is_on_floor():
			break

	assert_true(giver.is_prompt_shown(), "%s: talks to who comes near" % title)
	assert_true(_player.is_on_floor(), "%s: the hero has ground beside the giver" % title)
	assert_almost_eq(
		_player.global_position.y, giver.global_position.y, 1.2, "%s: same ground" % title
	)


func _press(giver: QuestGiver) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = QuestGiver.PROMPT_ACTION
	event.pressed = true
	giver._unhandled_input(event)


func _take(giver: QuestGiver, title: String) -> void:
	assert_eq(giver.mark(), "!", "%s: has something to ask" % title)
	_press(giver)
	assert_true(_dialog.visible, "%s: the talk opens" % title)
	assert_eq(_dialog.quest, giver.quest)
	_dialog.accept()
	assert_false(_dialog.visible)
	assert_has([QuestLog.State.ACTIVE, QuestLog.State.READY], _log.state_of(giver.quest), title)


## What the world tells the log when the deed is done.
func _do(quest: QuestCatalog.Quest) -> void:
	var data: Dictionary = QuestCatalog.QUESTS[quest]
	var species: Array = data["species"]
	var raider: Node = autofree(Node.new())

	if data.has("band"):
		raider.add_to_group(data["band"])

	for deed in int(data["count"]):
		if data.has("item"):
			(_player.get_node(^"Inventory") as Inventory).add_item(data["item"], 1)
		elif species.is_empty():
			_log.achieve(quest)
		else:
			_log.count_kill(species[deed % species.size()], raider)


func _hand_in(giver: QuestGiver, title: String) -> void:
	var bag: Inventory = _player.get_node(^"Inventory")
	var before: int = bag.coins

	_press(giver)
	assert_true(_dialog.visible, "%s: the talk opens again" % title)
	_dialog.hand_in()
	assert_eq(_log.state_of(giver.quest), QuestLog.State.DONE, title)
	# The XP may bring a level, which pays coins of its own.
	assert_gte(bag.coins - before, int(QuestCatalog.QUESTS[giver.quest]["coins"]), title)
	before = bag.coins
	_log.turn_in(giver.quest)
	assert_eq(bag.coins, before, "paid once")
	assert_eq(giver.mark(), "", "%s: nothing more to ask" % title)
