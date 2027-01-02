class_name HallGateTake
extends RefCounted
## A tomada da grade (KeepHallsFilm, "grade"): o herói entra no primeiro salão, ela cai atrás dele,
## as armaduras caem e ela sobe. A câmera olha a porta de dentro do salão.

const FROM: Vector3 = Vector3(20.6, 0.05, 12.0)
const INSIDE: Vector3 = Vector3(60.0, 1.6, 12.0)
const SEEN_FROM: Vector3 = Vector3(33.4, 2.1, 9.4)
const SEEN_AT: Vector3 = Vector3(23.4, 2.0, 12.2)
## Até onde ele anda, no máximo por quanto tempo, e o quanto se vê da grade no chão e depois.
const STOP_AT: float = 29.0
const WALK_SECONDS: float = 5.0
const SHUT_SECONDS: float = 1.6
const RISE_SECONDS: float = 4.0
const DEADLY: float = 9999.0
const STEP: StringName = &"move_forward"


## Devolve o quadro em que começou.
static func play(halls: KeepHalls, player: PlayerController, lens: Camera3D) -> int:
	var band: HallGuards = halls.guards["Hall of oaths"]
	var gate: HallGate = halls.seals.gates["Hall of oaths"]
	var first: int = Engine.get_process_frames()
	var gone: float = 0.0

	lens.make_current()
	lens.look_at_from_position(halls.to_global(SEEN_FROM), halls.to_global(SEEN_AT))
	Input.action_press(STEP)

	while gone < WALK_SECONDS and halls.to_local(player.global_position).x < STOP_AT:
		await player.get_tree().physics_frame
		gone += player.get_physics_process_delta_time()

	Input.action_release(STEP)
	await player.get_tree().create_timer(SHUT_SECONDS).timeout
	print("GRADE fechada=%s aos %.1f s" % [not gate.is_open, gone])

	for guard in band.band().duplicate():
		guard.vitals.take_damage(DEADLY)

	await player.get_tree().create_timer(RISE_SECONDS).timeout
	print("GRADE aberta=%s, no alto %.2f m" % [gate.is_open, gate.height()])

	return first
