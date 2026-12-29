class_name BlackWound
extends Node
## What each blow of the sword of black fire opens in who takes it (owner, 2026-12-29: the first
## "abrir buraco onde pegar", the second "cortar ao meio", the third "cortar onde pegar", in every
## enemy). The thrust burns a hole right through him, the held cuts part him along the plane of the
## blade and a tap leaves a burning gash. It is his own body that opens (black_wound.gdshader takes
## the place of each of his materials), it goes with the bone it is on, and in who lives the fire
## closes it again. Who dies of the thrust falls with the hole in him, and it eats him from there.
## Who dies of a cut is EmberSplit's. Drawing only. Numbers of Claude.

enum Kind { GASH, HOLE, CUT }

const NODE: NodePath = ^"BlackWound"
const SKIN: Shader = preload("res://art/shaders/black_wound.gdshader")
const CLEAR_SKIN: Shader = preload("res://art/shaders/black_wound_clear.gdshader")
## Of each kind: how fast it opens, how long it stays and how long the fire takes to close it (s).
const TIMES: Array[Vector3] = [
	Vector3(0.03, 0.55, 0.5), Vector3(0.06, 1.25, 0.65), Vector3(0.05, 0.95, 0.6)
]
## Of his thickness: the radius of the hole and half the gap of a cut and of a gash. Then the least
## and the most of each (m).
const SHARES: Array[Vector3] = [
	Vector3(0.05, 0.012, 0.05), Vector3(0.52, 0.09, 1.0), Vector3(0.13, 0.03, 0.12)
]
## Who is mostly wings: a hole of his whole width would leave nothing of him (m, for size 1).
const LESS_HOLE: Dictionary[Creature.Species, float] = {Creature.Species.GLOAMWING: 0.17}
## On four legs: how far the hole turns to come out of his flank (rad), and how much of its size it
## keeps.
const FLANK_TURN: float = 1.25
const FLANK_SHARE: float = 0.8
## Whose shell is two skins back to back, one of them seen from inside.
const DOUBLED: Array[Creature.Species] = [Creature.Species.LINKMITE, Creature.Species.SHELLTICK]
## How far a gash goes from where it was cut, of his height.
const GASH_REACH: float = 0.34
## How far the upper half is carried off by a level cut, of his thickness.
const CARRIED: float = 0.32
## How each tap slants (rad about the way of the blow): 0 is level.
const SLANTS: Dictionary[EclipseBlows.Blow, float] = {
	EclipseBlows.Blow.CLEAVE: -0.66,
	EclipseBlows.Blow.REAP: 0.1,
	EclipseBlows.Blow.RISE: 0.95,
	EclipseBlows.Blow.CRUSH: PI * 0.5,
}
## Who dies of the hole: how long he falls before it begins to eat him, at the most, and how long it
## takes (s).
const FALLS: float = 1.35
const EATS: float = 1.15
const CHANNELS: Array[Vector4] = [
	Vector4(1, 0, 0, 0),
	Vector4(0, 1, 0, 0),
	Vector4(0, 0, 1, 0),
	Vector4(0, 0, 0, 1),
	Vector4(0.3333, 0.3333, 0.3333, 0),
]

static var _inside_of: Dictionary[Shader, Shader] = {}

var kind: Kind = Kind.GASH

var _creature: Creature
var _skins: Array[ShaderMaterial] = []
## What each surface wore: [part, surface or -1 for the whole, material].
var _worn: Array[Array] = []
var _skeleton: Skeleton3D
var _bone: int = -1
## Of who has no skeleton, the piece it is on.
var _piece: MeshInstance3D
## The place and the way of the wound on the bone.
var _spot: Vector3
var _way: Vector3
var _carry: Vector3
var _most: float = 0.0
var _seconds: float = 0.0
## How far open it is now (0 to 1).
var _opened: float = 0.0
## How far the hole has eaten who died of it (m). Below 0 he lives.
var _eaten: float = -1.0


static func of(creature: Creature) -> BlackWound:
	return creature.get_node_or_null(NODE) as BlackWound


