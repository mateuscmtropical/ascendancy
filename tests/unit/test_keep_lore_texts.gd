extends GutTest
## Audits all player-facing English lore and UI strings of The Forsworn Keep:
## door legends, room titles, carved plaques and prompts, all 16 KeepSets pieces,
## Aldric's boss prizes, Crypt chest items, and Chapter Zero demo screens.

const KEEP_SETS := preload("res://features/inventory/keep_sets.gd")
const APPAREL_TYPES: Array[String] = [
	"Helm",
	"Chest armor",
	"Gauntlets",
	"Greaves",
	"Hood",
	"Overcoat",
	"Chest garment",
	"Gloves",
	"Boots",
]
const PORTUGUESE_CHARS: String = "áàâãéêíóôõúçÁÀÂÃÉÊÍÓÔÕÚÇ"
const PORTUGUESE_WORDS: Array[String] = [
	"cavaleiro",
	"masmorra",
	"castelo",
	"cripta",
	"salao",
	"trono",
	"armadura",
	"espada",
	"escudo",
	"anel",
	"colar",
	"moedas",
	"voce",
	"aqui",
	"portao",
	"jogar",
	"voltar",
	"sair",
	"parede",
	"pedra",
	"tumulo",
]
const MAX_PLAQUE_LINE_LENGTH: int = 64


func test_keep_door_halls_and_boss_banners_are_clean_english() -> void:
	var strings: Dictionary[String, String] = {
		"KeepDoor.ENTER": KeepDoor.ENTER,
		"KeepDoor.LEGEND": KeepDoor.LEGEND,
		"KeepHalls.TITLE": KeepHalls.TITLE,
		"KeepHalls.LEAVE": KeepHalls.LEAVE,
		"BossBanner.TEXT": BossBanner.TEXT,
		"CarvedStone.READ_IT": CarvedStone.READ_IT,
		"DungeonChest.PROMPT": DungeonChest.PROMPT,
		"PlayerCombat.WOKE_AT_KEEP": PlayerCombat.WOKE_AT_KEEP,
		"BossCatalog.boss_2": BossCatalog.of(KeepHalls.BOSS)["name"],
	}

	for label: String in strings:
		_assert_clean_english(strings[label], label)

	for room_key: String in KeepHalls.NAME_BY_ROOM:
		assert_true(HallsPlan.ROOMS.has(room_key), "known room: %s" % room_key)
		_assert_clean_english(KeepHalls.NAME_BY_ROOM[room_key], "room title %s" % room_key)

	var boss_name: String = BossCatalog.of(KeepHalls.BOSS)["name"]
	var defeated_line: String = BossBar.DEFEATED_TEXT % boss_name
	var prize_line: String = BossBar.PRIZE_TEXT % ItemCatalog.info(&"oathbreaker")["name"]

	_assert_clean_english(defeated_line, "BossBar.DEFEATED_TEXT")
	_assert_clean_english(prize_line, "BossBar.PRIZE_TEXT")
	assert_string_contains(boss_name, "Aldric")
	assert_string_contains(boss_name, "Forsworn")
	assert_string_contains(KeepDoor.LEGEND, "Thirteen")
	assert_string_contains(KeepDoor.LEGEND.to_lower(), "fourteenth")
	assert_eq(KeepHalls.NAME_BY_ROOM["Crypt"], "The Thirteen Beds")


