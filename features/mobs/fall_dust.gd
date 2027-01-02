class_name FallDust
extends Node3D
## The puff of dust where a dying creature's body hits the ground (review of 13/12, P3: the cow
## fell stiff, with no dust and no bounce, and the fall read as a model toppling over). A low ring
## of dust rolls out along the ground from under the body and thins, and a few bits of grit hop
## up. The moment of the hit is read from the death clip itself (thud_seconds): the instant the
## part of the body that moves most reaches where it ends up. Drawing only: the fall, the corpse
## time and the vanish do not change. All numbers here are Claude's, the owner chose none.
## The puffs take the light of the place and melt into the ground: unlit round spots glowed beige in
## the dark halls of the bosses and ended in a straight line on the floor (seen in photos, 24/12).
## On a stone floor it is a low pale haze instead: among the lamps of a hall the brown cloud of the
## earth hid the fallen (filmed, 01/01).

## Share of the clip used when no track moves enough to tell the hit (a clip of rotations only
## too small to read, or no clip at all).
const FALLBACK_SHARE: float = 0.6
## The hit is when the moving part is this close to where it ends (share of its widest travel).
const SETTLED_SHARE: float = 0.15
## Tracks that travel less than this (m, or radians for a turn) do not tell a fall.
const LEAST_TRAVEL: float = 0.02
## Ring and puffs sized by the body's height (m): a pig throws less dust than a cow. The ring is as
## wide as the body lying down is long (one and a half times its height), or the body hides it.
const RING_SHARE: float = 1.5
const PUFF_SHARE: float = 0.5
const PUFF_SIZES: Vector2 = Vector2(0.55, 1.15)
const PUFFS: int = 34
const GRIT: int = 18
const PUFF_SECONDS: float = 0.9
const GRIT_SECONDS: float = 0.45
## The node leaves the tree once both bursts are over.
const LIFE_SECONDS: float = 1.0
## Metres over which a puff thins where it meets the ground.
const GROUND_MELT: float = 0.45
## The share of its colour a puff keeps with no light at all: a slam still shows in the dark.
const GLIMMER: float = 0.12
## The puff picture: its side in pixels and how deep the noise bites into its edge.
const CLOUD_SIDE: int = 64
const CLOUD_BITE: float = 0.75
## Over stone: what the puffs are drawn with, how much wider they are, how much of them is seen (one
## body hid itself and its neighbours, filmed 01/01), how long they last, and the node with them.
const STONE_HAZE: Material = preload("res://art/vfx/stone_dust.tres")
const STONE_SPREAD: float = 2.3
const STONE_COVER: float = 0.7
const STONE_SECONDS: float = 1.3
const STONE_LIFE_SECONDS: float = 1.4
const DUST_COLOR: Color = Color(0.62, 0.56, 0.46, 0.6)
const GRIT_COLOR: Color = Color(0.42, 0.36, 0.28, 0.9)

const THUD_META: StringName = &"thud"

static var _dust_material: StandardMaterial3D
static var _grit_material: StandardMaterial3D
static var _cloud: ImageTexture


## Bursts on the ground at point in world, for a body of this height (m).
static func burst(
	world: Node, point: Vector3, height: float, is_over_stone: bool = false
) -> FallDust:
	var dust: FallDust = build(height, is_over_stone)
	var seconds: float = STONE_LIFE_SECONDS if is_over_stone else LIFE_SECONDS

	# Placed before it enters the tree: the burst leaves the moment it does, and set afterwards it all
	# came out at the origin of the world (seen in the recording of the cart, 20/12).
	dust.top_level = true
	dust.position = point
	world.add_child(dust)

	if dust.is_inside_tree():
		dust.get_tree().create_timer(seconds).timeout.connect(dust.queue_free)

	return dust


## The burst node, emitting as soon as it enters the tree.
static func build(height: float, is_over_stone: bool = false) -> FallDust:
	var dust: FallDust = FallDust.new()
	var size: float = maxf(height, 0.3)

	dust.add_child(_ring(size, is_over_stone))
	dust.add_child(_grit(size))

	return dust


