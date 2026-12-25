class_name StrayScarecrow
extends Node3D
## O espantalho a mais de Westfold (docs/review/andar1_completo.md, §6.2): um viajante enfeitiçado,
## na cruz seguinte à do último Thresher. De dia é palha, mas há uma mochila ao pé da cruz; de
## noite, quem chega perto e escuta corta as cordas, e ele volta a ser gente. Dali em diante acampa
## ali, ao lado da cruz vazia. Fica no arquivo do progresso. Lugar e falas: do Claude.

signal freed

const SECTION: String = "westfold"
const KEY: String = "stray"
const DUMMY: PackedScene = preload("res://features/westfold/thresher_model.tscn")
const BODY: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const POST: String = "res://art/westfold/%s.gltf"
const LISTEN: String = "Listen to the scarecrow"
const ONLY_STRAW: String = "Straw. And, very faint, a heartbeat."
const THANKS: String = "Three harvests on that stick!\nI only stopped to ask the way."
const REACH: float = 2.6
const REFUSAL_SECONDS: float = 3.5
const THANKS_SECONDS: float = 9.0
const COINS: int = 180
const XP: float = 120.0
const SEEN_TO: float = 180.0
## Em volta da cruz (à direita, à frente): a mochila, e o acampamento de depois.
const PACK_AT: Vector2 = Vector2(0.75, -0.35)
const FIRE_AT: Vector2 = Vector2(2.6, 1.2)
const LOG_AT: Vector2 = Vector2(3.5, 0.2)
const BED_AT: Vector2 = Vector2(4.6, 2.4)
const STANDS_AT: Vector2 = Vector2(0.0, 0.95)
const SIT_LIFT: float = 0.02
const STRAW: Color = Color(0.86, 0.72, 0.38)
const STRAW_COUNT: int = 70

var is_free: bool = false
var dummy: Node3D
var traveller: BeatWalker
var give: DungeonSwitch = DungeonSwitch.make(LISTEN, REACH, 2.5)

## Onde a cruz está no mundo (Westfold a põe nos eixos dela).
var _frame: Transform3D
var _ground: Callable
var _day_night: DayNightCycle
var _listener: Node3D


func _init(ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	var place: Vector2 = ThresherField.spare_post()

	name = "StrayScarecrow"
	_ground = ground
	_day_night = day_night
	_listener = listener
	position = Vector3(place.x, float(ground.call(place.x, place.y)), place.y)
	rotation.y = ThresherField.facing_at(place)
	_frame = transform
	add_child(BuiltPiece.raise(POST, "crow_post", true, SEEN_TO))
	_set_down("backpack", PACK_AT, 0.7)
	is_free = was_freed()

	if is_free:
		_make_camp()

		return

	dummy = DUMMY.instantiate()
	add_child(dummy)
	give.used.connect(listen)
	add_child(give)


static func was_freed() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


func listen() -> void:
	if is_free:
		return

	if not _is_night():
		give.refuse(ONLY_STRAW, REFUSAL_SECONDS)

		return

	is_free = true
	give.is_used = true
	_keep()
	dummy.queue_free()
	traveller = _person(&"ual1/Idle_Talking", STANDS_AT)
	freed.emit()

	if is_inside_tree():
		_scatter_straw()
		_thank()
		get_tree().call_group(Inventory.GROUP, &"add_coins", COINS)
		get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", XP)


func _is_night() -> bool:
	return _day_night == null or _day_night.lamp_amount() > WestfoldFolk.DUSK


func _spot(at: Vector2, lift: float = 0.0) -> Vector3:
	var flat: Vector3 = _frame * Vector3(at.x, 0.0, at.y)

	return Vector3(at.x, float(_ground.call(flat.x, flat.z)) - _frame.origin.y + lift, at.y)


func _set_down(goods: String, at: Vector2, turn: float) -> void:
	add_child(RoadGoods.piece(goods, Transform3D(Basis(Vector3.UP, turn), _spot(at))))


func _person(idle: StringName, at: Vector2) -> BeatWalker:
	var person: BeatWalker = WestfoldFolk.new_farmer(BODY, 2)

	person.name = "Stray"
	person.idle_animation = idle
	person.gives_way_to = _listener
	person.position = _spot(at)
	add_child(person)

	return person


## O acampamento de quem não tem mais pressa: fogo, tronco, cama enrolada, e ele sentado.
func _make_camp() -> void:
	var fire: WildsCampFire = WildsCampFire.new()

	_set_down("cook_fire", FIRE_AT, 0.0)
	_set_down("log_seat", LOG_AT, atan2(FIRE_AT.x - LOG_AT.x, FIRE_AT.y - LOG_AT.y))
	_set_down("bedroll", BED_AT, 1.1)
	fire.position = _spot(FIRE_AT)
	add_child(fire)
	traveller = _person(&"ual1/Sitting_Idle", LOG_AT)
	traveller.position.y += SIT_LIFT
	traveller.rotation.y = atan2(FIRE_AT.x - LOG_AT.x, FIRE_AT.y - LOG_AT.y)


func _thank() -> void:
	var words: Label3D = Label3D.new()

	words.text = THANKS
	words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	words.font_size = 44
	words.outline_size = 12
	words.pixel_size = CarvedStone.PIXEL
	words.position = _spot(STANDS_AT, 2.3)
	add_child(words)
	get_tree().create_timer(THANKS_SECONDS).timeout.connect(words.queue_free)


func _scatter_straw() -> void:
	var straws: GPUParticles3D = GPUParticles3D.new()
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var stalk: BoxMesh = BoxMesh.new()
	var paint: StandardMaterial3D = StandardMaterial3D.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.7, 0.8, 0.2)
	process.direction = Vector3.UP
	process.spread = 80.0
	process.initial_velocity_min = 1.0
	process.initial_velocity_max = 3.6
	process.gravity = Vector3(0.3, -3.2, 0.2)
	process.damping_min = 0.6
	process.damping_max = 1.4
	process.angle_max = 360.0
	process.particle_flag_rotate_y = true
	paint.albedo_color = STRAW
	stalk.size = Vector3(0.012, 0.22, 0.012)
	stalk.material = paint
	straws.amount = STRAW_COUNT
	straws.lifetime = 2.6
	straws.one_shot = true
	straws.explosiveness = 0.95
	straws.process_material = process
	straws.draw_pass_1 = stalk
	straws.position.y = 1.2
	straws.finished.connect(straws.queue_free)
	add_child(straws)
	straws.emitting = true


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the stray to %s" % BossLedger.path)
