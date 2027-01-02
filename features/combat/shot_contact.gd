class_name ShotContact
extends RefCounted
## Where what flies (CreatureArrow, ArmorSpells, BogGlob) meets the hero, and what is seen of it on
## him in that same frame: the white over his body, the burst wider than he is (the camera is behind
## him, the wound in front), what opens there (ShotBloom), its light and the sound of the head
## going in. The stop of the
## two bodies, the push, the camera and the red edges are the hero's own (PlayerCombat). Before, the
## shot flew to the middle of the body, vanished there and only then hurt whoever was near.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
## The hero's axis, from the feet: a shot is measured against this line.
const AXIS: Vector2 = Vector2(0.35, 1.55)
const FLASH: StringName = &"_shot_flash"
const LIGHT_REACH: float = 7.5
## The light stands off the skin, on the side the shot came from, to fall on the body and round it.
const LIGHT_OFF: float = 0.55
const HOT: Color = Color(1.0, 0.82, 0.55)
## The bones an arrow can stand in, whatever body the hero wears.
const BONES: Array[StringName] = [
	&"pelvis",
	&"spine_01",
	&"spine_02",
	&"spine_03",
	&"neck_01",
	&"upperarm_l",
	&"upperarm_r",
	&"thigh_l",
	&"thigh_r",
]
## The burst this far (m) in from where the shot met him, at the skin and not in the air before it.
const SKIN: float = 0.16
## The flash on him when light struck: it only adds, in its colour (see the shader).
const STING_SHADER: Shader = preload("res://art/shaders/shot_sting.gdshader")

static var _white: ShaderMaterial


static func hero_in(tree: SceneTree) -> PlayerCombat:
	for listener: Node in tree.get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if listener is PlayerCombat:
			return listener

	return null


## Where a shot going from `from` to `to` in this step enters the body; infinite when it does not.
## The whole step counts: a fast one never jumps over him.
static func entry(combat: PlayerCombat, from: Vector3, to: Vector3) -> Vector3:
	var feet: Vector3
	var near: PackedVector3Array
	var apart: float

	if combat == null or combat._is_out or from.is_equal_approx(to):
		return Vector3.INF

	feet = combat.player.global_position
	near = Geometry3D.get_closest_points_between_segments(
		from, to, feet + Vector3.UP * AXIS.x, feet + Vector3.UP * AXIS.y
	)
	apart = near[0].distance_to(near[1])

	if apart > TUNING.shot_body_radius:
		return Vector3.INF

	return near[0].move_toward(from, sqrt(TUNING.shot_body_radius ** 2.0 - apart * apart))


## Gives the blow to the world and shows it on the hero, met at `at`. Struck on the body it is the
## whole blow, wherever on it that was. Returns what became of it.
static func strike(
	combat: PlayerCombat,
	impact: Impact,
	shooter: Node3D,
	at: Vector3,
	tint: Color = HOT,
	kind: ShotBloom.Kind = ShotBloom.Kind.HARD
) -> PlayerCombat.Answer:
	var before: float = combat.vitals.value(Vitals.Pool.HEALTH)
	var is_heavy: bool

	combat.answer = PlayerCombat.Answer.NONE
	Destruction.strike(impact, shooter)

	if combat.answer != PlayerCombat.Answer.HURT:
		return combat.answer

	is_heavy = (
		before - combat.vitals.value(Vitals.Pool.HEALTH)
		>= combat.vitals.maximum(Vitals.Pool.HEALTH) * PlayerStagger.HEAVY_HEALTH_SHARE
	)
	var sound := KeepSounds.pick(shooter, "pierce", BlowSounds.CUT_FLESH)
	BlowSounds.play(combat.player.get_parent(), sound, at, BlowSounds.HERO_HURT_VOLUME_DB)
	show_wound(combat, at, impact.direction, tint, is_heavy, kind)

	return combat.answer


## The blow of a shot that enters the hero at `at`, measured from the chest as PlayerCombat does.
static func blow_at(
	combat: PlayerCombat, at: Vector3, way: Vector3, radius: float, energy: float
) -> Impact:
	var chest: Vector3 = combat.player.global_position + Vector3.UP * PlayerCombat.CHEST_HEIGHT

	return Impact.new(
		chest + (at - chest).limit_length(PlayerCombat.BODY_RADIUS), way, radius, energy
	)


