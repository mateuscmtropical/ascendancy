extends SpellReel
## Real wheel and action events. Only the camera yaw and pitch follow the group.
var _bolt: VoltSnapSpell


func _run() -> void:
	_build_floor()
	var floor_mesh: MeshInstance3D = find_child("Ground", true, false)
	var floor_look: StandardMaterial3D = (
		preload("res://art/materials/haven_paving.tres").duplicate()
	)
	floor_look.uv1_triplanar = false
	floor_look.uv1_scale = Vector3(65, 65, 65)
	floor_look.albedo_color = Color(0.31, 0.41, 0.56)
	floor_mesh.material_override = floor_look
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
	await _wait(1.3)
	_say("VOLT SNAP    /    Segure Q  ·  aponte  ·  clique")
	_send(RAGGED, 3, 11.0, false)
	await _wait(0.45)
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
	get_tree().quit()


func _level(rank: int, title: String, duration: float) -> void:
	var points: int = VoltSnapSpell.LEVELS.intelligence[rank - 1]
	_learn(points)
	_send(SLIME, 3, 8.5, false)
	_say("Carga %s    /    INT %d    ·    %s" % [FireballLevels.NUMERALS[rank], points, title])
	await _wait(0.42)
	if rank == 1:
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
