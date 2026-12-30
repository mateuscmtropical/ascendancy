class_name AppleBait
extends ErrandPost
## Uma maçã caída da árvore do pomar (AppleTree): um javali larga o que faz e vai comê-la, de
## focinho no chão, sem ligar para o herói até apanhar ou acabar.

const EATER: Creature.Species = Creature.Species.BOAR
const SMELL: float = 20.0
const EAT_SECONDS: float = 5.0
## Sem ninguém que a coma, ela some.
const LAST_SECONDS: float = 16.0
const FALL_SECONDS: float = 0.42
const FALL_HEIGHT: float = 3.2
## Quanto o focinho desce para comer, e o vai e vem dele.
const BOW: float = 0.24
const NOD: float = 0.07
const NOD_RATE: float = 9.0
const PIECE: String = "apple_loose"

var _age: float = 0.0
var _eaten: float = 0.0
var _apple: MeshInstance3D = MeshInstance3D.new()


static func drop(world: Node, mesh: Mesh, spot: Vector3, hero: Node3D) -> AppleBait:
	var bait: AppleBait = AppleBait.new()

	bait.name = "AppleBait"
	bait.prey = hero
	bait.stand = spot
	bait.area = Rect2(Vector2(spot.x, spot.z) - Vector2.ONE * SMELL, Vector2.ONE * SMELL * 2.0)
	bait._apple.mesh = mesh
	bait.add_child(bait._apple)
	bait.top_level = true
	bait.position = spot
	world.add_child(bait, true)

	return bait


## O lugar dela já veio pronto: não é uma peça da planta.
func _ready() -> void:
	var fall: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	add_to_group(Destruction.RESTORABLE_GROUP)
	_apple.position.y = FALL_HEIGHT
	(
		fall
		. tween_property(_apple, "position:y", 0.0, FALL_SECONDS)
		. set_trans(Tween.TRANS_BOUNCE)
		. set_ease(Tween.EASE_OUT)
	)


func _physics_process(delta: float) -> void:
	_age += delta
	super(delta)

	if _age >= LAST_SECONDS and _eaten <= 0.0 or _hush > 0.0:
		restore()


func restore() -> void:
	super()
	queue_free()


func _exit_tree() -> void:
	_let_go()


func _is_wanted() -> bool:
	return _age >= FALL_SECONDS


func _can_go(boar: Creature) -> bool:
	return (
		boar.species == EATER
		and not boar is Boss
		and not boar.is_stunned()
		and boar.mood() in [Creature.Mood.WANDER, Creature.Mood.NOTICE, Creature.Mood.HUNT]
	)


func _let_go() -> void:
	if is_instance_valid(worker):
		worker._body._lift.rotation.x = 0.0

	super()


func _work(delta: float) -> void:
	_eaten += delta
	worker._body._lift.rotation.x = BOW + NOD * sin(_eaten * NOD_RATE)
	_apple.scale = Vector3.ONE * lerpf(1.0, 0.35, _eaten / EAT_SECONDS)

	if _eaten >= EAT_SECONDS:
		restore()
