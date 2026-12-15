extends SceneTree
## Relatório das metas de dificuldade do andar 1 em várias sementes: as mesmas lutas e os mesmos
## limites de tests/unit/test_creature_balance.gd (que roda só a semente fixa da cena, 1100),
## cada uma com cada semente, e quantas sementes passam em cada meta. Uma meta que só passa
## numa semente mede sorte, não dificuldade. Não muda nada no jogo nem nas metas: só imprime.
## Mudou uma meta no teste: mude a linha dela em GOALS.
## Lê o placar pelo texto que a luta imprime (LUTA e LUTA_DATA de CreatureFight), sem carregar as
## classes da luta: num script -s elas não compilam (os autoloads ainda não existem).
## Uso: godot --headless --audio-driver Dummy --path . -s tools_src/creature_goals_by_seed.gd
##      [-- --seeds=1100,1137,1174,1211,1248] [--only=nome_da_meta]

const FIGHT_SCENE_PATH: String = "res://tests/shots/creature_fight.tscn"
const FIXED_FPS: String = "60"
const SEEDS_ARGUMENT: String = "--seeds="
const ONLY_ARGUMENT: String = "--only="
const DEFAULT_SEEDS: PackedInt32Array = [1100, 1137, 1174, 1211, 1248]
const NL: String = "\n"
const LINE_PREFIX: String = "LUTA "
const DATA_PREFIX: String = "LUTA_DATA "
## Cada meta: luta (bicho, tática, bando, bandos) e o critério, com os limites do teste.
const GOALS: Array[Dictionary] = [
	{
		name = "boar_sword_1",
		creature = "boar",
		tactic = "sword",
		pack = 1,
		check = "win_under",
		limit = 0.4
	},
	{
		name = "boar_sword_2",
		creature = "boar",
		tactic = "sword",
		pack = 2,
		check = "win_over",
		limit = 0.27
	},
	{
		name = "slime_sword_1",
		creature = "slime",
		tactic = "sword",
		pack = 1,
		check = "win_under",
		limit = 0.15
	},
	{
		name = "slime_sword_5",
		creature = "slime",
		tactic = "sword",
		pack = 5,
		check = "win_under",
		limit = 0.15
	},
	{
		name = "slime_guard_5",
		creature = "slime",
		tactic = "guard",
		pack = 5,
		check = "win_over",
		limit = 0.15
	},
	{
		name = "slime_guard_5x2",
		creature = "slime",
		tactic = "guard",
		pack = 5,
		groups = 2,
		check = "died"
	},
	{
		name = "wolf_guard_2",
		creature = "wolf",
		tactic = "guard",
		pack = 2,
		check = "win_under",
		limit = 0.5
	},
	{
		name = "wolf_guard_4",
		creature = "wolf",
		tactic = "guard",
		pack = 4,
		check = "win_over",
		limit = 0.3
	},
	{
		name = "wolf_guard_4x2",
		creature = "wolf",
		tactic = "guard",
		pack = 4,
		groups = 2,
		check = "died"
	},
	{name = "goblin_guard_4", creature = "goblin", tactic = "guard", pack = 4, check = "not_won"},
	{name = "goblin_guard_1", creature = "goblin", tactic = "guard", pack = 1, check = "won"},
	{name = "goblin_magic_4", creature = "goblin", tactic = "magic", pack = 4, check = "won"},
	{
		name = "goblin_magic_4x2",
		creature = "goblin",
		tactic = "magic",
		pack = 4,
		groups = 2,
		check = "brought_down"
	},
	{
		name = "bandit_sword_3",
		creature = "bandit",
		tactic = "sword",
		pack = 3,
		check = "win_over",
		limit = 0.6
	},
	{
		name = "bandit_guard_3",
		creature = "bandit",
		tactic = "guard",
		pack = 3,
		check = "win_between",
		limit = 0.15,
		top = 0.6
	},
	{
		name = "bandit_guard_3x2",
		creature = "bandit",
		tactic = "guard",
		pack = 3,
		groups = 2,
		check = "died"
	},
]

