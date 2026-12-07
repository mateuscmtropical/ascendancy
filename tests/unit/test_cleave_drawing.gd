extends GutTest
## Corte desenhado: o risco do mouse vira inclinação, largura e rumo da lâmina; o que ela parte
## desce a ladeira dela; a tela fecha e a música some enquanto se desenha; e o golpe riscado para o
## mundo num quadro, o toque rápido não.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const HILL: PackedScene = preload("res://art/destruction/sliced_hill.gltf")
const SCREEN_HEIGHT: float = 1000.0
const AHEAD: float = 16.0
const SLOPE: float = PI / 6.0

var _stage: Node3D


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	_stage = Node3D.new()
	add_child_autofree(_stage)
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_a_tap_without_a_stroke_cuts_flat_through_the_middle() -> void:
	var stroke: CleaveStroke = CleaveStroke.new()

	stroke.extend(Vector2(20.0, -20.0), SCREEN_HEIGHT)

	assert_false(stroke.is_drawn())
	assert_eq(stroke.middle(), Vector2.ZERO)


func test_the_stroke_gives_the_same_blade_drawn_from_either_end() -> void:
	var rising: CleaveStroke = _stroke(Vector2(-150.0, 150.0), Vector2(150.0, -150.0))
	var falling_back: CleaveStroke = _stroke(Vector2(150.0, -150.0), Vector2(-150.0, 150.0))

	assert_almost_eq(rising.ends()[0], Vector2(-0.15, 0.15), Vector2.ONE * 0.02)
	assert_almost_eq(falling_back.ends()[0], rising.ends()[0], Vector2.ONE * 0.02)
	assert_almost_eq(falling_back.ends()[1], rising.ends()[1], Vector2.ONE * 0.02)
	assert_almost_eq(rising.middle().length(), 0.0, 0.02)


## A lâmina saía do peito, deitada no rumo: só a inclinação era a do risco, e o corte caía longe.
## Agora o que a câmera vê embaixo do risco, perto ou longe, está no plano do corte.
func test_the_blade_cuts_what_is_under_the_line_on_the_screen() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var cleave: CleaveSpell
	var camera: Camera3D
	var blades: Array[Impact] = []
	var plane: Plane
	var ends: Array[Vector2]
	var screen: Vector2 = get_viewport().get_visible_rect().size

	_stage.add_child(player)
	cleave = player.get_node("CleaveSpell")
	camera = player.find_children("*", "Camera3D", true, false)[0]
	cleave.slashed.connect(blades.append)
	await wait_physics_frames(10)
	cleave.begin_charge()
	cleave.draw_stroke(Vector2(-0.3, -0.25) * screen.y)
	_draw_on(cleave)
	await wait_physics_frames(3)
	ends = cleave.stroke.ends()
	cleave.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	cleave.release()
	await wait_seconds(CleaveSpell.SWEEP_SECONDS + 0.05)

	assert_eq(blades.size(), 1)
	plane = blades[0].blade_plane()

	for share in [0.0, 0.5, 1.0]:
		var spot: Vector2 = screen / 2.0 + ends[0].lerp(ends[1], share) * screen.y
		var sight: CleaveSight = cleave.sights[0]
		var ray: Vector3 = sight.left.lerp(sight.right, share).normalized()

		assert_almost_eq(plane.distance_to(sight.eye + ray * 5.0), 0.0, 0.01)
		assert_almost_eq(plane.distance_to(sight.eye + ray * 60.0), 0.0, 0.05)
		assert_almost_eq(
			camera.unproject_position(sight.eye + ray * 20.0).distance_to(spot),
			0.0,
			screen.y * 0.06,
			"on the drawn line at %.1f" % share
		)


func test_the_stroke_stays_on_the_screen_and_never_grows_without_end() -> void:
	var stroke: CleaveStroke = _stroke(Vector2.ZERO, Vector2(5000.0, 5000.0))

	for index in 600:
		stroke.extend(Vector2(30.0 * signf(sin(index * 0.2)), 0.0), SCREEN_HEIGHT)

	assert_eq(stroke.tip.y, CleaveStroke.REACH.y)
	assert_between(stroke.tip.x, -CleaveStroke.REACH.x, CleaveStroke.REACH.x)
	assert_lte(stroke.points.size(), CleaveStroke.MAX_POINTS)


