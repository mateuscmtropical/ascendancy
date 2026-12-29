class_name CapeDrape
extends SkeletonModifier3D
## As costuras da capa longa dobram juntas. Com as pontas independentes, o pé de trás
## dobrava uma costura contra a outra e a barra virava pontas. Medidas em metros
## do esqueleto, antes da escala do chefe.

const ROWS: int = 5
const SEAMS: int = 5
const HEM: float = 0.175
const KING_HEM: float = 0.152
const KING_WAIST: float = 0.55
const KING_SPINE: float = 0.70
const KING_COLLAR: float = 0.84
const KING_DEPTH: float = 0.265
const KNIGHT_DEPTH: float = 0.228
## A prega, o giro dos cantos e o osso da ponta (9 cm adiante do meio das costas)
## descem mais que o meio do pano na rolagem.
const FLOOR_GAP: float = 0.12
const LEGS: Array[StringName] = [&"calf_l", &"calf_r", &"foot_l", &"foot_r"]
const KING_LEGS: Array[StringName] = [&"shin.L", &"shin.R", &"foot.L", &"foot.R"]

var _king: bool
var _hips: int
var _legs: PackedInt32Array
var _rows: Array[PackedInt32Array] = []
var _rests: Array[Transform3D] = []
var _waist: Vector3
var _step: float
var _previous: Vector3
var _previous_side: Vector3
var _started: bool
var _time: float
var _swing: Vector2
var _speed: Vector2
var _lift: float
## No meio da cambalhota o clipe põe a bacia quase no chão. O pano preso
## à coluna desce além da barra, mesmo quando os cinco cantos já estão altos.
var _back: PackedInt32Array
var _lining: PackedInt32Array
var _bounds: Array[AABB] = []
var _binds: Array[Transform3D] = []


static func hang(body: Skeleton3D, king: bool = false) -> CapeDrape:
	var drape: CapeDrape = CapeDrape.new()
	drape._king = king
	drape._hips = body.find_bone("hips" if king else "pelvis")
	for leg in KING_LEGS if king else LEGS:
		drape._legs.append(body.find_bone(leg))

	var belt: float = body.get_bone_global_rest(body.find_bone("sway_2_0")).origin.y
	drape._waist = Vector3(0.0, belt, -KING_DEPTH if king else -KNIGHT_DEPTH)
	drape._step = (belt - (KING_HEM if king else HEM)) / (ROWS - 1)
	for row in ROWS:
		var bones: PackedInt32Array
		for seam in [2] if king else range(SEAMS):
			var bone: int = body.find_bone("sway_%d_%d" % [seam, row])
			bones.append(bone)
			drape._rests.append(body.get_bone_global_rest(bone))
		drape._rows.append(bones)
	body.add_child(drape)
	return drape


## Só a capa vestida usa cópias dos ossos da coluna. O ajuste de altura
## preserva a pose do corpo e a pele original compartilhada pelos outros heróis.
func line_back(cloth: MeshInstance3D, body: Skeleton3D) -> void:
	var skin: Skin = cloth.skin.duplicate() as Skin
	var arrays: Array = cloth.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var slots: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for index in skin.get_bind_count():
		var source: StringName = skin.get_bind_name(index)
		if source not in [&"spine_01", &"spine_02", &"spine_03"]:
			continue
		var bound: AABB
		var found: bool = false
		for slot in slots.size():
			if slots[slot] == index and weights[slot] > 0.0:
				var p: Vector3 = points[slot >> 2]
				bound = bound.expand(p) if found else AABB(p, Vector3.ZERO)
				found = true
		if not found:
			continue
		var parent: int = body.find_bone(source)
		var cloth_name: StringName = StringName("lining_" + String(source))
		var bone: int = body.find_bone(cloth_name)
		if bone < 0:
			bone = body.add_bone(cloth_name)
			body.set_bone_parent(bone, parent)
			body.set_bone_rest(bone, Transform3D.IDENTITY)
			body.reset_bone_pose(bone)
		_back.append(parent)
		_lining.append(bone)
		_bounds.append(bound)
		_binds.append(skin.get_bind_pose(index))
		skin.set_bind_name(index, cloth_name)
	cloth.skin = skin


func _lift_back(body: Skeleton3D) -> void:
	for i in _back.size():
		var pose: Transform3D = body.get_bone_global_pose(_back[i])
		var cover: AABB = (pose * _binds[i]) * _bounds[i]
		if cover.position.y < 0.009:
			pose.origin.y += 0.009 - cover.position.y
			body.set_bone_global_pose(_lining[i], pose)


## O manto do rei vinha rígido com as outras peças. Só o pano vermelho passa a seguir
## peito, coluna e cinco ossos novos. Os pesos são calculados uma vez, ao vestir.
static func fit_king(piece: MeshInstance3D, body: Skeleton3D) -> void:
	var cloth: ArrayMesh = ArrayMesh.new()
	var arrays: Array = piece.mesh.surface_get_arrays(0)
	var slots: PackedInt32Array
	var weights: PackedFloat32Array
	var skin: Skin = Skin.new()
	var parent: int = body.find_bone("hips")

	for bone_name in [&"chest", &"spine"]:
		var index: int = body.find_bone(bone_name)
		skin.add_bind(index, body.get_bone_global_rest(index).affine_inverse())

	for row in ROWS:
		var height: float = lerpf(KING_WAIST, KING_HEM, float(row) / (ROWS - 1))
		var rest: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, height, -KING_DEPTH))
		var bone: int = body.add_bone("sway_2_%d" % row)
		body.set_bone_parent(bone, parent)
		body.set_bone_rest(bone, body.get_bone_global_rest(parent).affine_inverse() * rest)
		body.reset_bone_pose(bone)
		skin.add_bind(bone, rest.affine_inverse())
		parent = bone

	for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var row: float = _king_row(point.y)
		var above: int = mini(floori(row), ROWS)
		var share: float = row - above
		slots.append_array([above, above + 1, 0, 0])
		weights.append_array([1.0 - share, share, 0.0, 0.0])

	arrays[Mesh.ARRAY_BONES] = slots
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cloth.surface_set_material(0, piece.mesh.surface_get_material(0))
	piece.mesh = cloth
	piece.skin = skin
	piece.skeleton = ^".."
	hang(body, true)


