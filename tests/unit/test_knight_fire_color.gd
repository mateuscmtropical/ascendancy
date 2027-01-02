extends GutTest
## The fire of the forsworn knight has his colour, whatever burns with it (owner, 2027-01-01: "O
## fogo do Aldric tem que ser azul, e quando ele vai pra terceira barra de vida ficar roxo com
## ele"): the sword, what it leaves in the air, what he throws, the floor and the light of it all.

const STEP: float = 1.0 / 60.0
const KNIGHT: String = "res://features/floor"
const TONES: String = "knight_fire.gdshaderinc"
## Between them these set on fire all that his sword does, by so many seconds of each.
const BLOWS: Dictionary[StringName, float] = {
	&"held_overhead": 1.5, &"falling_judgement": 1.5, &"flying_crescent": 1.1, &"oath_rift": 2.2
}
## What is drawn as fire, and what is drawn in the light of it.
const FIRES: Array[Shader] = [
	KnightBlaze.LOOK, KnightPyre.LOOK, KnightCrescent.LOOK, WaveRing.FLAMES
]
const LIT: Array[Shader] = [KnightImpact.GROUND, KnightImpact.COLUMN]

var _boss: Boss
var _model: KnightModel
var _hazards: BossHazards
## By shader, the share of his fury in each fire seen.
var _hues: Dictionary[Shader, Array] = {}
## By what it is of, each colour seen.
var _colors: Dictionary[String, Array] = {}


func before_each() -> void:
	var target: Node3D = Node3D.new()

	_hues.clear()
	_colors.clear()
	add_child_autofree(target)
	target.position = Vector3(0.0, 0.0, 8.0)
	_boss = Boss.new(&"boss_2")
	_boss.prey = target
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.seed_random(7)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_hazards = BossHazards.new()
	add_child_autofree(_hazards)
	_hazards.set_physics_process(false)
	_hazards.watch(_boss)
	_boss.rouse()
	_model = _boss._boss_body()._model

	for tick in ceili(Boss.RISE_SECONDS / STEP) + 3:
		_boss._physics_process(STEP)

	_boss.phase = 2
	_boss._weapon = KnightArms.SWORD
	_boss._boss_body().arm(KnightArms.SWORD)


func test_all_of_it_is_blue_and_in_the_last_phase_purple(
	is_raging: bool = use_parameters([false, true])
) -> void:
	if is_raging:
		_boss.phase = 3
		_model.kindle()

	_blaze()._process(1.0)
	_look_at_the_sword()

	for blow in BLOWS:
		_perform(blow, BLOWS[blow])
		_look_around()

	for fire: Shader in FIRES + [KnightArms.CUT]:
		assert_has(_hues, fire)

		for hue: float in _hues.get(fire, []):
			assert_eq(hue, float(is_raging), fire.resource_path)

	for kind: String in ["OmniLight3D", "KnightShards", "KnightFurrow", "BladeTrail", "shader"]:
		assert_has(_colors, kind)

		for color: Color in _colors.get(kind, []):
			assert_true(_is_of_his_fire(color, is_raging), "%s: %s" % [kind, color])


## Little by little, as the rest of him, and not from one frame to the next.
func test_the_fire_on_the_blade_turns_purple_with_him() -> void:
	var blaze: KnightBlaze = _blaze()
	var light: OmniLight3D = blaze._light

	blaze._process(1.0)
	assert_eq(_hue_of(blaze._sheet), 0.0)
	assert_eq(light.light_color, KnightPower.FIRE)
	_model.kindle()
	blaze._process(KnightModel.KINDLE_SECONDS * 0.5)
	assert_almost_eq(_hue_of(blaze._sheet), 0.5, 0.01)
	blaze._process(KnightModel.KINDLE_SECONDS)

	assert_eq(_hue_of(blaze._sheet), 1.0)
	assert_true(light.light_color.is_equal_approx(KnightPower.FURY_FIRE))


## With the daggers in his hands as he swears, it is purple from the guard up when he draws it.
func test_a_sword_drawn_in_the_last_phase_burns_purple_from_the_start() -> void:
	var blaze: KnightBlaze = _blaze()

	_model.arm(KnightArms.DAGGERS)
	blaze._process(1.0)
	_model.kindle()
	blaze._process(STEP)
	_model.arm(KnightArms.SWORD)
	blaze._process(STEP)

	assert_eq(_hue_of(blaze._sheet), 1.0)


