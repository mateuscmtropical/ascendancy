extends "res://tests/shots/place_bench.gd"
## Quanto custam os corpos das armaduras vivas: o herói parado na praça das armas da fortaleza com
## CROWD delas andando à frente dele, três de cada classe, a 3 a 9 m, e o mesmo lugar sem nenhuma.
## Vale em qualquer versão: a mesma cena mede a main e o ramo com corpos novos.

const MODEL: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const ROLES: Array[String] = ["warrior", "assassin", "archer", "mage"]
const ROWS: int = 3
const APART: float = 1.8
const DEEP: float = 2.6
const HERO_AT: Vector3 = Vector3(116.0, 25.6, 44.0)
const FIRST_ROW: float = 3.4
const CROWD_SECONDS: float = 8.0


func _run_route() -> void:
	var keep: Node3D = _keep()

	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	await _stand(keep.to_global(HERO_AT))
	_camera().look_toward(keep.to_global(HERO_AT + Vector3(0.0, 1.0, 10.0)))
	_send_away()
	await get_tree().create_timer(1.0).timeout
	await _record("praca_vazia", CROWD_SECONDS)
	_print_drawn("praca_vazia")
	_bring_crowd(keep)
	await get_tree().create_timer(1.0).timeout
	await _record("praca_com_12", CROWD_SECONDS)
	_print_drawn("praca_com_12")


## Os guardas de verdade atacariam o herói e mudariam cada rodada.
func _send_away() -> void:
	for creature: Node in _hub.find_children("*", "Creature", true, false):
		# O chefe fica: a luta dele (BossFight) o procura a cada quadro.
		if not creature is Boss:
			creature.queue_free()


func _bring_crowd(keep: Node3D) -> void:
	for index in ROLES.size() * ROWS:
		var model: LivingArmorModel = MODEL.instantiate()
		var column: float = index % ROLES.size() - (ROLES.size() - 1) * 0.5

		@warning_ignore("integer_division")
		var row: int = index / ROLES.size()

		# Embaralha as classes entre as fileiras: a de trás não é sempre o guerreiro.
		model.role = ROLES[(index + row) % ROLES.size()]
		model.is_statue = true
		model.position = HERO_AT + Vector3(column * APART, 0.0, FIRST_ROW + row * DEEP)
		model.rotation.y = PI
		keep.add_child(model)
		model._animation_player.active = true
		model._animation_player.play(&"Walk")


func _print_drawn(step: String) -> void:
	print(
		(
			"BENCH desenho %s calls=%d tris_m=%.3f vram_mb=%.0f texturas_mb=%.0f malhas_mb=%.0f"
			% [
				step,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
			]
		)
	)
