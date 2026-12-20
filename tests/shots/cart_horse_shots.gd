extends Node3D
## Film of the cart horse (record with --write-movie): it walks, takes a blow at STRUCK_AT and
## bolts with the cart, dies at KILLED_AT and the cart stops.

const STRUCK_AT: float = 3.0
const KILLED_AT: float = 7.0
const ENDS_AT: float = 11.0
const CAMERA_FROM: Vector3 = Vector3(6.5, 3.2, 9.0)

@onready var _carriage: Carriage = $Carriage
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	_after(STRUCK_AT, _strike.bind(1500.0))
	_after(KILLED_AT, _strike.bind(30000.0))
	_after(ENDS_AT, get_tree().quit)


func _process(_delta: float) -> void:
	var middle: Vector3 = _carriage.to_global(Vector3(0.0, 1.2, 2.5))

	_camera.look_at_from_position(middle + CAMERA_FROM, middle)


func _after(seconds: float, act: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(act)


func _strike(energy: float) -> void:
	var horse: CartHorse = _carriage.horse()
	var flank: Vector3 = horse.global_position + Vector3.UP

	(horse.find_children("*", "CreatureBody", false, false)[0] as CreatureBody).mark(true)
	horse.take_world_impact(Impact.new(flank, -horse.global_basis.x, 1.0, energy), self)
