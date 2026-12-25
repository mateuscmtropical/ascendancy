class_name RoadMule
extends RoadBeast
## A mula de carga dos viajantes: o cavalo da fazenda, menor, com orelhas compridas e a carga no
## lombo. Vai atrás do grupo pelo mesmo caminho e fica presa ao lado do fogo de noite.
## Números do Claude.

const LOAD: PackedScene = preload("res://art/road/saddle.gltf")
const EARS: PackedScene = preload("res://art/road/mule_ears.gltf")
const SMALL: float = 0.84
const HEAD_BONE: StringName = &"Head"
const EARS_AT: Vector3 = Vector3(0.0, 0.16, 0.0)


func _init() -> void:
	super(RoadParty.HORSE, SMALL)


func _ready() -> void:
	var crown: BoneAttachment3D = BoneAttachment3D.new()
	var ears: Node3D = EARS.instantiate()

	super()
	name = "Mule"
	_body.add_child(LOAD.instantiate())
	crown.bone_name = HEAD_BONE
	_skeleton.add_child(crown)
	crown.add_child(ears)
	ears.global_transform = Transform3D(
		global_basis.orthonormalized().scaled(Vector3.ONE * SMALL),
		crown.global_position + global_basis.orthonormalized() * EARS_AT
	)
