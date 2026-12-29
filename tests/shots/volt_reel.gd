extends SpellReel
## Real wheel and action events. Only the camera yaw and pitch follow the group.
var _bolt: VoltSnapSpell

var _last: int
var _frames: int
var _total: int
var _worst: int
var _peak: int
var _gpu: Array[float] = []
var _times: Array[int] = []


func _run() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	await _open_world()
	if OS.get_cmdline_user_args().has("--warm"):
		for frame in 240:
			await RenderingServer.frame_post_draw
	print("VOLT start ", Engine.get_process_frames())
	_get_ready()
	_caption.position = Vector2(36, 648)
	_caption.add_theme_font_override("font", ThemeDB.fallback_font)
	_caption.add_theme_color_override("font_color", Color.WHITE)
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_font_size_override(&"font_size", 23)
	_bolt = _player.get_node("VoltSnapSpell")
	_bolt.level_reached.connect(_log_level)
	_bolt.landed.connect(_log_contact)
	_bolt.released.connect(_log_cast)
	_player.get_node("UnarmedFighter").move_started.connect(_log_move)
	_player.get_node("QuickCast").cast_struck.connect(_log_spell)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	if OS.get_cmdline_user_args().has("--bench"):
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		RenderingServer.frame_post_draw.connect(_measure)
	await _wait(1.3)
	_say("VOLT SNAP    /    Segure Q  ·  aponte  ·  clique")
	_send(RAGGED, 3, 11.0, false)
	await _wait(0.45)
	if OS.get_cmdline_user_args().has("--bench"):
		# Keep the benchmark independent of pointer movement during long frames.
		_player.get_node("QuickCast").pick(_bolt)
		await _tap(&"quick_cast")
	else:
		await _click_slice(7)
	_say("Clique    →    toque em Q    →    C")
	await _wait(0.33)
	await _tap(&"spell_wheel")
	await _wait(0.33)
	await _tap(&"quick_cast")
	await _wait(1.15)
	await _clear()
	await _level(1, "Impulso", 0.55)
	await _level(2, "Salto entre alvos", 0.87)
	await _level(3, "Bifurcação e queda", 1.40)
	_say("Raio    →    espada    →    raio    →    rajada")
	_send(GOBLIN, 3, 4.5)
	await _wait(0.32)
	await _tap(&"quick_cast")
	Input.action_press(&"move_forward")
	await _wait(0.29)
	await _tap(CUT)
	await _wait(0.32)
	Input.action_release(&"move_forward")
	await _tap(&"quick_cast")
	await _wait(0.35)
	await _click_slice(5)
	await _wait(1.0)
	if _frames:
		_gpu.sort()
		_times.sort()
		var mid: int = _frames >> 1
		print(
			"VOLT median ms ",
			_times[mid] / 1000.0,
			" GPU median ms ",
			_gpu[mid],
			" GPU max ms ",
			_gpu.back()
		)
		print(
			"VOLT bench frames ",
			_frames,
			" fps ",
			_frames * 1e6 / _total,
			" worst ms ",
			_worst / 1000.0,
			" peak MiB ",
			_peak >> 20
		)
	get_tree().quit()


func _level(rank: int, title: String, duration: float) -> void:
	var points: int = VoltSnapSpell.LEVELS.intelligence[rank - 1]
	_learn(points)
	_send(SLIME, 3, 8.5, false)
	_say("Carga %s    /    INT %d    ·    %s" % [FireballLevels.NUMERALS[rank], points, title])
	await _wait(0.42)
	if rank == 1 and not OS.get_cmdline_user_args().has("--bench"):
		_send_action(&"spell_wheel", true)
		await _wait(SpellWheel.OPEN_HOLD_SECONDS + 0.12)
		_point_at(7)
		await _wait(0.16)
		_send_action(CUT, true)
		_send_action(&"spell_wheel", false)
		await _wait(duration)
		_send_action(CUT, false)
	else:
		await _hold(&"quick_cast", duration)
	await _wait(1.1)
	await _clear()


func _log_contact(target: Creature, tier: HitFreeze.Tier) -> void:
	print("VOLT contact ", _seconds, " ", target.name, " stop ", tier)


func _log_cast(_energy: float) -> void:
	print("VOLT release ", _seconds, " charge ", _bolt.level, " combo ", _bolt.sequence)


func _log_move(move: UnarmedFighter.Move) -> void:
	print("VOLT melee ", _seconds, " ", FighterMoves.Move.keys()[move])


func _log_spell(spell: QuickSpell) -> void:
	print("VOLT spell ", _seconds, " ", spell.name)


func _log_level(rank: int) -> void:
	print("VOLT stage ", _seconds, " ", rank, " coil ", is_instance_valid(_bolt._charge))


func _measure() -> void:
	var now: int = Time.get_ticks_usec()
	var elapsed: int = now - _last
	_last = now
	if _bolt._charge == null and not get_tree().has_group(&"volt_active"):
		return
	_times.append(elapsed)
	_gpu.append(
		RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	)
	_frames += 1
	_total += elapsed
	_worst = maxi(_worst, elapsed)
	_peak = maxi(
		_peak, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	)
