class_name LinkClimb
extends Node3D
## O caminho para cima do elo caído do Grande Lago: a escada que os catadores de ferro pregaram em
## volta de um braço dele e pela costa acima, e o tabuado no alto, a 60 m da água. Lá há um baú, o
## aríete com que eles batiam no elo, e o cesto do cabo que desce ao trapiche (LinkBasket). Batido,
## o elo toca como um sino por todo o lago: as garças levantam, a que dorme abre os olhos e, de
## noite, a Old Barrow responde (OldBarrow.answer). Desenho em docs/review/andar1_completo.md §6.4 e
## §10. Peças: tools_src/link_works.py. Eixos: os do elo antes de ele tombar. Números do Claude.

signal struck

const MODELS: String = "res://art/lake/%s.gltf"
const PLAN_PATH: String = "res://art/lake/plan.json"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## O meio do tabuado (link_works.crown), e de onde pende o aríete.
const CROWN: Vector3 = Vector3(-3.207, 43.798, 0.0)
const RAM: Vector3 = Vector3(-0.28, 2.85, 0.3)
const CHEST: Vector3 = Vector3(1.7, 0.0, 1.9)
const LOOT: Dictionary[StringName, int] = {&"chain_iron": 3, &"mana_crystal": 3}
const COINS: int = 380
## Onde o cesto para no alto, fora da beira; e, embaixo, a quanto do pé do cabo.
const BASKET_TOP: Vector3 = Vector3(0.0, 0.02, -3.85)
const BASKET_FOOT: float = 1.5
const STRIKE: String = "Strike the link"
const CALL: String = "Ring for the basket"
const BELL: AudioStream = preload("res://art/audio/church_bell.wav")
const STRIKE_AT: Vector3 = Vector3(1.0, 0.0, 0.3)
const REACH: float = 1.7
## O aríete: quanto recua e em quanto tempo volta (graus, segundos), e quanto espera para outra.
const DRAWN: float = 34.0
const DRAW_SECONDS: float = 1.1
const BLOW_SECONDS: float = 0.42
const HUSH_SECONDS: float = 9.0
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.42)

var basket: LinkBasket
var chest: DungeonChest
var ram: Node3D
var hammer: DungeonSwitch
var bell: DungeonSwitch

var _plan: Dictionary = {}
var _lamps: Array[OmniLight3D] = []
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## where: o elo sem o tombo, no espaço do dono. foot: o pé do cabo, também no espaço do dono.
func _init(where: Transform3D, foot: Vector3, day_night: DayNightCycle) -> void:
	name = "LinkClimb"
	transform = where
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	_raise("link_stair", Transform3D.IDENTITY)
	_raise("link_deck", Transform3D(Basis.IDENTITY, CROWN))
	_raise("cable_foot", _foot_frame(where.affine_inverse() * foot))
	ram = _raise("link_ram", Transform3D(Basis.IDENTITY, CROWN + RAM))
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = LOOT
	chest.coins = COINS
	chest.position = CROWN + CHEST
	add_child(chest)
	hammer = DungeonSwitch.make(STRIKE, REACH, 1.8)
	hammer.position = CROWN + STRIKE_AT
	hammer.used.connect(strike)
	add_child(hammer)
	_voice.stream = BELL
	_voice.position = CROWN
	_voice.pitch_scale = 0.3
	_voice.unit_size = 90.0
	_voice.max_distance = 1400.0
	add_child(_voice)
	add_child(LampRow.new(_lamps, day_night))


## Põe o cesto na cena. world: este nó no mundo; ground: o chão embaixo, no pé do cabo.
func hang_basket(world: Transform3D, foot: Vector3, listener: Node3D) -> void:
	var top: Vector3 = world * (CROWN + BASKET_TOP)
	var back: Vector3 = (top - foot) * Vector3(1.0, 0.0, 1.0)
	var low: Vector3 = foot + back.normalized() * BASKET_FOOT + Vector3.UP * 0.2

	basket = LinkBasket.new(top, low, listener)
	basket.top_level = true
	add_child(basket)
	add_child(basket.cable())
	bell = DungeonSwitch.make(CALL, 2.4, 1.8)
	bell.position = world.affine_inverse() * (foot + back.normalized() * 3.4)
	bell.is_used = not basket.is_free
	bell.used.connect(basket.call_to.bind(1))
	basket.arrived.connect(_on_basket_arrived)
	add_child(bell)


## O aríete recua, bate e o elo toca.
func strike() -> void:
	var blow: Tween

	if not is_inside_tree():
		return

	hammer.is_used = true
	blow = create_tween()
	(
		blow
		. tween_property(ram, "rotation:z", deg_to_rad(DRAWN), DRAW_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_OUT)
	)
	blow.tween_property(ram, "rotation:z", 0.0, BLOW_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN
	)
	blow.tween_callback(_sound)
	blow.tween_property(ram, "rotation:z", deg_to_rad(9.0), 0.7).set_trans(Tween.TRANS_SINE)
	blow.tween_property(ram, "rotation:z", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	blow.tween_interval(HUSH_SECONDS)
	blow.tween_callback(hammer.reset)


func _sound() -> void:
	_voice.play()
	Destruction.shake_cameras(to_global(CROWN), 0.35, self)
	struck.emit()


## Chegou embaixo: o sino cala até ele subir. No alto: quem está embaixo pode chamar.
func _on_basket_arrived(side: int) -> void:
	bell.is_used = side == 1

	if side == 0:
		bell.reset()


## O pé do cabo abre para o elo: -y do Blender, +z aqui.
func _foot_frame(foot: Vector3) -> Transform3D:
	var back: Vector3 = CROWN + BASKET_TOP - foot

	return Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), foot)


func _raise(piece: String, where: Transform3D) -> Node3D:
	var built: Node3D = BuiltPiece.raise(MODELS, piece)

	built.transform = where
	add_child(built)

	for lamp: Array in (_plan[piece] as Dictionary).get("lamps", []):
		_lamps.append(
			BuiltPiece.lamp(where * Vector3(lamp[0], lamp[1], lamp[2]), LAMP_COLOR, 2.2, 9.0)
		)

	return built