func test_all_carved_plaques_have_clean_prose_and_distinct_prompts() -> void:
	var prompts: Dictionary[String, bool] = {}
	var combined: PackedStringArray = []

	assert_eq(HallsDressing.WORDS.size(), 7)

	for index in HallsDressing.WORDS.size():
		var entry: Array = HallsDressing.WORDS[index]
		var room: String = entry[0]
		var text: String = entry[2]
		var prompt: String = entry[4]
		var tag: String = "WORDS[%d] (%s)" % [index, room]

		assert_true(HallsPlan.ROOMS.has(room), "%s unknown room" % tag)
		_assert_clean_english(text, "%s text" % tag)
		_assert_clean_english(prompt, "%s prompt" % tag)
		assert_false(prompts.has(prompt), "duplicate prompt '%s' in %s" % [prompt, tag])
		prompts[prompt] = true
		combined.append(text)

		for line: String in text.split("\n"):
			assert_false(line.is_empty(), "%s empty line" % tag)
			assert_eq(line, line.strip_edges(), "%s untrimmed line" % tag)
			assert_lte(line.length(), MAX_PLAQUE_LINE_LENGTH, "%s line too wide: %s" % [tag, line])

	var all_plaques: String = "\n".join(combined)

	assert_string_contains(all_plaques, "FOURTEEN")
	assert_string_contains(all_plaques, "THE FIRST OATH")
	assert_string_contains(all_plaques, "ALDRIC")
	assert_string_contains(all_plaques, "THE FOURTEENTH")
	assert_false(all_plaques.contains("shut it, and sat down"), "no comma splice in threshold")


func test_all_sixteen_keep_set_pieces_have_consistent_types_and_unique_lore() -> void:
	var names: Dictionary[String, bool] = {}
	var descriptions: Dictionary[String, bool] = {}

	assert_eq(KEEP_SETS.items.size(), 16)

	for item_id: StringName in KEEP_SETS.items:
		var info: Dictionary = ItemCatalog.info(item_id)
		var item_name: String = info["name"]
		var item_type: String = info["type"]
		var item_text: String = info["text"]
		var tag: String = String(item_id)

		_assert_clean_english(item_name, "%s name" % tag)
		_assert_clean_english(item_type, "%s type" % tag)
		_assert_clean_english(item_text, "%s text" % tag, true)
		assert_has(APPAREL_TYPES, item_type, "%s type matches catalog vocabulary" % tag)
		assert_false(names.has(item_name), "duplicate set piece name: %s" % item_name)
		assert_false(descriptions.has(item_text), "duplicate set piece lore: %s" % tag)
		names[item_name] = true
		descriptions[item_text] = true


func test_aldric_prizes_are_clean_and_coherent_with_forsworn_lore() -> void:
	var rewards: Array[StringName] = BossCatalog.rewards_of(KeepHalls.BOSS)
	var all_lore: PackedStringArray = []

	assert_eq(rewards.size(), 5)
	assert_has(rewards, &"oathbreaker")

	for item_id: StringName in rewards:
		var info: Dictionary = ItemCatalog.info(item_id)
		var tag: String = String(item_id)

		assert_false(info.is_empty(), "missing prize info for %s" % tag)
		_assert_clean_english(info["name"], "%s name" % tag)
		_assert_clean_english(info["type"], "%s type" % tag)
		_assert_clean_english(info["text"], "%s text" % tag, true)
		all_lore.append(info["text"])

	var joined: String = " ".join(all_lore)

	assert_string_contains(joined, "Aldric")
	assert_string_contains(joined, "First Oath")
	assert_string_contains(joined, "Fourteenth")


func test_crypt_chest_items_and_keep_jewels_are_clean_english() -> void:
	assert_false(HallsDressing.CHESTS.is_empty())

	for chest: Array in HallsDressing.CHESTS:
		var loot: Dictionary = chest[4]

		for item_id: StringName in loot:
			var info: Dictionary = ItemCatalog.info(item_id)
			var tag: String = String(item_id)

			assert_false(info.is_empty(), "missing chest item %s" % tag)
			_assert_clean_english(info["name"], "%s name" % tag)
			_assert_clean_english(info["type"], "%s type" % tag)
			_assert_clean_english(info["text"], "%s text" % tag, true)

	assert_string_contains(ItemCatalog.info(&"colar_lua")["text"], "Forsworn Keep")
	assert_string_contains(ItemCatalog.info(&"anel_vigia")["text"], "keep")
	assert_string_contains(ItemCatalog.info(&"anel_vigia")["text"], "gate")


