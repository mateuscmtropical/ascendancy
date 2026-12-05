class_name SimOptions
extends RefCounted
## Argumentos do simulador (depois do `--`): `--chave=valor`, ou só `--chave`.
## --seed=N semente do mundo e do robô; --minutes=M minutos de jogo; --scene=hub|wilds;
## --speed=K tempo acelerado (Engine.time_scale); --out=arquivo.json; --stuck-seconds=S;
## --settle-seconds=S limite (relógio real) para o mundo carregar.

var world_seed: int = 1
var minutes: float = 2.0
var scene_name: String = "hub"
var speed: float = 1.0
var output_path: String = ""
var stuck_seconds: float = 8.0
var settle_seconds: float = 240.0
var cost_probe: bool = true


static func parse(arguments: PackedStringArray) -> SimOptions:
	var options: SimOptions = SimOptions.new()
	var values: Dictionary[String, String] = {}

	for argument in arguments:
		var pair: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)

		values[pair[0]] = pair[1] if pair.size() > 1 else "true"

	options.world_seed = int(values.get("seed", "1"))
	options.minutes = float(values.get("minutes", "2"))
	options.scene_name = values.get("scene", "hub")
	options.speed = maxf(float(values.get("speed", "1")), 0.1)
	options.stuck_seconds = float(values.get("stuck-seconds", "8"))
	options.settle_seconds = float(values.get("settle-seconds", "240"))
	options.cost_probe = values.get("cost-probe", "true") != "false"
	options.output_path = values.get(
		"out", "sim_out/%s_seed%d.json" % [options.scene_name, options.world_seed]
	)

	return options