## Opens it in who lived through the blow. A gash does not close a hole.
static func open(creature: Creature, hit: BlackFireHit, blow: EclipseBlows.Blow) -> BlackWound:
	var wound: BlackWound = of(creature)
	var is_gash: bool = hit.stroke == BlackFireHit.Stroke.SWING

	if creature.vitals.is_dead():
		return null

	if wound != null:
		if is_gash and wound.kind != Kind.GASH:
			return wound

		wound.close()

	wound = BlackWound.new()
	wound.name = String(NODE)
	wound._creature = creature
	wound._take(hit, blow)
	creature.add_child(wound)

	return wound


## Dead of the thrust: he falls with the hole in him and it goes on burning until nothing is left.
static func consume(creature: Creature, hit: BlackFireHit, pick: int, done: Callable) -> BlackWound:
	var body: CreatureBody = creature._body
	var clips: Array[StringName] = body.death_clips()
	var wound: BlackWound = of(creature)
	var falls: float = 0.55

	body._leave_fight()
	body._blow_mark.clear(body._lay_over)

	if wound == null or hit != null:
		if wound != null:
			wound.close()

		wound = BlackWound.new()
		wound.name = String(NODE)
		wound._creature = creature
		wound._take(hit, EclipseBlows.Blow.CLEAVE)
		creature.add_child(wound)

	if not clips.is_empty():
		var clip: StringName = clips[pick % clips.size()]
		var fall: Animation = body._animation_player.get_animation(clip)

		body._animation_player.speed_scale = 1.0
		CreatureFlinch.fall(body._animation_player, clip, CreatureBody.BLEND_SECONDS)
		body._raise_dust_at(FallDust.thud_seconds(fall))
		falls = minf(fall.length, FALLS)

	wound._be_eaten(falls, done)

	return wound


## Straight away: his own skin again.
func close() -> void:
	for worn in _worn:
		if not is_instance_valid(worn[0]):
			continue

		if worn[1] < 0:
			(worn[0] as MeshInstance3D).material_override = worn[2]
		else:
			(worn[0] as MeshInstance3D).set_surface_override_material(worn[1], worn[2])

	_worn.clear()
	_skins.clear()
	name = &"Closed"
	queue_free()


func _take(hit: BlackFireHit, blow: EclipseBlows.Blow) -> void:
	var size: Vector2 = _creature.body_size()
	var share: Vector3
	var spot: Vector3 = hit.entry(_creature)
	var way: Vector3 = hit.direction

	match hit.stroke:
		BlackFireHit.Stroke.THRUST:
			kind = Kind.HOLE
		BlackFireHit.Stroke.SWING:
			way = Vector3.UP.rotated(hit.direction, SLANTS.get(blow, 0.0))
		_:
			var plane: Plane = hit.through(_creature)

			kind = Kind.CUT
			way = plane.normal * (1.0 if plane.normal.y > -0.5 else -1.0)
			spot = plane.project(spot)

	share = SHARES[kind]
	_most = clampf(size.x * share.x, share.y, share.z)

	if kind == Kind.HOLE and _creature.species in CreatureShape.LYING_SPECIES:
		way = _through_the_flank(way)
		_most *= FLANK_SHARE

	if kind == Kind.HOLE and _creature.species in LESS_HOLE:
		_most = LESS_HOLE[_creature.species] * _creature.size

	if kind == Kind.CUT:
		_carry = way * _most * 1.3

		if absf(way.y) > 0.5:
			_carry += hit.direction * size.x * CARRIED

	_hang_on(spot, way)
	_put_on(size.y * GASH_REACH if kind == Kind.GASH else 100.0)


## Out of the side of his that is seen: from head to tail it would hollow him out and nobody would
## see a hole.
func _through_the_flank(way: Vector3) -> Vector3:
	var lens: Camera3D = _creature.get_viewport().get_camera_3d()
	var side: float = 1.0

	if lens != null:
		var seen_from: Vector3 = lens.global_position - _creature.global_position

		side = signf(way.signed_angle_to(seen_from, Vector3.UP))

	return way.rotated(Vector3.UP, FLANK_TURN * (side if side != 0.0 else 1.0))


