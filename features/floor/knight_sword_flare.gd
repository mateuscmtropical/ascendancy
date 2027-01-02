class_name KnightSwordFlare
extends Node3D
## What the great sword of the forsworn knight gives off (owner, 2026-12-31, on the film he sent:
## "não remodelar a espada, mas adicionar mais efeitos, poder, particulas", and 2027-01-01: "fogo na
## espada grande"): embers that rise off the blade while it is in his hands and pour out of it in a
## cut, sparks that go on along the way of the cut where it bites, a star where he draws it and
## where he holds it up before he lets it fall, and the furrow its point scores in the floor. In the
## last phase all of it is purple and lightning leaps off it at each cut. Drawing only. Numbers of
## Claude, the owner chose none.

const RISING: int = 26
const RISING_SECONDS: float = 1.3
const POURING: int = 96
const POURING_SECONDS: float = 0.8
const SPARKS: int = 30
const SPARK_SECONDS: float = 0.42
const SPARK_SPEED: Vector2 = Vector2(4.0, 17.0)
const LIGHT_ENERGY: float = 6.0
const LIGHT_SECONDS: float = 0.3
const LIGHT_RANGE: float = 6.5
const STAR_SIZE: float = 1.5
const STAR_SECONDS: float = 0.3
const STAR_LIGHT: Color = Color(1.5, 2.6, 3.8)
const FURY_STAR: Color = Color(2.8, 1.9, 3.9)
## For so long (s) they pour out of it as it catches fire.
const CATCHES: float = 0.55
## Bolts off its point at each cut of the last phase.
const BOLTS: int = 3
## The part of the blade the embers come from, about its middle, and its thickness (m).
const BLADE_SHARE: float = 0.44
const BLADE_THICKNESS: Vector2 = Vector2(0.09, 0.02)

var furrow: KnightFurrow

var _tip: Node3D
var _rising: KnightShards
var _pouring: KnightShards
var _sparks: KnightShards
var _light: OmniLight3D = OmniLight3D.new()
var _star: MeshInstance3D = MeshInstance3D.new()
## Of its lightning; none before the last phase.
var _volt: Color = Color.BLACK
var _catching: float = 0.0
var _before: Vector3
var _fading: Tween


func _init(sword: Node3D) -> void:
	name = "KnightSwordFlare"
	_tip = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	var middle: Vector3 = _tip.position * 0.56
	var box: Vector3 = Vector3(BLADE_THICKNESS.x, _tip.position.y * BLADE_SHARE, BLADE_THICKNESS.y)

	_rising = KnightShards.embers(RISING, RISING_SECONDS, KnightPower.FIRE).along(middle, box)
	_rising.thrown(Vector3.UP, 50.0, Vector2(0.1, 0.8), -0.9, 0.5)
	_pouring = KnightShards.embers(POURING, POURING_SECONDS, KnightPower.FIRE).along(middle, box)
	_pouring.thrown(Vector3.UP, 180.0, Vector2(0.3, 2.4), -0.7, 2.0)
	sword.add_child(_rising)
	sword.add_child(_pouring)
	_sparks = KnightShards.embers(SPARKS, SPARK_SECONDS, KnightPower.FIRE, true).in_a_burst()
	_sparks.thrown(Vector3.UP, 20.0, SPARK_SPEED, 7.0, 13.0)
	furrow = KnightFurrow.new()


func _ready() -> void:
	_light.light_color = KnightPower.FIRE
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.top_level = true
	_light.visible = false
	_star.mesh = KnightFangFlash.star_mesh(STAR_LIGHT)
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.top_level = true
	_star.visible = false

	for part: Node3D in [_sparks, _light, _star, furrow]:
		add_child(part)


## The berserk: from now on its fire is purple, and lightning of that colour leaps off it.
func rage(color: Color) -> void:
	_volt = color
	_light.light_color = KnightPower.fire_of(1.0)
	_star.mesh = KnightFangFlash.star_mesh(FURY_STAR)
	furrow.dye(true)

	for embers: KnightShards in [_rising, _pouring, _sparks]:
		embers.tint(KnightPower.fire_of(1.0))


## A frame of the sword: whether it is in his hands, whether it cuts, and how high the floor is. In
## the stop of a blow that landed (delta 0) the furrow waits with him.
func follow(is_held: bool, is_cutting: bool, ground: float, delta: float) -> void:
	_catching = maxf(_catching - delta, 0.0)
	_rising.emitting = is_held
	_pouring.emitting = is_held and (is_cutting or _catching > 0.0)

	if is_held and _tip.is_inside_tree():
		furrow.follow(_tip.global_position, ground, delta)

		if delta > 0.0:
			_before = _tip.global_position
	else:
		# unled, the last flames of it burned on until he drew the sword again (film of 2027-01-01)
		furrow.leave(delta)


## The blade bites now: what it threw off goes on along its way.
func bite() -> void:
	var way: Vector3 = _tip.global_position - _before

	if way.is_zero_approx():
		return

	_sparks.global_position = _tip.global_position
	_sparks.direction = way.normalized()
	_sparks.restart()
	_shine(_tip.global_position)

	if _volt != Color.BLACK:
		KnightBolt.leap(self, _tip.global_position, way, _volt, BOLTS)


## The fire runs up it, out of his hand.
func catch_fire() -> void:
	_catching = CATCHES
	gleam()


## A star on the blade.
func gleam() -> void:
	var opening: Tween = create_tween()

	_star.global_position = _tip.get_parent_node_3d().to_global(_tip.position * 0.85)
	_star.scale = Vector3.ONE * STAR_SIZE * 0.3
	_star.visible = true
	opening.tween_property(_star, ^"scale", Vector3.ONE * STAR_SIZE, STAR_SECONDS * 0.3).set_ease(
		Tween.EASE_OUT
	)
	opening.tween_property(_star, ^"scale", Vector3(0.2, 0.03, 0.2) * STAR_SIZE, STAR_SECONDS * 0.7)
	opening.tween_callback(_star.hide)
	_shine(_star.global_position)


func _shine(at: Vector3) -> void:
	_light.global_position = at
	_light.light_energy = LIGHT_ENERGY
	_light.visible = true

	if _fading != null:
		_fading.kill()

	_fading = create_tween()
	_fading.tween_property(_light, ^"light_energy", 0.0, LIGHT_SECONDS).set_ease(Tween.EASE_IN)
	_fading.tween_callback(_light.hide)