## The dust of every puff that rises from the ground (StepDust takes it too).
static func look() -> StandardMaterial3D:
	return _dust_look()


## Seconds into the death clip when the body hits the ground: the position track that travels
## most (the hips dropping), or failing that the turn that turns most (the body tipping over), at
## the first key from which it stays near where it ends.
static func thud_seconds(animation: Animation) -> float:
	if animation == null:
		return 0.0

	if not animation.has_meta(THUD_META):
		animation.set_meta(THUD_META, _find_thud(animation))

	return animation.get_meta(THUD_META)


## Lê todas as chaves do clipe, milhares delas: uma vez por clipe, na carga (CreatureVanish.warm),
## e não no quadro em que o bicho morre.
static func _find_thud(animation: Animation) -> float:
	var thud: float = _settle_of_widest(animation, Animation.TYPE_POSITION_3D)

	if thud < 0.0:
		thud = _settle_of_widest(animation, Animation.TYPE_ROTATION_3D)

	return thud if thud >= 0.0 else animation.length * FALLBACK_SHARE


## Settle time of the track of this kind that travels most; -1 if none travels LEAST_TRAVEL.
static func _settle_of_widest(animation: Animation, kind: Animation.TrackType) -> float:
	var widest: float = LEAST_TRAVEL
	var widest_track: int = -1

	for track: int in animation.get_track_count():
		var travel: float = (
			_travel(animation, track) if animation.track_get_type(track) == kind else 0.0
		)

		if travel > widest:
			widest = travel
			widest_track = track

	return _settled_at(animation, widest_track, widest) if widest_track >= 0 else -1.0


## Widest gap between any key of the track and its last key.
static func _travel(animation: Animation, track: int) -> float:
	var keys: int = animation.track_get_key_count(track)
	var widest: float = 0.0

	for key: int in keys:
		widest = maxf(widest, _gap_to_end(animation, track, key))

	return widest


## Time of the first key from which every later key stays within SETTLED_SHARE of the end.
static func _settled_at(animation: Animation, track: int, travel: float) -> float:
	var settled: float = animation.track_get_key_time(
		track, animation.track_get_key_count(track) - 1
	)

	for key: int in range(animation.track_get_key_count(track) - 1, -1, -1):
		if _gap_to_end(animation, track, key) > travel * SETTLED_SHARE:
			break

		settled = animation.track_get_key_time(track, key)

	return settled


## How far key is from the track's last key: metres for a position, radians for a turn.
static func _gap_to_end(animation: Animation, track: int, key: int) -> float:
	var last: Variant = animation.track_get_key_value(
		track, animation.track_get_key_count(track) - 1
	)
	var value: Variant = animation.track_get_key_value(track, key)

	if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
		return (value as Quaternion).angle_to(last as Quaternion)

	return (value as Vector3).distance_to(last as Vector3)


static func _ring(size: float, is_over_stone: bool) -> CPUParticles3D:
	var emitter: CPUParticles3D = (
		_emitter(PUFFS, STONE_SECONDS, STONE_HAZE)
		if is_over_stone
		else _emitter(PUFFS, PUFF_SECONDS, _dust_look())
	)
	var mesh: QuadMesh = QuadMesh.new()
	var puff: float = size * PUFF_SHARE

	# The haze reads the size of a puff from the particle, not from the mesh.
	if is_over_stone:
		emitter.scale_amount_min = puff * STONE_SPREAD * PUFF_SIZES.x
		emitter.scale_amount_max = puff * STONE_SPREAD * PUFF_SIZES.y
	else:
		mesh.size = Vector2.ONE * puff
		emitter.scale_amount_min = PUFF_SIZES.x
		emitter.scale_amount_max = PUFF_SIZES.y

	emitter.mesh = mesh
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	emitter.emission_ring_axis = Vector3.UP
	emitter.emission_ring_radius = size * RING_SHARE * 0.5
	emitter.emission_ring_inner_radius = size * RING_SHARE * 0.35
	emitter.emission_ring_height = 0.0
	emitter.position = Vector3.UP * size * 0.1
	emitter.direction = Vector3.UP
	emitter.spread = 90.0
	emitter.flatness = 0.85
	emitter.initial_velocity_min = size * 1.2
	emitter.initial_velocity_max = size * 2.2
	emitter.gravity = Vector3.UP * 0.2
	emitter.damping_min = size * 2.0
	emitter.damping_max = size * 3.0
	emitter.angle_min = -180.0
	emitter.angle_max = 180.0
	emitter.scale_amount_curve = _fading(0.5, 1.5)
	emitter.color_ramp = _thinning(STONE_COVER if is_over_stone else 1.0)

	return emitter