func test_a_tilted_blade_has_the_right_side_up_and_its_plane_holds_it() -> void:
	var blade: Impact = Impact.new(Vector3(0.0, 1.4, 0.0), Vector3.FORWARD, 0.7, 3000.0, 20.0)

	assert_almost_eq(blade.side_axis(), Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_almost_eq(blade.blade_plane().normal, Vector3.UP, Vector3.ONE * 0.001)

	blade.roll = SLOPE

	assert_almost_eq(blade.side_axis().y, sin(SLOPE), 0.001, "the right side goes up")
	assert_almost_eq(blade.blade_plane().distance_to(blade.origin + blade.side_axis()), 0.0, 0.001)
	assert_lt(blade.push_direction_at(Vector3(2.0, 5.0, -8.0)).x, -0.9, "what it frees slides down")


func test_a_tilted_cut_leaves_the_hill_on_the_slope_that_was_drawn() -> void:
	var hill: FracturedBuilding = FracturedBuilding.new()
	var blade: Impact = Impact.new(
		Vector3(0.0, 2.5, AHEAD), Vector3.FORWARD, 0.7, 3000.0, AHEAD * 2.0
	)
	var plane: Plane
	var stumps: Array

	hill.model = HILL
	hill.linked_sections = []
	hill.sliced_sections = ["Hill"]
	_stage.add_child(hill)
	await wait_physics_frames(2)
	blade.half_width = 12.0
	blade.roll = SLOPE
	plane = blade.blade_plane()
	Destruction.strike(blade, _stage)
	stumps = hill.find_children("*", "BreakablePiece", true, false).filter(
		func(piece: BreakablePiece) -> bool: return not piece.is_loose
	)

	assert_lt(stumps.size(), hill.find_children("*", "BreakablePiece", true, false).size())
	assert_lt(
		stumps.map(_height_over.bind(plane)).max(),
		PlaneSlicer.MIN_SLIVER + 0.05,
		"nothing that stays stands above the tilted blade"
	)


func test_a_tilted_blade_only_lays_the_grass_on_its_low_side() -> void:
	var blade: Impact = Impact.new(Vector3(0.0, 1.4, 0.0), Vector3.FORWARD, 0.7, 3000.0, 20.0)
	var rising: Vector2
	var falling: Vector2

	blade.half_width = 8.0

	assert_eq(WildsSpellMarks.grass_reach(blade, 1.4), Vector2(-8.0, 8.0), "flat: both sides")
	assert_eq(WildsSpellMarks.grass_reach(blade, 6.0), Vector2.ZERO, "too high to touch it")

	blade.roll = SLOPE
	rising = WildsSpellMarks.grass_reach(blade, 1.4)
	blade.roll = -SLOPE
	falling = WildsSpellMarks.grass_reach(blade, 1.4)

	assert_lt(rising.x, -6.0)
	assert_between(rising.y, 0.0, 1.0, "the side that goes up spares it")
	assert_almost_eq(falling, -Vector2(rising.y, rising.x), Vector2.ONE * 0.001)


func test_drawing_moves_the_stroke_and_not_the_camera() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var wheel: SpellWheel = player.get_node("SpellWheel")
	var cleave: CleaveSpell = player.get_node("CleaveSpell")
	var camera_yaw: Node3D = player.get_node("CameraYaw")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	var yaw: float

	_stage.add_child(player)
	await wait_physics_frames(2)
	wheel.selected_index = wheel.spells.find(cleave)
	wheel.press_cast()
	wheel.press_armed()
	yaw = camera_yaw.rotation.y
	motion.relative = Vector2(300.0, -100.0)
	get_viewport().push_input(motion)
	await wait_process_frames(2)

	assert_true(cleave.stroke.tip.x > 0.0, "the mouse draws")
	assert_eq(camera_yaw.rotation.y, yaw, "the camera waits")

	wheel.cancel_cast()


func test_armed_the_mouse_moves_the_spark_and_the_stroke_starts_where_it_is() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var wheel: SpellWheel = player.get_node("SpellWheel")
	var cleave: CleaveSpell = player.get_node("CleaveSpell")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	var spot: Vector2

	_stage.add_child(player)
	await wait_physics_frames(2)
	wheel.selected_index = wheel.spells.find(cleave)
	wheel.press_cast()
	motion.relative = Vector2(-200.0, 120.0)
	get_viewport().push_input(motion)
	await wait_process_frames(2)
	spot = cleave.stroke.tip

	assert_lt(spot.x, 0.0, "the spark follows the mouse before the click")
	assert_true(cleave.stroke.points.is_empty(), "but nothing is drawn yet")

	wheel.press_armed()
	motion.relative = Vector2(300.0, 0.0)
	get_viewport().push_input(motion)
	await wait_process_frames(2)

	assert_eq(cleave.stroke.points[0], spot, "the stroke starts at the spark")
	assert_gt(cleave.stroke.tip.x, spot.x, "and the held drag draws it")

	wheel.cancel_cast()


func test_the_screen_closes_while_drawing_and_opens_after_giving_up() -> void:
	var spell: CleaveSpell = _spell()
	var drawing: CleaveDrawing = CleaveDrawing.new()

	drawing.cleave_spell = spell
	_stage.add_child(drawing)
	spell.begin_charge()
	_draw_on(spell)
	await wait_seconds(CleaveDrawing.FOCUS_FROM_SECONDS + CleaveDrawing.FOCUS_SECONDS + 0.2)

	assert_almost_eq(drawing.focus_amount(), 1.0, 0.01)
	assert_true(drawing.is_stroke_shown())

	spell.cancel()
	await wait_seconds(CleaveDrawing.OPEN_SECONDS + 0.2)

	assert_eq(drawing.focus_amount(), 0.0)
	assert_false(drawing.is_stroke_shown())
	assert_false(drawing.is_processing(), "nothing runs outside the drawing")


## O risco virava uma reta entre as pontas: curva e zigue-zague cortavam reto.
func test_the_outline_keeps_the_corners_of_the_stroke() -> void:
	var stroke: CleaveStroke = _stroke_through(
		[Vector2(-200, -100), Vector2(0, 100), Vector2(200, -100)]
	)
	var outline: PackedVector2Array = stroke.outline()

	assert_eq(outline.size(), 3, "a V is two blades")
	assert_almost_eq(outline[1], Vector2(0.0, 0.1), Vector2.ONE * 0.01, "the corner stays")


func test_a_long_zigzag_keeps_its_start_and_a_closed_loop_still_cuts() -> void:
	var corners: Array[Vector2] = []
	var loop: Array[Vector2] = []
	var zigzag: CleaveStroke
	var outline: PackedVector2Array

	for index in 8:
		corners.append(Vector2(-300.0 + index * 85.0, 150.0 * (index % 2 * 2 - 1)))

	for index in 9:
		loop.append(Vector2.from_angle(index * TAU / 8.0) * 100.0)

	zigzag = _stroke_through(corners)
	outline = zigzag.outline()

	assert_almost_eq(outline[0], corners[0] / SCREEN_HEIGHT, Vector2.ONE * 0.01, "the start stays")
	assert_lte(outline.size() - 1, CleaveStroke.MAX_PARTS)
	assert_gt(outline.size() - 1, 2, "and it is still a zigzag")
	assert_true(_stroke_through(loop).is_drawn(), "ends together, but it was drawn")


## Com o risco em V, a lâmina cortava a reta entre as pontas, onde nada foi desenhado, e deixava o
## bico do V inteiro.
func test_a_bent_stroke_cuts_along_its_bend_and_not_across_its_chord() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var cleave: CleaveSpell
	var camera: Camera3D
	var cuts: Array[Impact] = []
	var start: Vector2 = Vector2(-0.3, -0.3)
	var corner: Vector2 = Vector2(0.0, -0.1)
	var on_the_arm: Vector3
	var on_the_chord: Vector3

	_stage.add_child(player)
	cleave = player.get_node("CleaveSpell")
	camera = player.find_children("*", "Camera3D", true, false)[0]
	cleave.cut.connect(cuts.append)
	await wait_physics_frames(10)
	cleave.begin_charge()
	cleave.draw_stroke(start * get_viewport().get_visible_rect().size.y)
	_draw_line(cleave, start, corner)
	_draw_line(cleave, corner, Vector2(0.3, -0.3))
	cleave.charge_seconds = CleaveSpell.FULL_CHARGE_SECONDS
	cleave.release()
	on_the_arm = _seen_at(camera, corner.lerp(start, 0.25), 20.0)
	on_the_chord = _seen_at(camera, Vector2(0.0, -0.3), 20.0)
	await wait_seconds(CleaveSpell.SWEEP_SECONDS + 3.0)

	assert_eq(cleave.sights.size(), 2, "one blade per arm of the V")
	assert_gt(_most_energy(cuts, on_the_arm), 0.0, "what is under the drawn arm is cut")
	assert_eq(_most_energy(cuts, on_the_chord), 0.0, "the straight line between the ends is not")


func test_the_music_chokes_while_drawing_and_comes_back_after_the_blow() -> void:
	var spell: CleaveSpell = _spell()
	var hearing: CleaveHearing = CleaveHearing.new()
	var music: int = AudioServer.get_bus_index(&"Music")
	var effects_before: int = AudioServer.get_bus_effect_count(music)

	_stage.add_child(hearing)
	hearing.listen_to(spell)
	spell.begin_charge()
	await wait_seconds(CleaveHearing.CHOKE_FROM_SECONDS + CleaveHearing.CLOSE_SECONDS + 0.2)

	assert_almost_eq(hearing.choke_amount(), 1.0, 0.01, "only the charge is heard")

	spell.release()
	await wait_seconds(CleaveSpell.SWEEP_SECONDS + 0.1)

	assert_almost_eq(hearing.choke_amount(), 1.0, 0.01, "the blow lands in the silence")

	await wait_seconds(CleaveHearing.HOLD_SECONDS + CleaveHearing.RETURN_SECONDS + 0.2)

	assert_eq(hearing.choke_amount(), 0.0)
	assert_eq(AudioServer.get_bus_effect_count(music), effects_before, "the bus is left clean")


func test_only_a_drawn_and_charged_cut_stops_the_world_in_a_frame() -> void:
	var spell: CleaveSpell = _spell()
	var frame: CleaveFrame = CleaveFrame.new()
	var blade: Impact = Impact.new(Vector3.ZERO, Vector3.FORWARD, 0.7, CleaveSpell.MAX_ENERGY, 20.0)

	frame.cleave_spell = spell
	_stage.add_child(frame)
	spell.slashed.emit(blade)

	assert_false(frame.is_showing(), "a tap does not stop the world")

	spell.begin_charge()
	_draw_on(spell)
	spell.cancel()
	spell.slashed.emit(blade)

	assert_true(frame.is_showing())
	assert_false(spell.is_decisive(CleaveSpell.MIN_ENERGY), "nor does a weak one")

	await wait_seconds(ImpactFrame.total_seconds() + 0.2)

	assert_false(frame.is_showing(), "the world comes back")


func _stroke(from: Vector2, to: Vector2) -> CleaveStroke:
	var stroke: CleaveStroke = CleaveStroke.new()

	stroke.extend(from, SCREEN_HEIGHT)

	for _step in 20:
		stroke.extend((to - from) / 20.0, SCREEN_HEIGHT)

	return stroke


func _stroke_through(corners: Array[Vector2]) -> CleaveStroke:
	var stroke: CleaveStroke = CleaveStroke.new()

	stroke.extend(corners[0], SCREEN_HEIGHT)

	for index in corners.size() - 1:
		_extend_in_steps(stroke, corners[index + 1] - corners[index], SCREEN_HEIGHT)

	return stroke


func _extend_in_steps(stroke: CleaveStroke, move: Vector2, screen_height: float) -> void:
	for _step in 30:
		stroke.extend(move / 30.0, screen_height)


## O mouse risca de from a to (alturas de tela a partir do meio).
func _draw_line(spell: CleaveSpell, from: Vector2, to: Vector2) -> void:
	var screen_height: float = get_viewport().get_visible_rect().size.y

	for _step in 30:
		spell.draw_stroke((to - from) / 30.0 * screen_height)


## O ponto do mundo a distance metros da câmera, embaixo de spot na tela.
func _seen_at(camera: Camera3D, spot: Vector2, distance: float) -> Vector3:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var ray: Vector3 = camera.project_ray_normal(screen / 2.0 + spot * screen.y)

	return camera.global_position + ray * distance


func _most_energy(impacts: Array[Impact], point: Vector3) -> float:
	return impacts.map(func(impact: Impact) -> float: return impact.energy_at(point)).max()


func _draw_on(spell: CleaveSpell) -> void:
	var screen_height: float = get_viewport().get_visible_rect().size.y

	for _step in 10:
		spell.draw_stroke(Vector2(0.04, -0.01) * screen_height)


func _spell() -> CleaveSpell:
	var body: Node3D = Node3D.new()
	var spell: CleaveSpell = CleaveSpell.new()

	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


## Até onde o pedaço passa do plano para o lado de cima.
func _height_over(piece: BreakablePiece, plane: Plane) -> float:
	var heights: Array = Array(piece.surfaces().positions()).map(
		func(point: Vector3) -> float: return plane.distance_to(piece.global_transform * point)
	)

	return heights.max()


## Dono: escolher o corte deixava o jogo normal; a cena do corte (tela fechada) só vinha no clique
## seguinte. Agora a escolha já fecha a tela e a câmera não gira com o mouse.
func test_picking_the_cut_closes_the_screen_and_freezes_the_camera() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var wheel: SpellWheel = player.get_node("SpellWheel")
	var cleave: CleaveSpell = player.get_node("CleaveSpell")
	var drawing: CleaveDrawing = player.get_node("CleaveDrawing")
	var camera_yaw: Node3D = player.get_node("CameraYaw")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	var yaw: float

	_stage.add_child(player)
	await wait_physics_frames(2)
	wheel.selected_index = wheel.spells.find(cleave)
	wheel.press_cast()
	yaw = camera_yaw.rotation.y
	motion.relative = Vector2(300.0, -100.0)
	get_viewport().push_input(motion)
	await wait_seconds(CleaveDrawing.FOCUS_SECONDS + 0.1)

	assert_false(cleave.is_charging, "nothing drawn yet")
	assert_almost_eq(drawing.focus_amount(), 1.0, 0.01, "the screen is closed")
	assert_eq(camera_yaw.rotation.y, yaw, "the camera waits for the stroke")

	wheel.cancel_cast()
