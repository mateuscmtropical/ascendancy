class_name HoldfastTree
extends Node3D
## A árvore de Holdfast: o tronco (tools_src/holdfast_tree.py), o elo caído da Corrente por dentro
## do qual ela cresceu, e a copa, que é uma moita só repetida nos lugares do plano, verde-azulada
## do ferro que a árvore bebe. Caem folhas dela o dia todo. Origem no pé do tronco. Números do
## Claude.

const CHAIN_MODELS: String = "res://art/anchorfoot/%s.gltf"
## O elo: o meio, para onde a ponta alta aponta (graus no plano, 0 = leste, contra o relógio visto
## de cima) e quanto ele se levanta. Os mesmos de holdfast_tree.py.
const LINK_MIDDLE: Vector3 = Vector3(0.0, 27.0, 0.0)
const LINK_WAY: float = 110.0
const LINK_RISE: float = 45.0
## De perto cada folha; daqui para longe, a moita com poucos cartões.
const LEAVES_NEAR: float = 190.0
const LEAVES_OVERLAP: float = 6.0
const SHADE_TO: float = 420.0
const TONES: Array[Color] = [
	Color("5cc7b2"), Color("4ab5a4"), Color("7ed8bb"), Color("68c6a3"), Color("9ae0bb")
]
## O pé da copa é mais escuro que o alto: alturas, e quanto.
const LIT_FROM: float = 40.0
const LIT_TO: float = 112.0
const LIT: Vector2 = Vector2(0.72, 1.12)
const FALLING: int = 90
const FALL_SECONDS: float = 17.0
const FALL_FROM: float = 52.0
const FALL_REACH: float = 46.0
const FALL_SIZE: float = 0.17
const FALL_SEEN: float = 170.0

var link: Node3D
var crown: Array[Transform3D] = []


func _init(models: String, clumps: Array) -> void:
	name = "Tree"
	add_child(BuiltPiece.raise(models, "tree"))
	link = BuiltPiece.raise(CHAIN_MODELS, "link")
	link.transform = link_frame()
	add_child(link)
	_leaf(models, clumps)
	add_child(_fall())


static func link_frame() -> Transform3D:
	var way: float = deg_to_rad(LINK_WAY)
	var rise: float = deg_to_rad(LINK_RISE)
	var long: Vector3 = Vector3(cos(way) * cos(rise), sin(rise), -sin(way) * cos(rise))
	var across: Vector3 = Vector3(sin(way), 0.0, cos(way))

	return Transform3D(Basis(across, long, across.cross(long)), LINK_MIDDLE)


func _leaf(models: String, clumps: Array) -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	var tones: Array[Color] = []

	dice.seed = 44

	for clump: Array in clumps:
		var size: float = clump[3]
		var lit: float = lerpf(LIT.x, LIT.y, smoothstep(LIT_FROM, LIT_TO, clump[1]))

		crown.append(
			Transform3D(
				Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, size * 0.92, size)),
				Vector3(clump[0], clump[1], clump[2])
			)
		)
		tones.append(TONES[dice.randi() % TONES.size()].srgb_to_linear() * lit)

	var near: MultiMeshInstance3D = _grown(models % "crown_clump", tones)
	var far: MultiMeshInstance3D = _grown(models % "crown_clump_far", tones)
	var shade: MultiMeshInstance3D = _grown(models % "crown_clump_far", tones)

	near.visibility_range_end = LEAVES_NEAR
	far.visibility_range_begin = LEAVES_NEAR - LEAVES_OVERLAP
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visibility_range_end = SHADE_TO


func _grown(path: String, tones: Array[Color]) -> MultiMeshInstance3D:
	var model: Node = (load(path) as PackedScene).instantiate()
	var group: MultiMeshInstance3D = MultiMeshInstance3D.new()

	group.multimesh = MultiMesh.new()
	group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	group.multimesh.use_colors = true
	group.multimesh.mesh = (
		(model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	)
	model.free()
	group.multimesh.instance_count = crown.size()
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for index in crown.size():
		group.multimesh.set_instance_transform(index, crown[index])
		group.multimesh.set_instance_color(index, tones[index])

	add_child(group)

	return group


func _fall() -> GPUParticles3D:
	var leaves: GPUParticles3D = GPUParticles3D.new()
	var way: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var leaf: QuadMesh = QuadMesh.new()
	var look: StandardMaterial3D = StandardMaterial3D.new()

	leaves.name = "FallingLeaves"
	leaves.amount = FALLING
	leaves.lifetime = FALL_SECONDS
	leaves.preprocess = FALL_SECONDS
	leaves.position.y = FALL_FROM
	leaves.visibility_aabb = AABB(
		Vector3(-FALL_REACH, -FALL_FROM * 1.3, -FALL_REACH) * 1.3,
		Vector3(FALL_REACH * 2.0, FALL_FROM * 1.5, FALL_REACH * 2.0) * 1.3
	)
	leaves.visibility_range_end = FALL_SEEN
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(FALL_REACH, 8.0, FALL_REACH)
	way.gravity = Vector3(0.12, -0.22, 0.08)
	way.initial_velocity_min = 0.6
	way.initial_velocity_max = 1.5
	way.direction = Vector3(0.3, -1.0, 0.2)
	way.spread = 35.0
	way.angle_min = -180.0
	way.angle_max = 180.0
	way.angular_velocity_min = -80.0
	way.angular_velocity_max = 80.0
	way.particle_flag_rotate_y = true
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 1.4
	way.turbulence_noise_scale = 6.0
	way.color = TONES[2]
	leaves.process_material = way
	leaf.size = Vector2(FALL_SIZE, FALL_SIZE * 0.62)
	leaf.orientation = PlaneMesh.FACE_Y
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.9
	leaf.material = look
	leaves.draw_pass_1 = leaf

	return leaves