static func _king_row(height: float) -> float:
	if height >= KING_SPINE:
		return maxf(0.0, inverse_lerp(KING_COLLAR, KING_SPINE, height))
	if height >= KING_WAIST:
		return 1.0 + inverse_lerp(KING_SPINE, KING_WAIST, height)
	return 2.0 + (ROWS - 1) * minf(1.0, inverse_lerp(KING_WAIST, KING_HEM, height))


func _process_modification_with_delta(delta: float) -> void:
	var body: Skeleton3D = get_skeleton()
	_lift_back(body)
	var hip: Transform3D = body.get_bone_global_pose(_hips)
	var turn: Transform3D = hip * body.get_bone_global_rest(_hips).affine_inverse()
	var belt: Vector3 = turn * _waist
	var side: Vector3 = turn.basis.x.normalized()
	var back: Vector3 = Vector3.UP.cross(side).normalized()
	if back.is_zero_approx():
		back = Vector3.FORWARD
	var frame: Basis = Basis(back.cross(Vector3.UP), Vector3.UP, -back)
	var dt: float = clampf(delta, 0.0, 0.08)
	_follow(body, frame, belt, dt)

	# O calcanhar ergue o pano todo de uma vez. Solto, ele cai com o próprio peso.
	var needed: float = _clearance(body, belt, frame)
	_lift = maxf(needed, _lift - 2.8 * dt)
	var point: Vector3 = belt
	var length: float = (ROWS - 1) * _step
	var gap: float = 0.065 if _king else FLOOR_GAP
	var floor_angle: float = acos(clampf((point.y - gap) / length, 0.0, 1.0))
	var pitch: float = maxf(_lift, floor_angle)
	for row in ROWS:
		var t: float = float(row) / (ROWS - 1)
		var billow: float = sin(_time * 4.5 - t * 4.0) * 0.045
		var angle: float = maxf(pitch, _swing.x * (1.12 - 0.28 * t) + billow)
		var slope: Basis = frame * Basis(Vector3.RIGHT, angle)
		if row > 0:
			point -= slope.y * _step
		var twist: float = _swing.y * t
		var rotation: Basis = slope * Basis(Vector3.UP, twist * 0.32)
		if row == 0:
			rotation = turn.basis.orthonormalized().slerp(slope, 0.35)
		var middle: Vector3 = point + frame.x * length * t * t * twist
		middle.y = maxf(gap, middle.y)
		_pose_row(body, row, middle, rotation)


## Uma reta que sai do cinto tangente à perna cobre o segmento do joelho ao tornozelo.
## A folga inclui o fundo das pregas.
func _clearance(body: Skeleton3D, belt: Vector3, frame: Basis) -> float:
	var pitch: float = 0.08
	for i in _legs.size():
		var p: Vector3 = frame.transposed() * (body.get_bone_global_pose(_legs[i]).origin - belt)
		var radius: float = 0.132 if _king else 0.163
		var dist: float = Vector2(p.z, p.y).length()
		if p.z > radius or p.y > radius:
			continue
		var tangent: float = atan2(-p.z, -p.y) + asin(minf(radius / maxf(dist, 0.001), 1.0))
		pitch = maxf(pitch, tangent)
	return minf(pitch, 1.48)


## O vento vem do movimento do corpo, inclusive do giro e da queda. A mola amortecida
## avança em passos pequenos mesmo quando o desenho demora.
func _follow(body: Skeleton3D, frame: Basis, belt: Vector3, dt: float) -> void:
	var place: Vector3 = body.global_transform * belt
	var side: Vector3 = (body.global_basis * frame.x).normalized()
	var wind: Vector3
	var spin: float = 0.0
	if _started and dt > 0.0:
		wind = frame.transposed() * (body.global_basis.inverse() * (place - _previous)) / dt
		spin = _previous_side.signed_angle_to(side, Vector3.UP) / dt
	_previous = place
	_previous_side = side
	_started = true
	_time += dt
	var run: float = maxf(0.0, wind.z * (1.5 if _king else 1.0))
	var target: Vector2 = Vector2(
		clampf(0.15 + atan(run * 0.29) - wind.y * 0.075 + absf(spin) * 0.048, 0.09, 1.39),
		clampf(spin * 0.04 - wind.x * 0.046, -0.39, 0.39) + sin(_time * 2.5) * 0.038
	)
	while dt > 0.0:
		var step: float = minf(dt, 1.0 / 120.0)
		_speed += ((target - _swing) * 125.0 - 15.0 * _speed) * step
		_swing += _speed * step
		dt -= step


func _pose_row(body: Skeleton3D, row: int, middle: Vector3, rotation: Basis) -> void:
	var line: PackedInt32Array = _rows[row]
	var pivot: Vector3 = _waist + Vector3.DOWN * (_step * row)
	for index in line.size():
		var move: Transform3D = Transform3D(rotation, middle - rotation * pivot)
		var ripple: float = sin(_time * 4.0 - row * 0.9 + index * 1.8)
		move.origin -= rotation.z * (0.005 * row * ripple)
		body.set_bone_global_pose(line[index], move * _rests[row * line.size() + index])