static func show_wound(
	combat: PlayerCombat,
	at: Vector3,
	way: Vector3,
	tint: Color,
	is_heavy: bool,
	kind: ShotBloom.Kind = ShotBloom.Kind.HARD
) -> void:
	var world: Node = combat.player.get_parent()
	var size: float = TUNING.shot_burst_heavy if is_heavy else TUNING.shot_burst
	var is_magic: bool = tint != HOT
	var burst: HitSparks = HitSparks.burst(world, at + way * SKIN, way, is_magic, size)

	# Light and slime raise no dust.
	if is_magic:
		burst.tint(tint)

	bloom(world, at + way * SKIN, way, tint, bloom_size(TUNING.shot_bloom, is_heavy), kind)
	whiten(combat, tint)


## What opens where a shot lands, with its light.
static func bloom(
	world: Node, at: Vector3, way: Vector3, tint: Color, size: float, kind: ShotBloom.Kind
) -> void:
	ShotBloom.burst(world, at, way, tint, size, kind)
	glow(world, at - way * LIGHT_OFF, tint, size)


## How much opens on the hero's body or on his shield, more when is_strong.
static func bloom_size(size: float, is_strong: bool) -> float:
	return size * (TUNING.shot_bloom_strong if is_strong else 1.0)


## A short light on what stands around.
static func glow(world: Node, at: Vector3, tint: Color, share: float = 1.0) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	var fade: Tween

	light.light_color = tint
	light.light_energy = TUNING.shot_light * share
	light.omni_range = LIGHT_REACH
	light.shadow_enabled = false
	light.top_level = true
	light.position = at
	world.add_child(light)
	fade = light.create_tween()
	# All of it at once, then a long tail.
	(
		fade
		. tween_property(light, "light_energy", 0.0, TUNING.shot_light_seconds)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	fade.tween_callback(light.queue_free)


## The flash of a blow over the hero, as on a creature (CreatureBody.show_hit): white for steel, in
## its own colour for light, which leaves his clothes in sight.
static func whiten(combat: PlayerCombat, tint: Color = HOT) -> void:
	var model: CharacterModel = combat.model
	var running: Tween = model.get_meta(FLASH) if model.has_meta(FLASH) else null

	white().shader = CreatureFlinch.FLASH_SHADER if tint == HOT else STING_SHADER
	white().set_shader_parameter(&"tint", Color.WHITE if tint == HOT else tint)
	model.set_meta(
		FLASH, CreatureFlinch.whiten(model, running, TUNING.flash_seconds, _show_white.bind(model))
	)


static func white() -> ShaderMaterial:
	if _white == null:
		_white = CreatureFlinch.flash_look(false).duplicate()
		_white.set_shader_parameter(&"glow", TUNING.hero_flash_glow)
		_white.set_shader_parameter(&"veil", TUNING.hero_flash_veil)
		_white.set_shader_parameter(&"edge", TUNING.hero_flash_edge)

	return _white


static func _show_white(is_white: bool, model: CharacterModel) -> void:
	var look: Material = white()
	var bare: Material = null if is_white else look

	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and mesh.material_overlay == bare:
			mesh.material_overlay = look if is_white else null


## The bone of the body nearest to a point, -1 without any.
static func bone_near(skeleton: Skeleton3D, at: Vector3) -> int:
	var here: Vector3 = skeleton.to_local(at)
	var nearest: int = -1
	var least: float = INF

	for called: StringName in BONES:
		var bone: int = skeleton.find_bone(called)
		var far: float

		if bone < 0:
			continue

		far = skeleton.get_bone_global_pose(bone).origin.distance_to(here)

		if far < least:
			least = far
			nearest = bone

	return nearest


## Where the tip of an arrow flying along `way` through `at` stands in the bone at `bone`.
static func tip_in(bone: Vector3, at: Vector3, way: Vector3) -> Vector3:
	var beside: Vector3 = (at - bone) - way * (at - bone).dot(way)

	return bone + beside.limit_length(TUNING.shot_off_side) - way * TUNING.shot_tip_short