## The bone nearest to it carries it, or the piece of who is made of pieces.
func _hang_on(spot: Vector3, way: Vector3) -> void:
	var nearest: float = INF
	var place: Transform3D

	for skeleton: Skeleton3D in _creature._body.find_children("*", "Skeleton3D", true, false):
		if _skeleton != null and skeleton.get_bone_count() <= _skeleton.get_bone_count():
			continue

		_skeleton = skeleton

	if _skeleton != null:
		for bone in _skeleton.get_bone_count():
			var away: float = _bone_place(bone).origin.distance_squared_to(spot)

			if away < nearest:
				nearest = away
				_bone = bone

	elif _creature._body._model != null:
		for piece: MeshInstance3D in _creature._body._model.find_children(
			"*", "MeshInstance3D", true, false
		):
			var away: float = (piece.global_transform * piece.get_aabb().get_center()).distance_to(
				spot
			)

			if piece.mesh != null and _is_of_him(piece) and away < nearest:
				nearest = away
				_piece = piece

	place = _hold()
	_spot = place.affine_inverse() * spot
	_way = place.basis.inverse() * way
	_carry = place.basis.inverse() * _carry


func _bone_place(bone: int) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)


func _hold() -> Transform3D:
	if _bone >= 0 and is_instance_valid(_skeleton):
		return _bone_place(_bone)

	if is_instance_valid(_piece):
		return _piece.global_transform

	var body: CreatureBody = _creature._body

	return body._model.global_transform if body._model != null else body.global_transform


func _ready() -> void:
	# After the poses of this frame, whoever sets them.
	process_priority = 100

	if _skeleton != null:
		_skeleton.skeleton_updated.connect(_follow)

	_process(0.0)


func _process(delta: float) -> void:
	var times: Vector3 = TIMES[kind]
	var opened: float

	_seconds += delta
	opened = 1.0 - pow(1.0 - clampf(_seconds / times.x, 0.0, 1.0), 2.0)

	if _eaten < 0.0:
		opened *= 1.0 - smoothstep(times.x + times.y, times.x + times.y + times.z, _seconds)

	for skin in _skins:
		skin.set_shader_parameter(&"wound_open", _most * opened + maxf(_eaten, 0.0))
		skin.set_shader_parameter(&"wound_heat", smoothstep(0.0, 0.25, opened))

	_opened = opened
	_follow()

	if _eaten < 0.0 and _seconds > times.x + times.y + times.z:
		close()


func _follow() -> void:
	var place: Transform3D = _hold()
	var spot: Vector3 = place * _spot
	var way: Vector3 = (place.basis * _way).normalized()
	var carry: Vector3 = place.basis * _carry * _opened

	for skin in _skins:
		skin.set_shader_parameter(&"wound_spot", spot)
		skin.set_shader_parameter(&"wound_way", way)
		skin.set_shader_parameter(&"wound_shift", carry)


## In the world, where it is now.
func spot() -> Vector3:
	return _hold() * _spot


