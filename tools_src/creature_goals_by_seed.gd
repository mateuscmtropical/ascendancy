extends SceneTree
## Relatório das metas de dificuldade do andar 1 em várias sementes: as mesmas lutas e os mesmos
## limites de tests/unit/test_creature_balance.gd (que roda só CreatureFight.FIGHT_SEED), cada uma
## com cada semente, e quantas sementes passam em cada meta. Uma meta que só passa numa semente
## mede sorte, não dificuldade. Não muda nada no jogo nem nas metas: só imprime.
## Mudou uma meta no teste: mude a linha dela em GOALS.
## Uso: godot --headless --audio-driver Dummy --path . -s tools_src/creature_goals_by_seed.gd
##      [-- --seeds=1100,1137,1174,1211,1248] [--only=nome_da_meta]

const FIGHT_SCENE_PATH: String = "res://tests/shots/creature_fight.tscn"
const FIXED_FPS: String = "60"
const SEEDS_ARGUMENT: String = "--seeds="
const ONLY_ARGUMENT: String = "--only="
const DEFAULT_SEEDS: PackedInt32Array = [1100, 1137, 1174, 1211, 1248]
const NL: String = "\n"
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
		var summary: FightSummary = _fight(goal, fight_seed)
		var is_met: bool = summary != null and _checks[goal.check].call(goal, summary)

		passed += int(is_met)
		print(
			(
				"  %-18s semente %d  %s  %s"
				% [goal.name, fight_seed, "passa" if is_met else "FALHA", _line_of(summary)]
			)
		)

	print("META %-18s %d/%d sementes" % [goal.name, passed, seeds.size()])


func _fight(goal: Dictionary, fight_seed: int) -> FightSummary:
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
	var lines: Array

	OS.execute(OS.get_executable_path(), arguments, output)
	lines = Array(str(output[0]).split(NL)).filter(
		func(line: String) -> bool: return line.begins_with(CreatureFight.DATA_PREFIX)
	)

	if lines.size() != 1:
		return null

	return FightSummary.from_data(
		JSON.parse_string(lines[0].trim_prefix(CreatureFight.DATA_PREFIX))
	)


func _line_of(summary: FightSummary) -> String:
	return summary.line() if summary != null else "sem placar (erro na luta)"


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


func _wins_under(goal: Dictionary, summary: FightSummary) -> bool:
	return summary.has_player_won() and summary.health_lost_share < goal.limit


func _wins_over(goal: Dictionary, summary: FightSummary) -> bool:
	return summary.has_player_won() and summary.health_lost_share > goal.limit


func _wins_between(goal: Dictionary, summary: FightSummary) -> bool:
	var share: float = summary.health_lost_share

	return summary.has_player_won() and share >= goal.limit and share <= goal.top


func _dies(_goal: Dictionary, summary: FightSummary) -> bool:
	return summary.has_player_died


func _does_not_win(_goal: Dictionary, summary: FightSummary) -> bool:
	return not summary.has_player_won()


func _wins(_goal: Dictionary, summary: FightSummary) -> bool:
	return summary.has_player_won()


func _is_brought_down(_goal: Dictionary, summary: FightSummary) -> bool:
	return summary.has_player_died or summary.health_lost_share >= 1.0
