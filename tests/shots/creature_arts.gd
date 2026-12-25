extends Node3D
## Folha de golpes de um bicho comum (ArtBook): uma linha por golpe, com o corpo de lado em momentos
## do golpe (arma, quase, acerto, logo depois, fim). Sem mundo, sem herói: um alvo parado à frente.
##   godot --path . --resolution 1600x1600 res://tests/shots/creature_arts.tscn --
##   --species=wolf [--role=assassin] [--archer] --out=/tmp/folha.png

const SPECIES: Dictionary = preload("res://tests/shots/creature_fight.gd").SPECIES_BY_NAME
const MORE: Dictionary[String, Creature.Species] = {
	"thresher": Creature.Species.THRESHER,
	"linkmite": Creature.Species.LINKMITE,
	"shelltick": Creature.Species.SHELLTICK,
	"lockjaw": Creature.Species.LOCKJAW,
	"gloamwing": Creature.Species.GLOAMWING,
	"bandit_chief": Creature.Species.BANDIT_CHIEF,
}
const STEP: float = 1.0 / 60.0
const COLUMNS: int = 9
const SIDE: float = PI * 0.5 - 0.45

var _species: Creature.Species = Creature.Species.WOLF
var _role: String = ""
var _is_archer: bool = false
var _out: String = "/tmp/folha.png"


func _ready() -> void:
	_read_arguments()

	var book: Dictionary = _book()
	var tall: float = CreatureStats.HEIGHT_BY_SPECIES.get(_species, 1.8) + 1.1
	var wide: float = maxf(tall * 1.05, 2.6)
	var moves: Array = book["moves"].keys()

	for row in moves.size():
		_lay_row(moves[row], book["moves"][moves[row]], row, Vector2(wide, tall))

	_look_at_all(Vector2(wide * COLUMNS, tall * moves.size()), tall)

	for frame in 12:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out)
	get_tree().quit()


func _book() -> Dictionary:
	var sample: Creature = _spawn(Vector3(0.0, -200.0, 0.0))
	var book: Dictionary = ArtBook.of(sample)

	sample.queue_free()

	return book


func _lay_row(move: StringName, info: Dictionary, row: int, cell: Vector2) -> void:
	var label: Label3D = Label3D.new()
	var times: Array[float] = _moments(info)

	label.text = move
	label.pixel_size = 0.008
	label.position = Vector3(-cell.x * 0.1, -row * cell.y - 0.3, 1.0)
	label.modulate = Color.BLACK
	label.outline_size = 0
	add_child(label)

	for column in times.size():
		var spot: Vector3 = Vector3(column * cell.x, -row * cell.y, 0.0)
		var creature: Creature = _spawn(spot)

		_freeze_at(creature, move, times[column])
		# De volta à casa dela, com o avanço contado na etiqueta.
		creature.global_position.x = spot.x
		creature.global_position.z = 0.0


## Segundos do golpe em que ele é fotografado.
func _moments(info: Dictionary) -> Array[float]:
	var strikes: Array = info["strikes"]
	var from: float = info.get("from", 0.0)
	var end: float = info["recover"] + (strikes[-1].x if not strikes.is_empty() else 0.0)
	var times: Array[float] = []

	if strikes.is_empty():
		for index in COLUMNS:
			times.append(lerpf(from, end, float(index) / (COLUMNS - 1)))

		return times

	for index in 3:
		times.append(lerpf(from, strikes[0].x, 0.3 + index * 0.27))

	for strike: Vector4 in strikes:
		times.append(strike.x + 0.01)
		times.append(strike.x + 0.14)

	times.append(lerpf(strikes[-1].x, end, 0.6))

	return times.slice(0, COLUMNS)


func _spawn(spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()
	var prey: Node3D = Node3D.new()

	add_child(prey)
	prey.global_position = spot + Vector3(sin(SIDE), 0.0, cos(SIDE)) * 2.0
	creature.species = _species
	creature.is_archer = _is_archer
	creature.prey = prey
	creature.tactics = ArmorTactics.of_role(_role) if not _role.is_empty() else null
	creature.position = spot
	creature.rotation.y = SIDE
	add_child(creature)
	creature.set_physics_process(false)

	return creature


func _freeze_at(creature: Creature, move: StringName, second: float) -> void:
	var artist: CreatureArtist = creature._artist
	var player: AnimationPlayer = creature._body._animation_player

	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.active = true

	creature._mood = Creature.Mood.HUNT

	# O espantalho larga o disfarce sozinho quando o quadro roda, e cortaria o golpe.
	if creature._body._model is ThresherModel:
		(creature._body._model as ThresherModel)._wake()
		creature._body._model.set_process(false)

	# O baú dorme até alguém o abrir.
	if creature.tactics is LockjawTactics:
		(creature.tactics as LockjawTactics)._wake(creature)
		creature.set_physics_process(false)

	if creature._body._model.has_method(&"pose"):
		creature._body._model.set_process(false)
		creature._body._model.call(&"pose", 1.0)

	artist._begin(move)
	artist._pace = artist._moves[move].get("pace", 1.0)
	artist._hold_at = INF

	while artist.is_busy() and artist._clock < second:
		creature._physics_process(STEP)
		creature._recover = 0.0

		if creature._body._model.has_method(&"pose"):
			creature._body._model.call(&"pose", STEP)

		if not artist.is_busy() or artist.current() != move:
			break

		if player != null:
			player.advance(STEP)

		if creature._body._leap_tween != null and creature._body._leap_tween.is_valid():
			creature._body._leap_tween.custom_step(STEP)

	if creature._body._leap_tween != null and creature._body._leap_tween.is_valid():
		creature._body._leap_tween.pause()

	creature._body.set_process(false)


func _look_at_all(size: Vector2, tall: float) -> void:
	var camera: Camera3D = Camera3D.new()
	var light: DirectionalLight3D = DirectionalLight3D.new()
	var air: WorldEnvironment = WorldEnvironment.new()

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(size.y, size.x / get_viewport().get_visible_rect().size.aspect())
	camera.position = Vector3(
		size.x * 0.5 - size.x / COLUMNS * 0.5, tall - size.y * 0.5 - 0.5, 30.0
	)
	camera.far = 80.0
	add_child(camera)
	camera.make_current()
	light.rotation = Vector3(-0.8, 0.5, 0.0)
	light.light_energy = 1.3
	add_child(light)
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.62, 0.66, 0.7)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = 0.7
	add_child(air)


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		var value: String = argument.get_slice("=", 1)

		match argument.get_slice("=", 0):
			"--species":
				_species = SPECIES.merged(MORE)[value]
			"--role":
				_role = value
			"--archer":
				_is_archer = true
			"--out":
				_out = value
