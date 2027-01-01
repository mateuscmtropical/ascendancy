class_name FireballCinders
extends Node3D
## What only the last levels of the fireball do (FireballLevels, from past CLASSIC on): the burst
## throws burning pieces of itself, that fall round it and burst again, small, on whoever got away
## from the ball. Four at level IV, seven at level V. Each piece is a star with a trail of light and
## lands as a small Fireball, so its damage, its mark on the ground and its fire are the ball's own.
## Numbers of Claude.

const COUNT: Vector2i = Vector2i(3, 7)
## The energy of each small burst (that of a short charge) and how far they fall, in radii of the
## ball: past its edge.
const ENERGY: float = 190.0
const REACH_SHARE: Vector2 = Vector2(0.95, 1.35)
const FLIGHT_SECONDS: Vector2 = Vector2(0.5, 1.0)
const ARC_METRES: float = 5.0
const PIECE_SIZE: float = 1.1
const GROUND_PROBE: float = 6.0

var _ball_scene: PackedScene
var _caster: Node3D
var _is_indoors: bool = false
var _landings: Array[Vector3] = []
var _flights: PackedFloat32Array = []
var _pieces: Array[MeshInstance3D] = []
var _seconds: float = 0.0


## The pieces of a ball that burst at point with that energy; none up to the old full charge.
static func scatter(ball: Fireball, point: Vector3, radius: float) -> FireballCinders:
	var over: float = FireballSpell.over_share(FireballSpell.charge_for(ball.energy))

	if over <= 0.0:
		return null

	var cinders: FireballCinders = FireballCinders.new()

	cinders._ball_scene = load(ball.scene_file_path)
	cinders._caster = ball.live_caster()
	cinders._is_indoors = ball.is_indoors
	cinders.position = point
	ball.get_tree().root.add_child(cinders)
	cinders._throw(
		roundi(lerpf(COUNT.x, COUNT.y, over)),
		radius,
		Fireball.glow_color_for(FireballSpell.charge_for(ball.energy))
	)

	return cinders


func count() -> int:
	return _landings.size()


func _throw(amount: int, radius: float, color: Color) -> void:
	var turned: float = randf() * TAU

	for index in amount:
		var share: float = float(index) / amount
		var away: float = radius * lerpf(REACH_SHARE.x, REACH_SHARE.y, fposmod(index * 0.618, 1.0))
		var spot: Vector3 = (
			global_position + Vector3(away, 0.0, 0.0).rotated(Vector3.UP, turned + TAU * share)
		)
		var ground: Vector3 = Destruction.ground_under(spot, GROUND_PROBE, self)
		var piece: MeshInstance3D = MeshInstance3D.new()

		if not ground.is_finite():
			continue

		piece.mesh = StarDart._star_quad()
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.scale = Vector3.ONE * PIECE_SIZE
		piece.set_instance_shader_parameter(&"tint", color)
		add_child(piece)
		_pieces.append(piece)
		_landings.append(ground)
		_flights.append(lerpf(FLIGHT_SECONDS.x, FLIGHT_SECONDS.y, share))


func _physics_process(delta: float) -> void:
	_seconds += delta

	for index in range(_landings.size() - 1, -1, -1):
		var share: float = _seconds / _flights[index]

		if share >= 1.0:
			_land(index)
		else:
			_pieces[index].global_position = (
				global_position.lerp(_landings[index], share)
				+ Vector3.UP * ARC_METRES * 4.0 * share * (1.0 - share)
			)

	if _landings.is_empty():
		queue_free()


func _land(index: int) -> void:
	var small: Fireball = _ball_scene.instantiate()
	var spot: Vector3 = _landings[index]
	var way: Vector3 = global_position.direction_to(spot)

	_pieces[index].queue_free()
	_pieces.remove_at(index)
	_landings.remove_at(index)
	_flights.remove_at(index)
	get_tree().root.add_child(small)
	small.global_position = spot
	small.caster = _caster if is_instance_valid(_caster) else null
	small.is_indoors = _is_indoors
	small.energy = ENERGY
	small._direction = Vector3(way.x, -0.4, way.z).normalized()
	small.explode(spot + Vector3.UP * 0.1, Vector3.UP, null)
