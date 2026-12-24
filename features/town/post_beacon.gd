class_name PostBeacon
extends Node3D
## O farol no alto da torre de um posto de vigia: lenha seca num cesto de ferro, apagada há anos. O
## herói sobe a escada e acende; dali em diante o fogo queima dia e noite e se vê de longe, e fica
## guardado no arquivo do progresso (BossLedger.path). Os três do andar são a missão do capitão
## (QuestCatalog.Quest.FIRES), que conta também os acesos antes de ele pedir. Referência: os faróis
## de Gondor. Números do Claude.

signal lit

const SECTION: String = "beacons"
const LIGHT_IT: String = "Light the beacon"
const REACH: float = 2.9
const PROMPT: float = 1.6
const COLOR: Color = Color(1.0, 0.68, 0.36)
const ENERGY: float = 3.6
## A labareda passa a ameia e se vê do pé da torre.
const BLAZE: float = 2.1
const RANGE: float = 38.0
const FADE: Vector2 = Vector2(260.0, 60.0)
## O fogo pega devagar.
const CATCH_SECONDS: float = 3.5

var is_lit: bool = false
var give: DungeonSwitch = DungeonSwitch.make(LIGHT_IT, REACH, PROMPT)

var _key: String
var _lamp: OmniLight3D = OmniLight3D.new()
var _glow: BeaconGlow


## of_post: o nome do posto no plano do andar; platform e basket: altura do piso e da lenha.
func _init(of_post: String, platform: float, basket: float) -> void:
	name = "Beacon"
	_key = of_post.to_snake_case()
	_lamp.light_color = COLOR
	_lamp.omni_range = RANGE
	_lamp.light_energy = ENERGY
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = FADE.x
	_lamp.distance_fade_length = FADE.y
	_lamp.position.y = 1.6
	_lamp.visible = false
	add_child(_lamp)
	give.used.connect(light)
	add_child(give)
	is_lit = was_lit(_key)
	# O interruptor fica no piso; o cesto, na altura do peito.
	give.position.y = platform - basket

	if is_lit:
		_burn()


func _ready() -> void:
	# O caderno das missões entra na cena depois dos postos.
	if is_lit:
		_tell_the_quest.call_deferred()


static func was_lit(key: String) -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, key, false)


func light() -> void:
	if is_lit:
		return

	is_lit = true
	_burn()
	_keep()
	_tell_the_quest()
	lit.emit()

	if is_inside_tree():
		_glow.scale = Vector3.ONE * 0.1
		_lamp.light_energy = 0.0
		create_tween().tween_property(_glow, "scale", Vector3.ONE * BLAZE, CATCH_SECONDS)
		create_tween().tween_property(_lamp, "light_energy", ENERGY, CATCH_SECONDS)


func _burn() -> void:
	give.is_used = true
	_lamp.visible = true
	_glow = BeaconGlow.new(_lamp)
	_glow.scale = Vector3.ONE * BLAZE
	add_child(_glow)


func _tell_the_quest() -> void:
	if is_inside_tree():
		get_tree().call_group(QuestLog.GROUP, &"achieve", QuestCatalog.Quest.FIRES)


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, _key, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the beacon to %s" % BossLedger.path)
