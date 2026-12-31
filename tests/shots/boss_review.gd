extends "res://tests/shots/boss_poses.gd"
## Amostra o mesmo clipe em dois ângulos. O relógio de amostragem não
## depende da taxa da tela. Cada tomada termina na recuperação do golpe.

const TAKES := {
	"floor_boss": ["shield_bash", "held_chop"],
	"boss_3": ["body_flop", "bog_hammer"],
	"mini_island": ["stone_sweep", "spear_rush", "tide_stomp", "stone_stab"],
	"mini_east": ["quick_cuts", "long_lunge", "roll_cut", "stab_flurry"],
	"mini_north": ["twin_bite", "rime_breath"],
	"mini_southwest": ["long_charge", "tusk_toss"],
	"mini_south": ["pick_chop", "mine_rush"],
}


func _run() -> void:
	seed(3112)
	var failed := false
	for id: String in TAKES:
		if _arguments.has("--boss") and _arguments["--boss"] != id:
			continue
		var boss := Boss.new(StringName(id))
		add_child(boss)
		boss.set_physics_process(false)
		await get_tree().process_frame
		var player := boss._boss_body()._animation_player
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var size: float = BossCatalog.of(id)["size"]
		var aim := Vector3.UP * size * 0.95
		_camera.look_at_from_position(aim + Vector3(0, 0.7, 5.2) * size, aim)
		for angle in [56.0, -82.0]:
			boss.rotation_degrees.y = angle
			for move: String in TAKES[id]:
				if not player.has_animation(move):
					push_error("Missing clip %s / %s" % [id, move])
					failed = true
					continue
				player.play(move, 0.0)
				var clip := player.get_animation(move)
				print("PROBE ", id, " ", move, " ", clip.length, " ", angle)
				# Se a recuperação encurtar, manter as tomadas seguintes
				# alinhadas nos dois lados da comparação.
				var spec: Dictionary = BossCatalog.of(id)["moves"][move]
				var end: float = spec["strikes"][-1].x + spec["recover"]
				for frame in ceili(end * 60.0):
					player.seek(minf(frame / 60.0, clip.length), true)
					await get_tree().process_frame
		boss.queue_free()
		await get_tree().process_frame
	print("BOSS REVIEW ", "FAILED" if failed else "COMPLETE")
	get_tree().quit(1 if failed else 0)