func _be_eaten(falls: float, done: Callable) -> void:
	var size: Vector2 = _creature.body_size()
	var eating: Tween = create_tween()

	_eaten = 0.0
	eating.tween_interval(falls)
	(
		eating
		. tween_property(self, ^"_eaten", maxf(size.x, size.y) * 1.25, EATS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	eating.tween_callback(done)


## Every surface of him, and of what he wears and holds, drawn as it was but open.
func _put_on(reach: float) -> void:
	var body: CreatureBody = _creature._body

	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or not _is_of_him(part):
			continue

		if part.material_override != null:
			_worn.append([part, -1, part.material_override])
			part.material_override = _opened_skin(part.material_override)

			continue

		for surface in part.mesh.get_surface_count():
			var own: Material = part.get_active_material(surface)
			var skin: Material = _opened_skin(own)

			if skin != own:
				_worn.append([part, surface, part.get_surface_override_material(surface)])
				part.set_surface_override_material(surface, skin)

	for skin in _skins:
		if _creature.species in DOUBLED:
			skin.set_shader_parameter(&"is_sheet", true)
		elif _creature.species in CreatureShape.LYING_SPECIES:
			# Nothing hangs from a beast: the back of its skin is its inside.
			skin.set_shader_parameter(&"is_sheet", false)

		skin.set_shader_parameter(&"wound_kind", 1 if kind == Kind.HOLE else 2)
		skin.set_shader_parameter(&"wound_reach", reach)


## Not the bar, the crystal over his head, the fire on him nor what the ribbons draw.
func _is_of_him(part: MeshInstance3D) -> bool:
	var body: CreatureBody = _creature._body

	if part in [body._bar, body._capsule]:
		return body._model == null and part == body._capsule

	if part is PowerWisps or part is BladeTrail or part is KarmaCrystal:
		return false

	return body._model != null and body._model.is_ancestor_of(part) and part.is_visible_in_tree()


## The same material with the wound in it; itself when it cannot be opened.
func _opened_skin(own: Material) -> Material:
	var skin: ShaderMaterial

	if own is BaseMaterial3D:
		skin = skin_of(own as BaseMaterial3D)
	elif own is ShaderMaterial and _can_open((own as ShaderMaterial).shader):
		skin = own.duplicate()
		skin.shader = _seen_from_inside(skin.shader)
	else:
		return own

	_skins.append(skin)

	# The light round the edge of a boss (BossSheen) does not know that his halves moved.
	skin.next_pass = own.next_pass if kind == Kind.HOLE else null

	return skin


## The same shader with the back of the skin drawn too: through the cut his inside is seen, black.
## Solid, or that inside would be drawn over the skin in front of it.
static func _seen_from_inside(shader: Shader) -> Shader:
	if shader not in _inside_of:
		var inside: Shader = Shader.new()

		inside.code = (
			shader
			. code
			. replace("shader_type spatial;", "shader_type spatial;\n#define WOUND_SOLID")
			. replace("depth_prepass_alpha, cull_back", "cull_disabled")
		)
		_inside_of[shader] = inside

	return _inside_of[shader]


static func _can_open(shader: Shader) -> bool:
	return shader.get_shader_uniform_list().any(
		func(uniform: Dictionary) -> bool: return uniform["name"] == "wound_kind"
	)


## What a StandardMaterial3D or an ORMMaterial3D says, in the shader that can be opened.
static func skin_of(own: BaseMaterial3D) -> ShaderMaterial:
	var skin: ShaderMaterial = ShaderMaterial.new()
	var is_packed: bool = own is ORMMaterial3D
	var is_clear: bool = (
		own.transparency
		in [
			BaseMaterial3D.TRANSPARENCY_ALPHA,
			BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS,
		]
	)
	var cut_out: float = 0.0

	if own.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		cut_out = own.alpha_scissor_threshold
	elif own.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
		cut_out = 0.5

	skin.shader = CLEAR_SKIN if is_clear else SKIN
	skin.render_priority = own.render_priority

	var told: Dictionary[StringName, Variant] = {
		&"albedo_texture": own.albedo_texture,
		&"albedo": own.albedo_color,
		&"is_painted": own.vertex_color_use_as_albedo,
		&"is_paint_srgb": own.vertex_color_is_srgb,
		&"normal_texture": own.normal_texture,
		&"normal_scale": own.normal_scale if own.normal_enabled else 0.0,
		&"roughness": 1.0 if is_packed else own.roughness,
		&"metallic": 1.0 if is_packed else own.metallic,
		&"specular": own.metallic_specular,
		&"cut_out": cut_out,
		&"is_sheet": own.cull_mode == BaseMaterial3D.CULL_DISABLED,
		&"uv_scale": own.uv1_scale,
		&"uv_offset": own.uv1_offset,
		&"sides": (2 if own.uv1_world_triplanar else 1) if own.uv1_triplanar else 0,
		&"side_sharpness": own.uv1_triplanar_sharpness,
		&"roughness_texture": own.orm_texture if is_packed else own.roughness_texture,
		&"metallic_texture": own.orm_texture if is_packed else own.metallic_texture,
		&"roughness_channel": CHANNELS[1 if is_packed else own.roughness_texture_channel],
		&"metallic_channel": CHANNELS[2 if is_packed else own.metallic_texture_channel],
	}

	if own.emission_enabled:
		told[&"is_lamp"] = own.emission_texture == null
		told[&"emission_texture"] = own.emission_texture
		told[&"emission"] = own.emission
		told[&"emission_energy"] = own.emission_energy_multiplier
		told[&"is_emission_product"] = (
			own.emission_texture != null
			and own.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY
		)

	for called in told:
		if told[called] != null:
			skin.set_shader_parameter(called, told[called])

	return skin