static func _grit(size: float) -> CPUParticles3D:
	var emitter: CPUParticles3D = _emitter(GRIT, GRIT_SECONDS, _grit_look())
	var mesh: QuadMesh = QuadMesh.new()

	mesh.size = Vector2.ONE * 0.05
	emitter.mesh = mesh
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = size * RING_SHARE * 0.4
	emitter.direction = Vector3.UP
	emitter.spread = 50.0
	emitter.initial_velocity_min = 1.5
	emitter.initial_velocity_max = 3.0
	emitter.gravity = Vector3.DOWN * 9.8
	emitter.scale_amount_curve = _fading(1.0, 0.3)

	return emitter


static func _emitter(amount: int, seconds: float, look: Material) -> CPUParticles3D:
	var emitter: CPUParticles3D = CPUParticles3D.new()

	emitter.amount = amount
	emitter.lifetime = seconds
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.local_coords = false
	emitter.material_override = look
	# A scorch on the ground paints all that is lit inside its tall box: not the dust over it.
	emitter.layers = CharacterModel.BODY_LAYER
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.emitting = true

	return emitter


static func _fading(start: float, end: float) -> Curve:
	var curve: Curve = Curve.new()

	curve.max_value = maxf(start, end)
	curve.add_point(Vector2(0.0, start))
	curve.add_point(Vector2(1.0, end))

	return curve


static func _thinning(cover: float) -> Gradient:
	var gradient: Gradient = Gradient.new()

	gradient.set_color(0, Color(1.0, 1.0, 1.0, cover))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))

	return gradient


static func _dust_look() -> StandardMaterial3D:
	if _dust_material == null:
		_dust_material = _particle_material(DUST_COLOR)
		_dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_dust_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_dust_material.albedo_texture = _cloud_picture()
		_dust_material.emission_enabled = true
		_dust_material.emission = DUST_COLOR * GLIMMER
		_dust_material.proximity_fade_enabled = true
		_dust_material.proximity_fade_distance = GROUND_MELT

	return _dust_material


## A torn little cloud: a round spot with its edge eaten by noise.
static func _cloud_picture() -> ImageTexture:
	if _cloud != null:
		return _cloud

	var picture: Image = Image.create_empty(CLOUD_SIDE, CLOUD_SIDE, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 7
	noise.frequency = 3.2 / CLOUD_SIDE
	noise.fractal_octaves = 3

	for y in CLOUD_SIDE:
		for x in CLOUD_SIDE:
			var spot: Vector2 = (Vector2(x, y) + Vector2.ONE * 0.5) / CLOUD_SIDE * 2.0 - Vector2.ONE
			var bite: float = (noise.get_noise_2d(x, y) * 0.5 + 0.5) * CLOUD_BITE
			var body: float = 1.0 - smoothstep(0.15, 0.95, spot.length() + bite - CLOUD_BITE * 0.35)
			var light: float = 0.82 + 0.18 * (noise.get_noise_2d(x, y + 6.0) * 0.5 + 0.5) * 2.0

			picture.set_pixel(x, y, Color(light, light, light, body).clamp())

	picture.generate_mipmaps()
	_cloud = ImageTexture.create_from_image(picture)

	return _cloud


static func _grit_look() -> StandardMaterial3D:
	if _grit_material == null:
		_grit_material = _particle_material(GRIT_COLOR)

	return _grit_material


static func _particle_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.albedo_texture = HitSparks.round_spot()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	return material