func test_demo_screens_and_keep_shortcuts_are_clean_english() -> void:
	var ui_strings: Dictionary[String, String] = {
		"DemoGuide.TITLE_TEXT": DemoGuide.TITLE_TEXT,
		"DemoGuide.COMBAT_TIP": DemoGuide.COMBAT_TIP,
		"DemoGuide.FOOTER_TEXT": DemoGuide.FOOTER_TEXT,
		"DemoGuide.PILL_TEXT": DemoGuide.PILL_TEXT,
		"DemoEndScreen.TITLE_TEXT": DemoEndScreen.TITLE_TEXT,
		"DemoEndScreen.SUBTITLE_TEXT": DemoEndScreen.SUBTITLE_TEXT,
		"DemoEndScreen.DEFAULT_BOSS_NAME": DemoEndScreen.DEFAULT_BOSS_NAME,
		"DemoEndScreen.KEEP_EXPLORING_TEXT": DemoEndScreen.KEEP_EXPLORING_TEXT,
		"DemoEndScreen.REPLAY_TEXT": DemoEndScreen.REPLAY_TEXT,
		"DemoEndScreen.QUIT_TEXT": DemoEndScreen.QUIT_TEXT,
		"SettingsMenu.JUMP_KEEP_TEXT": SettingsMenu.JUMP_KEEP_TEXT,
		"SettingsMenu.RESTART_KEEP_TEXT": SettingsMenu.RESTART_KEEP_TEXT,
	}

	for label: String in ui_strings:
		_assert_clean_english(ui_strings[label], label)

	for row: Array in DemoGuide.controls_rows():
		_assert_clean_english(String(row[0]), "DemoGuide action %s" % row[0])
		_assert_clean_english(String(row[1]), "DemoGuide binding %s" % row[0])

	assert_eq(DemoEndScreen.DEFAULT_BOSS_NAME, BossCatalog.of(KeepHalls.BOSS)["name"])
	assert_string_contains(DemoEndScreen.SUBTITLE_TEXT, "Aldric")
	assert_string_contains(DemoEndScreen.SUBTITLE_TEXT, "Forsworn")
	assert_string_contains(SettingsMenu.JUMP_KEEP_TEXT, "Forsworn Keep")
	assert_string_contains(SettingsMenu.RESTART_KEEP_TEXT, "Forsworn Keep")


func _assert_clean_english(text: String, label: String, expect_period: bool = false) -> void:
	assert_false(text.strip_edges().is_empty(), "%s must not be empty" % label)
	assert_eq(text, text.strip_edges(), "%s must have no outer whitespace" % label)
	assert_false(text.contains("  "), "%s must have no double spaces: '%s'" % [label, text])
	assert_false(text.contains("%"), "%s must have no stray format token: '%s'" % [label, text])
	assert_true(_starts_capitalized(text), "%s must start capitalized: '%s'" % [label, text])

	if expect_period:
		assert_true(text.ends_with("."), "%s must end with a period: '%s'" % [label, text])

	for index in PORTUGUESE_CHARS.length():
		var bad: String = PORTUGUESE_CHARS[index]
		assert_false(text.contains(bad), "%s contains Portuguese char '%s'" % [label, bad])

	var lowered: String = text.to_lower()
	var tokens: PackedStringArray = _word_tokens(lowered)

	for word: String in PORTUGUESE_WORDS:
		assert_false(word in tokens, "%s contains Portuguese word '%s'" % [label, word])


static func _starts_capitalized(text: String) -> bool:
	for index in text.length():
		var ch: String = text[index]
		var upper: String = ch.to_upper()
		var lower: String = ch.to_lower()

		if upper != lower:
			return ch == upper

	return false


static func _word_tokens(text: String) -> PackedStringArray:
	var cleaned: String = ""

	for index in text.length():
		var ch: String = text[index]
		var code: int = ch.unicode_at(0)
		var is_letter: bool = (code >= 97 and code <= 122) or (code >= 65 and code <= 90)

		cleaned += ch if is_letter else " "

	return cleaned.split(" ", false)
