extends GutTest
## Reprodução (temporária): monta a mula na praça de verdade, galopa e voa pelo mundo gerado e
## apeia em muitos lugares, conferindo que o jogador fica no chão.

const HUB_SCENE: String = "res://features/hub/hub.tscn"

var _hub: Node
var _player: PlayerController
var _mula: MulaSemCabeca
var _mount: MulaMount
var _streamer: WildsStreamer
var _yaw: Node3D
var _report: PackedStringArray = []
var _worst_under: float = 0.0
var _worst_under_at: Vector3


func before_all() -> void:
	_hub = load(HUB_SCENE).instantiate()
	add_child(_hub)
	_player = _hub.get_node("Player")
	_mula = _hub.get_node("MulaSemCabeca")
	_mount = _mula.get_node("MountReach")
	_streamer = _hub.get_node("WildsStreamer")
	_yaw = _player.get_node("CameraYaw")
	_hub.start_playing(CharacterSelect.Choice.MALE)
	await wait_until(func() -> bool: return _hub.is_settled(), 90.0)
	print("settled chunks=", _streamer.loaded_chunk_count(), " player=", _player.global_position)
	get_tree().physics_frame.connect(_watch)


func after_all() -> void:
	get_tree().physics_frame.disconnect(_watch)
	_release_all()
	print("\n".join(_report))
	_hub.free()


func _release_all() -> void:
	for action in [&"move_forward", &"jump", &"sprint", &"walk", &"crouch"]:
		if InputMap.has_action(action):
			Input.action_release(action)


## Todo quadro de física: quão abaixo do chão do pedaço o corpo está.
func _watch() -> void:
	var ground: float = _streamer.height_at(_player.global_position.x, _player.global_position.z)
	var under: float

	if is_nan(ground):
		return

	under = ground - _player.global_position.y

	if under > _worst_under:
		_worst_under = under
		_worst_under_at = _player.global_position


