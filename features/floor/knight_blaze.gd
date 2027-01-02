class_name KnightBlaze
extends Node3D
## The power on a blade of the forsworn knight (owner, 2027-01-01: "fazer raio nas adagas e fogo na
## espada grande, ai na terceira fase combinar os 2"): the great sword burns from the guard to the
## point, lightning crackles along the daggers, and in the last phase both have both. It is lit as
## the blade comes to his hand, runs up it, and goes out as he puts it away; its fire is blue, and
## turns purple with him. The steel is the one he had; what falls off it is of KnightSwordFlare.
## Drawing only. Numbers of Claude, the owner chose none.

const LOOK: Shader = preload("res://features/floor/knight_blaze.gdshader")
const BURNS: StringName = &"burns"
const HEAT: StringName = &"heat"
const CHARGE: StringName = &"charge"
const BLOWN: StringName = &"blown"
## By weapon: where the steel begins and ends from the grip, half its width and how high the fire
## burns off it (m); how it lies from the grip, for the dagger is bent away from its handle; and how
## far the sheet goes past it: below, above and to each side.
const STEEL: Dictionary[StringName, Vector4] = {
	KnightArms.SWORD: Vector4(0.13, 1.4, 0.056, 0.62),
	KnightArms.DAGGERS: Vector4(0.1, 0.59, 0.027, 0.34),
}
const LIES: Dictionary[StringName, Transform3D] = {
	KnightArms.SWORD: Transform3D.IDENTITY,
	KnightArms.DAGGERS: Transform3D(Basis(Vector3.BACK, -0.436), Vector3(-0.131, 0.0, 0.0)),
}
const ROOM: Dictionary[StringName, Vector3] = {
	KnightArms.SWORD: Vector3(0.25, 0.85, 1.15),
	KnightArms.DAGGERS: Vector3(0.3, 0.5, 0.6),
}
## How long (s) the fire takes to run up the blade and to go out, and how fast it takes heat in a
## cut and cools after it (per second).
const LIGHTS_IN: float = 0.45
const DIES_IN: float = 0.25
const HEATS: float = 12.0
const COOLS: float = 3.0
## How far the way of the blade blows the fire back (per m/s), and how fast it gives in to it.
const DRAG: float = 0.16
const GIVES: float = 14.0
## The light of the fire: still, and in a cut.
const LIGHT: Vector2 = Vector2(1.5, 4.0)
const LIGHT_RANGE: float = 6.0

static var _sheets: Dictionary[StringName, ArrayMesh] = {}

var _sheet: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D
var _middle: Vector3
## What is asked of it (fire, lightning), and what there is.
var _asked: Vector2 = Vector2.ZERO
var _burns: float = 0.0
var _charge: float = 0.0
var _heat: float = 0.0
## The share of his fury in its colour: what is asked, and what there is.
var _asked_fury: float = 0.0
var _fury: float = 0.0
var _is_hot: bool = false
var _blown: Vector3 = Vector3.UP
var _was_at: Vector3 = Vector3.INF
var _seconds: float = 0.0


func _init(weapon: StringName) -> void:
	var steel: Vector4 = STEEL[weapon]

	name = "KnightBlaze"
	_middle = LIES[weapon] * (Vector3.UP * lerpf(steel.x, steel.y, 0.6))
	_sheet.mesh = _lay(weapon)
	_sheet.transform = LIES[weapon]
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the shader lays the sheet round the blade, whatever way the eye is
	_sheet.custom_aabb = AABB(Vector3(-1.2, -0.5, -1.2), Vector3(2.4, 3.2, 2.4))
	_sheet.visible = false
	add_child(_sheet)

	if weapon == KnightArms.SWORD:
		_add_light()


## So much fire and so much lightning from now on (0 to 1 each).
func light_up(fire: float, volt: float) -> void:
	_asked = Vector2(fire, volt)
	set_process(true)


## It cuts: it burns higher and crackles more.
func stoke(is_hot: bool) -> void:
	_is_hot = is_hot


## Its lightning is of this colour, and its fire blue or, little by little, purple.
func tint(power: Color, is_raging: bool) -> void:
	_asked_fury = float(is_raging)
	_sheet.set_instance_shader_parameter(&"power", power)
	set_process(true)


func is_lit() -> bool:
	return _asked != Vector2.ZERO


## How much of the blade is on fire now (0 to 1).
func burning() -> float:
	return _burns


func _process(delta: float) -> void:
	var here: Vector3 = to_global(_middle)
	var way: Vector3 = Vector3.ZERO

	if _was_at.is_finite() and delta > 0.0:
		way = (here - _was_at) / delta

	_was_at = here
	_seconds += delta
	_blown = _blown.lerp((Vector3.UP - way * DRAG).limit_length(1.0), 1.0 - exp(-GIVES * delta))
	_burns = _toward(_burns, _asked.x, delta)
	_charge = _toward(_charge, _asked.y, delta)
	_heat = move_toward(_heat, float(_is_hot), (HEATS if _is_hot else COOLS) * delta)
	_fury = move_toward(_fury, _asked_fury, delta / KnightModel.KINDLE_SECONDS)
	_sheet.visible = _burns > 0.0 or _charge > 0.0
	_sheet.set_instance_shader_parameter(BURNS, _burns)
	_sheet.set_instance_shader_parameter(CHARGE, _charge)
	_sheet.set_instance_shader_parameter(HEAT, _heat)
	_sheet.set_instance_shader_parameter(BLOWN, _blown)
	_sheet.set_instance_shader_parameter(KnightPower.HUE, _fury)

	if _light != null:
		_burn_around()

	if not _sheet.visible and not is_lit():
		_fury = _asked_fury
		_was_at = Vector3.INF
		set_process(false)


static func _toward(now: float, asked: float, delta: float) -> float:
	return move_toward(now, asked, delta / (LIGHTS_IN if asked > now else DIES_IN))


## The light of the fire on what is around, never still.
func _burn_around() -> void:
	var flicker: float = 0.85 + 0.1 * sin(_seconds * 23.0) + 0.08 * sin(_seconds * 41.0 + 1.3)

	_light.visible = _burns > 0.0
	_light.light_color = KnightPower.fire_of(_fury)
	_light.light_energy = lerpf(LIGHT.x, LIGHT.y, _heat) * _burns * flicker


func _add_light() -> void:
	_light = OmniLight3D.new()
	_light.light_energy = 0.0
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.visible = false
	_light.position = _middle
	add_child(_light)


## A sheet of it that only stands there, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()

	sheet.mesh = _lay(KnightArms.SWORD)
	sheet.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	sheet.set_instance_shader_parameter(BURNS, 1.0)
	sheet.set_instance_shader_parameter(CHARGE, 1.0)

	return sheet


## All its corners are at the grip and only its shader takes them from there: whatever else is laid
## over the pieces of a body, as when he is cut in two (EmberSplit), finds nothing to draw.
static func _lay(weapon: StringName) -> ArrayMesh:
	if not _sheets.has(weapon):
		var tool: SurfaceTool = SurfaceTool.new()
		var look: ShaderMaterial = KnightPower.painted(LOOK)

		look.render_priority = 2
		look.set_shader_parameter(&"steel", STEEL[weapon])
		look.set_shader_parameter(&"room", ROOM[weapon])
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(look)

		for corner in KnightPyre.CORNERS:
			tool.set_uv(corner)
			tool.add_vertex(Vector3.ZERO)

		_sheets[weapon] = tool.commit()

	return _sheets[weapon]
