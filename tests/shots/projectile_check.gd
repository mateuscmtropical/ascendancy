extends Node3D
## Same scene and timings on either side of the change. Actors stay on their marks
## so that the actual projectile, damage response and gameplay camera can be compared.
const BALL: PackedScene = preload("res://features/combat/fireball.tscn")

var hero: PlayerController
var enemy: Creature
var model: CharacterModel
var hands: WeaponHands
var camera: PlayerCamera
var clock: float = 0.0


func _ready() -> void:
	DisplayServer.window_set_position(Vector2i(-20000, -20000))
	var stage: Node3D = preload("res://tests/shots/creature_fight.tscn").instantiate()
	stage.set_script(null)
	add_child(stage)
	hero = stage.get_node("Player")
	hands = hero.get_node("WeaponHands")
	model = hero.get_node("CharacterModel")
	camera = hero.get_node("CameraYaw")
	hero.make_camera_current()
	# Nightfall, as in the halls where these shots are met: by day a light hides what it lights.
	var sun: DirectionalLight3D = stage.get_node("Sun")
	sun.light_energy = 0.42
	sun.light_color = Color(0.62, 0.72, 1.0)
	(stage.get_node("RimLight") as DirectionalLight3D).light_energy = 0.3
	var world: WorldEnvironment = stage.get_node("WorldEnvironment")
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.045, 0.06, 0.11)
	world.environment.fog_light_color = Color(0.06, 0.08, 0.14)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.86, 1.0)
	world.environment.ambient_light_energy = 0.3
	var floor_mesh: MeshInstance3D = stage.get_node("Ground")
	var paving: StandardMaterial3D = preload("res://art/materials/haven_paving.tres").duplicate()
	paving.albedo_color = Color(0.4, 0.42, 0.5)
	paving.uv1_world_triplanar = true
	paving.uv1_scale = Vector3.ONE * 0.45
	floor_mesh.material_override = paving
	(hero.get_node("PlayerCombat") as PlayerCombat).hurt.connect(_hurt)
	_run.call_deferred()


func _process(delta: float) -> void:
	clock += delta


func _run() -> void:
	hands.set_armed(true)
	await _wait(0.85)
	var front: Vector3 = model.global_basis.z
	camera.rotation.y = atan2(front.x, front.z) - 1.82
	enemy = Creature.new()
	enemy.species = Creature.Species.GOBLIN
	enemy.is_archer = true
	enemy.prey = hero
	enemy.position = front * 8.0
	enemy.group = [enemy]
	enemy.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child(enemy)
	enemy.set_physics_process(false)
	await _wait(0.24)
	_shoot()
	await _wait(1.1)
	hands._block(true)
	await _wait(0.6)
	_shoot()
	await _wait(0.98)
	hands._block(false)
	await _wait(0.35)
	ArmorSpells.loose(enemy, CreatureArcher.ARROW_ENERGY)
	await _wait(1.55)
	BogGlob.fling(
		enemy, enemy.global_position + Vector3.UP, hero.global_position, Vector2(0.78, 35.0)
	)
	await _wait(1.72)
	camera.rotation.y = atan2(-front.x, -front.z) + 0.18
	var ball: Fireball = BALL.instantiate()
	add_child(ball)
	ball.global_position = hero.global_position + Vector3.UP * 1.2 + front * 0.8
	ball.launch(
		ball.global_position.direction_to(enemy.global_position + Vector3.UP),
		FireballSpell.MIN_ENERGY,
		hero.get_node("FireballSpell")
	)
	await _wait(1.35)
	# As it is played: from behind the hero, the wound on the far side of him.
	enemy.vitals.refill()
	_shoot()
	await _wait(1.5)
	ArmorSpells.loose(enemy, CreatureArcher.ARROW_ENERGY)
	await _wait(1.6)
	# From before him: the arrow that goes by, and where it ends.
	camera.rotation.y = atan2(front.x, front.z) + 0.35
	await _wait(0.5)
	CreatureArrow.loose(
		enemy,
		enemy.global_position + Vector3.UP,
		hero.global_position + Vector3.UP + front.cross(Vector3.UP) * 0.8,
		CreatureArcher.ARROW_ENERGY
	)
	await _wait(1.6)
	print("SHOT end ", clock, " hero ", HitFreeze.is_held(hero))
	get_tree().quit()


func _shoot() -> void:
	var from: Vector3 = enemy.global_position + Vector3.UP
	print(
		"SHOT arrow ",
		clock,
		" from ",
		from,
		" to ",
		hero.position,
		" facing ",
		model.global_basis.z
	)
	CreatureArrow.loose(enemy, from, hero.global_position + Vector3.UP, CreatureArcher.ARROW_ENERGY)


func _hurt(damage: float, point: Vector3) -> void:
	print(
		"SHOT hurt ",
		clock,
		" damage ",
		damage,
		" at ",
		point,
		" held ",
		HitFreeze.is_held(hero),
		" archer ",
		HitFreeze.is_held(enemy)
	)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