var _checks: Dictionary[String, Callable] = {
	"win_under": _wins_under,
	"win_over": _wins_over,
	"win_between": _wins_between,
	"died": _dies,
	"not_won": _does_not_win,
	"won": _wins,
	"brought_down": _is_brought_down,
}


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: PackedInt32Array = _seeds_in(arguments)
	var only: String = _value_of(arguments, ONLY_ARGUMENT)

	for goal in GOALS.filter(func(entry: Dictionary) -> bool: return only in ["", entry.name]):
		_report(goal, seeds)

	quit()


func _report(goal: Dictionary, seeds: PackedInt32Array) -> void:
	var passed: int = 0

	for fight_seed in seeds:
		var score: Dictionary = _fight(goal, fight_seed)
		var is_met: bool = not score.is_empty() and _checks[goal.check].call(goal, score)

		passed += int(is_met)
		print(
			(
				"  %-18s semente %d  %s  %s"
				% [
					goal.name,
					fight_seed,
					"passa" if is_met else "FALHA",
					score.get("line", "sem placar (erro na luta)"),
				]
			)
		)

	print("META %-18s %d/%d sementes" % [goal.name, passed, seeds.size()])


## O placar da luta (o dicionário de FightSummary.to_data, mais "line", a linha legível); vazio se
## a luta não imprimiu placar.
func _fight(goal: Dictionary, fight_seed: int) -> Dictionary:
	var arguments: PackedStringArray = [
		"--headless",
		"--audio-driver",
		"Dummy",
		"--fixed-fps",
		FIXED_FPS,
		"--path",
		ProjectSettings.globalize_path("res://"),
		FIGHT_SCENE_PATH,
		"--",
		"--creature=%s" % goal.creature,
		"--tactic=%s" % goal.tactic,
		"--pack=%d" % goal.pack,
		"--groups=%d" % goal.get("groups", 1),
		"--seed=%d" % fight_seed,
	]
	var output: Array = []
	var lines: PackedStringArray
	var data: Array
	var score: Dictionary

	OS.execute(OS.get_executable_path(), arguments, output)
	lines = str(output[0]).split(NL)
	data = _lines_with(lines, DATA_PREFIX)

	if data.size() != 1:
		return {}

	score = JSON.parse_string(data[0])
	score["line"] = "".join(_lines_with(lines, LINE_PREFIX))

	return score


func _lines_with(lines: PackedStringArray, prefix: String) -> Array:
	return (
		Array(lines)
		. filter(func(line: String) -> bool: return line.begins_with(prefix))
		. map(func(line: String) -> String: return line.trim_prefix(prefix))
	)


func _seeds_in(arguments: PackedStringArray) -> PackedInt32Array:
	var text: String = _value_of(arguments, SEEDS_ARGUMENT)

	if text.is_empty():
		return DEFAULT_SEEDS

	return PackedInt32Array(Array(text.split(",")).map(func(part: String) -> int: return int(part)))


func _value_of(arguments: PackedStringArray, prefix: String) -> String:
	var found: Array = Array(arguments).filter(
		func(argument: String) -> bool: return argument.begins_with(prefix)
	)

	return "" if found.is_empty() else str(found[0]).trim_prefix(prefix)


func _won(score: Dictionary) -> bool:
	return int(score.kills) == int(score.total) and not score.has_player_died


func _wins_under(goal: Dictionary, score: Dictionary) -> bool:
	return _won(score) and score.health_lost_share < goal.limit


func _wins_over(goal: Dictionary, score: Dictionary) -> bool:
	return _won(score) and score.health_lost_share > goal.limit


func _wins_between(goal: Dictionary, score: Dictionary) -> bool:
	var share: float = score.health_lost_share

	return _won(score) and share >= goal.limit and share <= goal.top


func _dies(_goal: Dictionary, score: Dictionary) -> bool:
	return score.has_player_died


func _does_not_win(_goal: Dictionary, score: Dictionary) -> bool:
	return not _won(score)


func _wins(_goal: Dictionary, score: Dictionary) -> bool:
	return _won(score)


func _is_brought_down(_goal: Dictionary, score: Dictionary) -> bool:
	return score.has_player_died or score.health_lost_share >= 1.0