## The blow and the fury come in the same instant, and which of them was first was a matter of
## frames: the floor burst in blue round who was purple already (film of 2027-01-01).
func test_as_he_swears_the_floor_bursts_in_the_fire_of_his_fury() -> void:
	_model._animation_player.play(Boss.VOW_CLIP)

	for tick in ceili(Boss.VOW_BLAST.x / STEP) + 2:
		_model._animation_player.advance(STEP)
		_model.wake()._process(STEP)

	_look_around()

	assert_false(_model.is_kindled())
	assert_eq(_hues.get(KnightPyre.LOOK, []).max(), 1.0)
	assert_eq(_model.wake().find_children("*", "KnightRoots", false, false).size(), 1, "and both")

	for color: Color in _colors.get("shader", [Color.BLUE]):
		assert_true(_is_of_his_fire(color, true), str(color))


## The roots of his lightning ended in orange embers on the floor.
func test_no_shader_of_his_has_a_warm_colour_of_its_own() -> void:
	var tone: RegEx = RegEx.create_from_string("vec[34]\\(([0-9.]+), ([0-9.]+), ([0-9.]+)")
	var seen: int = 0

	for file: String in DirAccess.get_files_at(KNIGHT):
		if (
			not file.begins_with("knight_")
			or file.get_extension() not in ["gdshader", "gdshaderinc"]
		):
			continue

		for line: String in FileAccess.get_file_as_string(KNIGHT.path_join(file)).split("\n"):
			if file == TONES or "source_color" in line:
				for found: RegExMatch in tone.search_all(line):
					seen += 1
					assert_lte(float(found.get_string(1)), float(found.get_string(3)), file + line)

	assert_gt(seen, 12, "its tones and the colours of the others")


func _blaze() -> KnightBlaze:
	return _model.arms()._pieces[KnightArms.SWORD][0]["blaze"]


func _hue_of(sheet: GeometryInstance3D) -> float:
	var hue: Variant = sheet.get_instance_shader_parameter(KnightPower.HUE)

	return 0.0 if hue == null else hue


func _is_of_his_fire(color: Color, is_raging: bool) -> bool:
	if is_raging:
		return color.b >= color.r and color.r > color.g

	return color.b > color.g and color.g > color.r


func _look_at_the_sword() -> void:
	var piece: Dictionary = _model.arms()._pieces[KnightArms.SWORD][0]
	var star: StandardMaterial3D = _model._flare._star.mesh.surface_get_material(0)

	_note(_hues, KnightArms.CUT, piece["look"].get_shader_parameter(KnightPower.HUE))
	_note(_colors, "BladeTrail", piece["stream"].color)
	_note(_colors, "star", star.albedo_color)


## All that burns round him now.
func _look_around() -> void:
	for root: Node in [_model._flare, _model.wake(), _model.sword(), _hazards]:
		for part: Node in root.find_children("*", "Node3D", true, false):
			if part is OmniLight3D and part.light_energy > 0.0:
				_note(_colors, "OmniLight3D", part.light_color)
			elif part is KnightShards:
				for share: float in [0.0, 0.2, 0.5, 0.9]:
					_note(_colors, "KnightShards", part.color_ramp.sample(share))
			elif part is KnightFurrow:
				_note(_colors, "KnightFurrow", part.color)
				_note(_hues, KnightPyre.LOOK, _hue_of(part))
			elif part is MeshInstance3D:
				_look_at(part)


func _look_at(sheet: MeshInstance3D) -> void:
	var look: ShaderMaterial = sheet.get_active_material(0) as ShaderMaterial

	if look != null and look.shader in FIRES:
		_note(_hues, look.shader, _hue_of(sheet))
	elif look != null and look.shader in LIT:
		_note(_colors, "shader", sheet.get_instance_shader_parameter(&"power"))


func _note(where: Dictionary, what: Variant, value: Variant) -> void:
	if not where.has(what):
		where[what] = []

	where[what].append(value)


## The blow as he does it, with what it throws and what it leaves.
func _perform(blow: StringName, seconds: float) -> void:
	_boss._start_move(blow)
	_boss._tempo.rest()

	for tick in ceili(seconds / STEP):
		_boss._physics_process(STEP)
		_hazards._physics_process(STEP)
		_model._animation_player.advance(STEP)
		_model._process(STEP)
		_model.wake()._process(STEP)

		for thrown in _hazards.get_children():
			if thrown is KnightCrescent or thrown is KnightRift or thrown is WaveRing:
				thrown.set_physics_process(false)
				thrown._physics_process(STEP)
