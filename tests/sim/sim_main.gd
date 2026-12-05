extends SceneTree
## Entrada do simulador de IA, sem janela e sem som:
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . -s res://tests/sim/sim_main.gd \
##     -- --seed=N --minutes=M --scene=hub|wilds [--speed=K] [--out=relatorio.json]
## Carrega o mundo de verdade, anda com um jogador-robô (SimPlayerBot), lê os bichos e moradores
## (SimRunner) e escreve o relatório JSON (SimReport). `--fixed-fps 60` faz cada quadro valer 1/60 s
## de jogo e rodar o mais rápido que a máquina aguenta.
## Não faz parte do jogo: nada do jogo depende desta pasta.

const EXIT_BAD_ARGUMENTS: int = 2

var _runner: SimRunner
var _errors: SimErrorLog = SimErrorLog.new()
var _options: SimOptions


func _initialize() -> void:
	_options = SimOptions.parse(OS.get_cmdline_user_args())
	_runner = SimRunner.new(self, _options, _errors)
	OS.add_logger(_errors)

	if _runner.load_world():
		return

	printerr("cena desconhecida: %s (use %s)" % [_options.scene_name, ", ".join(SimScenes.names())])
	quit(EXIT_BAD_ARGUMENTS)


func _physics_process(delta: float) -> bool:
	var is_finished: bool = _runner.tick(delta)

	if not is_finished:
		return false

	_write_report()

	return true


func _write_report() -> void:
	var result: Error = _runner.report.write_json(_options.output_path, _errors.groups())

	print("SIM_DONE %s findings=%s" % [_options.output_path, _runner.report.counts_by_type])

	if result != OK:
		printerr("não consegui escrever %s (%s)" % [_options.output_path, error_string(result)])
