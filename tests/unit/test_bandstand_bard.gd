extends GutTest
## Pedidos do dono (07/12) na praça de verdade: a musicista do coreto tem alaúde nos braços e a
## música sai dela, e as primeiras missões têm quem as peça, com os javalis do fazendeiro por perto.

const AWAY: Array[String] = ["aboard", "farm", "spire", "post", "well", "gate", "kite"]
const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const LONG_STEP: float = 10.0
## Do portão do fazendeiro até os javalis: menos de um minuto de trote.
const BOAR_WALK: float = 250.0

var _hub: Node3D
var _npc: WalkingNpc
var _bard: BandstandBard
var _listener: Node3D


func before_all() -> void:
	_hub = HUB_SCENE.instantiate()
	add_child(_hub)
	_npc = _hub.get_node("Townsfolk/Bard")
	_bard = _npc.get_node("Bandstand")
	_bard.set_process(false)
	_listener = Node3D.new()
	_hub.add_child(_listener)
	_bard.listener = _listener


func after_all() -> void:
	_hub.free()


func test_the_bandstand_bard_holds_the_lute_with_both_hands_by_day() -> void:
	_hear_from(5.0, true)

	var lute: TavernLute = _bard.lute()
	var arms: Array[Node] = lute.get_parent().find_children("*", "TwoBoneIK3D", false, false)
	var height: float = lute.instrument().global_position.y - _npc.global_position.y

	assert_true(lute.is_playing())
	assert_true(_npc.model().is_ancestor_of(lute), "o alaúde está no corpo dela")
	assert_true((arms.back() as TwoBoneIK3D).active, "os braços vão a ele")
	assert_between(height, 0.8, 1.4, "à altura da barriga, de pé")


func test_the_tune_comes_out_of_her_and_fades_with_the_distance() -> void:
	_hear_from(5.0, true)

	var tune: AudioStreamPlayer3D = _bard.tune_player()

	assert_true(tune.playing)
	assert_lt(tune.global_position.distance_to(_bard.lute().instrument().global_position), 0.5)
	assert_true((tune.stream as AudioStreamOggVorbis).loop, "a peça recomeça sozinha")

	_hear_from(BandstandBard.HEARING_DISTANCE + 5.0, true)

	assert_false(tune.playing, "do outro lado da vila não se ouve")


func test_the_town_music_gives_way_near_her_only() -> void:
	_hear_from(5.0, true)

	assert_eq(_bard.soundscape.street_duck_db, BandstandBard.SOUNDSCAPE_DUCK_DB)

	_hear_from(BandstandBard.DUCK_DISTANCES.y + 1.0, true)

	assert_eq(_bard.soundscape.street_duck_db, 0.0)


## The level-up fanfare and the shops hold the world's music to play alone; hers stops with it.
func test_her_tune_stops_while_the_world_music_is_held() -> void:
	var played: float

	_hear_from(5.0, true)
	await wait_seconds(0.4)
	played = _bard.tune_player().get_playback_position()
	_bard.soundscape.hold_music(true)
	_hear_from(5.0, true)
	await wait_physics_frames(3)
	_hear_from(5.0, true)

	assert_gt(played, 0.1, "the tune was playing")
	assert_true(_bard.tune_player().stream_paused)

	_bard.soundscape.hold_music(false)
	_hear_from(5.0, true)

	assert_false(_bard.tune_player().stream_paused)
	assert_gte(_bard.tune_player().get_playback_position(), played, "it goes on, not from the top")


func test_at_night_she_rests_with_the_lute_on_her_back() -> void:
	_hear_from(5.0, false)

	assert_false(_bard.lute().is_playing())
	assert_false(_bard.tune_player().playing)
	assert_eq(_bard.soundscape.street_duck_db, 0.0)


func test_every_first_quest_has_its_giver_standing_in_town() -> void:
	var givers: Array[Node] = _hub.find_children("QuestGiver", "QuestGiver", true, false)
	var asked: Array = givers.map(func(giver: QuestGiver) -> QuestCatalog.Quest: return giver.quest)

	asked.sort()

	assert_eq(asked, QuestCatalog.QUESTS.keys())

	for giver: QuestGiver in givers:
		var quest: Dictionary = QuestCatalog.QUESTS[giver.quest]

		# Estes moram longe: a bordo da Old Barrow, em Westfold, em Spirewick, no posto do norte e em Eastwater.
		if AWAY.any(func(home: String) -> bool: return quest.has(home)):
			continue

		var spot: Vector2 = Vector2(giver.global_position.x, giver.global_position.z)

		assert_true(WildsClearing.HUB_CITY_CUTOUT.has_point(spot), "%s na vila" % giver.quest)
		assert_eq(giver.mark(), "!")


func test_the_farmers_boars_live_a_short_walk_from_him() -> void:
	var creatures: CreatureRings = (_hub.get_node("OpenWorld") as OpenWorld).creatures
	var data: Dictionary = QuestCatalog.QUESTS[QuestCatalog.Quest.BOARS]
	var farmer: Vector2 = Vector2(data["spot"].x, data["spot"].z)
	var boars: int = 0

	for site in creatures._sites:
		var is_near: bool = Vector2(site.spot.x, site.spot.z).distance_to(farmer) < BOAR_WALK

		if site.species == Creature.Species.BOAR and is_near and not site.is_night_only:
			boars += CreatureRings.GROUP_BY_SPECIES[Creature.Species.BOAR].x

	assert_gte(boars, int(data["count"]), "javalis para a missão inteira")


func _hear_from(distance: float, is_day: bool) -> void:
	_listener.global_position = _bard.global_position + Vector3.RIGHT * distance
	_bard.advance(LONG_STEP, is_day)
