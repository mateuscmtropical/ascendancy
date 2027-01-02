extends GutTest
## O duelo do herói de verdade com a armadura viva (tests/shots/armor_duel.tscn), pedido do dono de
## 01/01. Item 38: batendo no meio dos combos dela ele não a fere e apanha; esquivando escapa de
## todos, e a abertura vem depois do fim. Item 35: no nível 7, só com Força, três golpes a
## derrubavam; quantos são precisos agora. Cada duelo roda num processo à parte, com passo fixo e
## semente: o mesmo placar em toda corrida.

const SCENE: String = "res://tests/shots/armor_duel.tscn"
const FIXED_FPS: String = "60"
const NL: String = "\n"
const SEEDS: Array[int] = [1, 2, 3]


func test_striking_between_its_blows_barely_hurts_it_and_costs_the_hero() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var duels: Array = _duels({"tactic": "mash", "role": role})

		assert_lt(_mean(duels, "chain"), 0.25, role + ": quase nada entra no meio do combo dela")
		assert_gt(_mean(duels, "hurts"), 3.0, role + ": quem insiste apanha")


func test_dodging_gets_away_from_every_blow_and_finds_the_opening_at_the_end() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var duels: Array = _duels({"tactic": "patient", "role": role})

		assert_true(duels.all(func(duel: Dictionary) -> bool: return duel["won"]), role)
		assert_lt(_mean(duels, "hurts"), 0.6, role + ": esquivando ele escapa")
		assert_gt(
			_mean(duels, "open") + _mean(duels, "broken"), 0.8, role + ": e bate com ela aberta"
		)


## Itens 45 e 46: os três guerreiros juntos e as três assassinas em revezamento, sem folga; e ainda
## assim ele se esquiva de quase todo golpe, e vence.
func test_dodging_gets_away_from_three_at_once() -> void:
	for role: String in [ArmorTactics.WARRIOR, ArmorTactics.ASSASSIN]:
		var duel: Dictionary = _duel({"tactic": "patient", "role": role, "count": 3})

		assert_true(duel["won"], role)
		assert_gt(duel["throws"], 12.0, role + ": elas não lhe dão folga")
		assert_lt(duel["hurts"], duel["throws"] * 0.1, role + ": quase nenhum golpe pega")


## Eram 2 golpes pelas costas e 3 de frente.
func test_a_strong_hero_of_level_seven_needs_more_than_three_blows() -> void:
	assert_between(int(_duel({"tactic": "back"})["blows"]), 5, 6)
	assert_between(int(_duel({"tactic": "front"})["blows"]), 6, 9)


func test_the_last_hall_takes_more_blows_than_the_yard() -> void:
	var yard: Dictionary = _duel({"tactic": "back", "grade": ArmorRank.Grade.RUSTED})
	var stars: Dictionary = _duel({"tactic": "back", "grade": ArmorRank.Grade.STARBOUND})

	assert_between(int(yard["blows"]), 2, 4, "as de fora são fracas")
	assert_gt(stars["blows"], yard["blows"] * 2.0)


func _duels(arguments: Dictionary) -> Array:
	return SEEDS.map(
		func(seed_number: int) -> Dictionary: return _duel(arguments.merged({"seed": seed_number}))
	)


func _mean(duels: Array, field: String) -> float:
	var total: float = 0.0

	for duel: Dictionary in duels:
		total += float(duel[field]) / duels.size()

	return total


func _duel(arguments: Dictionary) -> Dictionary:
	var command: PackedStringArray = [
		"--headless",
		"--audio-driver",
		"Dummy",
		"--fixed-fps",
		FIXED_FPS,
		"--path",
		ProjectSettings.globalize_path("res://"),
		SCENE,
		"--",
	]
	var output: Array = []
	var lines: PackedStringArray
	var found: int

	for argument: String in arguments:
		command.append("--%s=%s" % [argument, arguments[argument]])

	OS.execute(OS.get_executable_path(), command, output, true)
	lines = String(output[0]).split(NL)
	found = Array(lines).find_custom(
		func(line: String) -> bool: return line.begins_with(ArmorDuel.DATA_PREFIX)
	)
	assert_gt(found, -1, "o duelo acabou: " + str(arguments))

	return JSON.parse_string(lines[found].trim_prefix(ArmorDuel.DATA_PREFIX)) if found >= 0 else {}