func _ground_below(point: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 3.0, point + Vector3.DOWN * 400.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary

	query.exclude = [_player.get_rid()]
	hit = _player.get_world_3d().direct_space_state.intersect_ray(query)

	return hit.position.y if not hit.is_empty() else NAN


func _bring_and_mount() -> void:
	if _player.is_riding():
		return

	_mount.summon_to(_player)
	await wait_until(func() -> bool: return not _mount.is_flying_to_caller(), 20.0)
	_mount.toggle_ride(_player)
	await wait_seconds(0.1)


func _turbo() -> void:
	Input.action_press(&"sprint")
	await wait_seconds(0.05)
	Input.action_release(&"sprint")
	await wait_seconds(0.05)
	Input.action_press(&"sprint")
	await wait_seconds(0.05)


## Apeia e confere em 1 s: no chão e na altura dele.
func _dismount_and_check(label: String) -> bool:
	var at: Vector3 = _player.global_position
	var chunk_ground: float = _streamer.height_at(at.x, at.z)
	var ok: bool
	var line: String

	_mount.toggle_ride(_player)
	_release_all()
	await wait_seconds(1.0)

	var now: Vector3 = _player.global_position
	var ground_now: float = _streamer.height_at(now.x, now.z)
	var ray_ground: float = _ground_below(now)

	ok = (
		_player.is_on_floor()
		and (is_nan(ground_now) or now.y > ground_now - 0.6)
		and not is_nan(ray_ground)
		and absf(now.y - ray_ground) < 0.6
	)
	line = (
		"%s %s off@%s chunk_h=%.2f now=%s chunk_h_now=%.2f ray=%.2f floor=%s worst_under=%.2f@%s"
		% [
			"OK " if ok else "FAIL",
			label,
			at,
			chunk_ground,
			now,
			ground_now,
			ray_ground,
			_player.is_on_floor(),
			_worst_under,
			_worst_under_at
		]
	)
	_report.append(line)
	print(line)
	_worst_under = 0.0

	return ok


func test_gallop_east_and_get_off_many_times() -> void:
	var fails: int = 0
	var yaws: Array[float] = [-PI / 2.0, -PI / 2.0 + 0.6, -PI / 2.0 - 0.6, PI, 0.0, PI / 2.0]

	_player.global_position = _mula.global_position + Vector3(-3.0, 1.0, 0.0)
	await wait_seconds(1.0)

	for round_index in 18:
		await _bring_and_mount()
		_yaw.rotation.y = yaws[round_index % yaws.size()]
		Input.action_press(&"move_forward")

		if round_index % 2 == 0:
			await _turbo()

		await wait_seconds(0.6 + 0.37 * (round_index % 5))

		if not await _dismount_and_check("gallop%d" % round_index):
			fails += 1

	assert_eq(fails, 0)


func test_get_off_in_the_air_after_a_hop_and_in_flight() -> void:
	var fails: int = 0

	for round_index in 6:
		await _bring_and_mount()
		_yaw.rotation.y = -PI / 2.0 + round_index
		Input.action_press(&"move_forward")
		await wait_seconds(1.0)
		Input.action_press(&"jump")
		await wait_seconds(0.05)
		Input.action_release(&"jump")

		if round_index % 2 == 1:
			await wait_seconds(0.1)
			Input.action_press(&"jump")
			await wait_seconds(1.5)

		await wait_seconds(0.15)

		if not await _dismount_and_check("air%d" % round_index):
			fails += 1

	assert_eq(fails, 0)


func test_get_off_right_after_crossing_a_chunk_border() -> void:
	var fails: int = 0

	for round_index in 6:
		var start_coords: Vector2i

		await _bring_and_mount()
		_yaw.rotation.y = -PI / 2.0 + 0.9 * round_index
		Input.action_press(&"move_forward")
		await _turbo()
		start_coords = _coords()
		await wait_until(func() -> bool: return _coords() != start_coords, 8.0)

		if not await _dismount_and_check("border%d" % round_index):
			fails += 1

	assert_eq(fails, 0)


func _coords() -> Vector2i:
	return WildsChunk.coords_of(_player.global_position.x, _player.global_position.z)


## Chamada numa encosta: a mula pousa na altura de quem chamou, ao lado (morro acima, enterrada?).
func test_summon_on_a_slope_then_ride_and_get_off() -> void:
	var fails: int = 0
	var spots: Array[Vector3] = _steep_spots(6)

	if _player.is_riding():
		_mount.toggle_ride(_player)
		await wait_seconds(0.5)

	print("steep spots: ", spots)

	for spot in spots:
		var landing: Vector3

		_player.velocity = Vector3.ZERO
		_player.global_position = spot + Vector3.UP * 0.3
		await wait_seconds(0.6)
		_mount.summon_to(_player)
		await wait_until(func() -> bool: return not _mount.is_flying_to_caller(), 20.0)
		landing = _mula.global_position
		_report.append(
			(
				"summon spot=%s player=%s mula=%s ground_at_mula=%.2f"
				% [
					spot,
					_player.global_position,
					landing,
					_streamer.height_at(landing.x, landing.z)
				]
			)
		)
		_mount.toggle_ride(_player)
		await wait_seconds(0.5)
		_report.append(
			"  riding body=%s on_floor=%s" % [_player.global_position, _player.is_on_floor()]
		)

		if not await _dismount_and_check("slope_still"):
			fails += 1

	assert_eq(fails, 0)


## Pontos do mundo gerado perto do jogador em que o lugar de pouso da mula fica bem mais alto.
func _steep_spots(count: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var offset: Vector3 = _player.global_basis * MulaMount.SUMMON_LANDING_OFFSET
	var origin: Vector3 = _player.global_position

	for index in 90000:
		var x: float = origin.x + (index % 300 - 150) * 3.0
		var z: float = origin.z + (floori(index / 300.0) - 150) * 3.0
		var here: float = _streamer.height_at(x, z)
		var there: float = _streamer.height_at(x + offset.x, z + offset.z)

		if is_nan(here) or is_nan(there) or there - here < 1.0:
			continue

		found.append(Vector3(x, here, z))

		if found.size() >= count:
			break

	return found
