class_name KnightSwordFlare
extends Node3D
## What the great sword of the forsworn knight gives off (owner, 2026-12-31, on the film he sent:
## "não remodelar a espada, mas adicionar mais efeitos, poder, particulas"): splinters of light that
## fall off the blade while it is in his hands and pour out of it in a cut, sparks that go on along
## the way of the cut where it bites, a star where he draws it and where he holds it up before he
## lets it fall, and the furrow its point scores in the floor. Drawing only. Numbers of Claude, the
## owner chose none.

const FALLING: int = 16
const FALLING_SECONDS: float = 1.1
const POURING: int = 84
const POURING_SECONDS: float = 0.6
const SPARKS: int = 30
const SPARK_SECONDS: float = 0.42
const SPARK_SPEED: Vector2 = Vector2(4.0, 17.0)
const LIGHT_ENERGY: float = 6.0
const LIGHT_SECONDS: float = 0.3
const LIGHT_RANGE: float = 6.5
const STAR_SIZE: float = 1.5
const STAR_SECONDS: float = 0.3
## The part of the blade the splinters come from, about its middle, and its thickness (m).
const BLADE_SHARE: float = 0.44
const BLADE_THICKNESS: Vector2 = Vector2(0.09, 0.02)

var furrow: KnightFurrow

var _tip: Node3D
var _falling: KnightShards
var _pouring: KnightShards
var _sparks: KnightShards
var _light: OmniLight3D = OmniLight3D.new()
var _star: MeshInstance3D = MeshInstance3D.new()
var _color: Color
var _before: Vector3
var _fading: Tween


func _init(sword: Node3D, color: Color) -> void:
	name = "KnightSwordFlare"
	_color = color
	_tip = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	var middle: Vector3 = _tip.position * 0.56
	var box: Vector3 = Vector3(BLADE_THICKNESS.x, _tip.position.y * BLADE_SHARE, BLADE_THICKNESS.y)

	_falling = KnightShards.new(FALLING, FALLING_SECONDS, color).along(middle, box)
	_falling.thrown(Vector3.DOWN, 60.0, Vector2(0.05, 0.35), 0.9, 0.2)
	_pouring = KnightShards.new(POURING, POURING_SECONDS, color).along(middle, box)
	_pouring.thrown(Vector3.UP, 180.0, Vector2(0.3, 2.4), 2.2, 2.0)
	sword.add_child(_falling)
	sword.add_child(_pouring)
	_sparks = KnightShards.new(SPARKS, SPARK_SECONDS, color, true).in_a_burst()
	_sparks.thrown(Vector3.UP, 20.0, SPARK_SPEED, 7.0, 13.0)
	furrow = KnightFurrow.new(color)


func _ready() -> void:
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.top_level = true
	_light.visible = false
	_star.mesh = KnightFangFlash.star_mesh()
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.top_level = true
	_star.visible = false

	for part: Node3D in [_sparks, _light, _star, furrow]:
		add_child(part)


## His power changed colour (the berserk).
func tint(color: Color) -> void:
	_color = color
	furrow.tint(color)

	for shards: KnightShards in [_falling, _pouring, _sparks]:
		shards.tint(color)


## A frame of the sword: whether it is in his hands, whether it cuts, and how high the floor is.
func follow(is_held: bool, is_cutting: bool, ground: float, delta: float) -> void:
	_falling.emitting = is_held
	_pouring.emitting = is_held and is_cutting

	if is_held and _tip.is_inside_tree():
		furrow.follow(_tip.global_position, ground, delta)

		if delta > 0.0:
			_before = _tip.global_position


## The blade bites now: what it threw off goes on along its way.
func bite() -> void:
	var way: Vector3 = _tip.global_position - _before

	if way.is_zero_approx():
		return

	_sparks.global_position = _tip.global_position
	_sparks.direction = way.normalized()
	_sparks.restart()
	_shine(_tip.global_position)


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
	_light.light_color = _color
	_light.light_energy = LIGHT_ENERGY
	_light.visible = true

	if _fading != null:
		_fading.kill()

	_fading = create_tween()
	_fading.tween_property(_light, ^"light_energy", 0.0, LIGHT_SECONDS).set_ease(Tween.EASE_IN)
	_fading.tween_callback(_light.hide)
