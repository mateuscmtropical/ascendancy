class_name BarrowStowaway
extends Node3D
## O goblin a bordo que não ataca (docs/review/andar1_completo.md, §10.6): de noite, atrás do barril
## de maçãs do mascate da Old Barrow, há um goblin maltrapilho só com fome. Quem o acha e não bate
## nele o poupa, uma vez por noite; na terceira ele fica, e do dia seguinte em diante pesa maçãs ao
## lado do mascate, em cima de um caixote. Quem bate nele o perde: ele pula fora, e a conta
## recomeça. Fica no arquivo do progresso. Nome, falas e números: do Claude.

signal spared(times: int)
signal hired
signal bolted

const SECTION: String = "old_barrow"
const KEY: String = "spared"
const GIFT_KEY: String = "goblin_gift"
const SPARES: int = 3
const MODEL: String = "res://art/creatures/goblin/goblin.glb"
const SKIN_KIN: Creature.Species = Creature.Species.GOBLIN_RAGGED
const IDLE: StringName = &"Idle"
const FLINCH: StringName = &"Hit"
const RUN: StringName = &"Run"
## No tronco dela: atrás do barril, e o caixote ao lado da banca.
const HIDES_AT: Vector3 = Vector3(-4.75, 17.0, 1.75)
const HIDES_FACING: float = 180.0
const WORKS_AT: Vector3 = Vector3(-2.75, 17.0, -1.7)
const WORKS_FACING: float = 90.0
const CRATE: PackedScene = preload("res://art/props/Crate_Wooden.gltf")
const CRATE_SIZE: float = 0.62
## Por onde ele foge: a cauda.
const FLEES_TO: Vector3 = Vector3(-2.0, 13.2, -13.6)
const FLEE_SECONDS: float = 1.6
const LOOK: String = "Look behind the barrel"
const TALK: String = "Talk to Grik"
const REACH: float = 2.1
const PLEAS: Array[String] = [
	"No hit! Grik not fight.\nGrik only hungry.",
	"You again. You not hit.\nWhy you not hit?",
	"Goblins say people bad.\nTurtle people not bad. Grik stay.",
]
const CHATTER: Array[String] = [
	"Grik weigh apple.\nGrik honest. Mostly.",
	"Peddler teach Grik count.\nOne. Two. Many.",
	"Night goblins come up tail.\nGrik know them by smell.",
]
const GIFT: String = "This for you. For not hit.\nGrik not steal it. Mostly."
const FAREWELL: String = "Bad! Bad!"
const SAYS_SECONDS: float = 6.0
const COINS: int = 160
const XP: float = 90.0
const LEAST_ENERGY: float = 1.0
const WORDS_HEIGHT: float = 1.75

var times: int = 0
var is_helper: bool = false
var is_here: bool = false
var give: DungeonSwitch

## A noite (dia do relógio) em que ele já foi poupado, ou de que fugiu.
var _last_night: int = -1
var _night: int = 0
var _is_leaving: bool = false
var _chat: int = 0
var _body: Node3D
var _clips: AnimationPlayer
var _crate: Node3D
var _words: Label3D = Label3D.new()
var _until_quiet: float = 0.0


func _init() -> void:
	name = "Stowaway"
	times = int(_kept(KEY, 0))
	is_helper = times >= SPARES
	_words.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_words.font_size = 44
	_words.outline_size = 12
	_words.pixel_size = CarvedStone.PIXEL
	_words.position.y = WORDS_HEIGHT
	add_child(_words)
	_words.hide()


func _enter_tree() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func _process(delta: float) -> void:
	if _until_quiet <= 0.0:
		return

	_until_quiet -= delta
	_words.visible = _until_quiet > 0.0


## night: o número do dia no relógio. Poupado, ele fala, corre
## para a cauda e volta noutra noite; na terceira fica até amanhecer.
func follow(is_night: bool, night: int) -> void:
	var is_wanted: bool = is_night and (_last_night != night or times >= SPARES)

	# A noite acaba na virada do dia do relógio (SkyClock): uma noite, um número.
	_night = night

	if is_helper:
		_settle_in()

		return

	if _is_leaving:
		return

	if is_wanted and not is_here:
		is_here = true
		_appear(HIDES_AT, HIDES_FACING, LOOK)
	elif is_here and not is_night:
		_vanish()
	elif is_here and not is_wanted and _until_quiet <= 0.0:
		_run_off()


## Achado e não atacado.
func spare() -> void:
	if is_helper or _last_night == _night:
		return

	_say(PLEAS[mini(times, PLEAS.size() - 1)])
	times += 1
	_last_night = _night
	_keep(KEY, times)
	spared.emit(times)

	if times >= SPARES:
		hired.emit()
		_pay(XP, 0)


## O ajudante conversa; na primeira vez, dá o que juntou.
func talk() -> void:
	if not _kept(GIFT_KEY, false):
		_keep(GIFT_KEY, true)
		_say(GIFT)
		_pay(0.0, COINS)
	else:
		_say(CHATTER[_chat % CHATTER.size()])
		_chat += 1

	give.reset()


func take_world_impact(impact: Impact, context: Node3D) -> void:
	if not is_here or _is_leaving or BlowAuthor.of(context) is Creature:
		return

	if impact.energy_at(global_position + Vector3.UP * 0.6) < LEAST_ENERGY:
		return

	if is_helper:
		_play(FLINCH)
		_clips.queue(IDLE)
		_say(FAREWELL)

		return

	bolt()


## Apanhou: foge pela cauda, e a confiança volta ao começo.
func bolt() -> void:
	times = 0
	_last_night = _night
	_keep(KEY, 0)
	_say(FAREWELL)
	_run_off()
	bolted.emit()


## Corre até a cauda e pula fora.
func _run_off() -> void:
	var way: Vector3 = FLEES_TO - position
	var motion: Tween = create_tween()

	_is_leaving = true
	give.is_used = true
	rotation.y = atan2(way.x, way.z)
	_play(RUN)
	motion.tween_property(self, "position", FLEES_TO, FLEE_SECONDS)
	motion.tween_callback(_vanish)


## Do dia seguinte em diante, ou já na carga do jogo, ele trabalha na banca.
func _settle_in() -> void:
	if _crate != null:
		return

	is_here = true
	_vanish_body()
	_crate = CRATE.instantiate()
	_crate.scale = Vector3.ONE * CRATE_SIZE
	add_child(_crate)
	_appear(WORKS_AT, WORKS_FACING, TALK)
	_body.position.y = _top_of(_crate)
	_words.position.y = WORDS_HEIGHT + _body.position.y


func _appear(at: Vector3, facing: float, prompt: String) -> void:
	position = at
	rotation_degrees.y = facing
	_vanish_body()
	_body = _goblin()
	add_child(_body)
	_play(IDLE)
	give = DungeonSwitch.make(prompt, REACH, 1.9)
	give.used.connect(talk if prompt == TALK else spare)
	add_child(give)


func _vanish() -> void:
	is_here = false
	_is_leaving = false
	_words.hide()
	_until_quiet = 0.0
	_vanish_body()

	# Na terceira noite ele não vai embora: amanhece na banca.
	is_helper = times >= SPARES


func _vanish_body() -> void:
	for part: Node in [_body, give]:
		if part != null:
			part.queue_free()

	_body = null
	give = null
	_clips = null


## O goblin de tanguinha, no tamanho dos outros da espécie.
func _goblin() -> Node3D:
	var holder: Node3D = Node3D.new()
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	var meshes: Array[GeometryInstance3D] = []

	holder.add_child(model)
	meshes.assign(model.find_children("*", "GeometryInstance3D", true, false))
	CreatureBodyTables.prepare_model(model, meshes, SKIN_KIN)
	_clips = model.find_children("*", "AnimationPlayer", true, false)[0]
	CreatureBodyTables.loop_gaits(_clips, SKIN_KIN)

	return holder


func _play(clip: StringName) -> void:
	if _clips != null:
		_clips.play(clip, 0.2)


static func _top_of(piece: Node3D) -> float:
	var top: float = 0.0

	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, (mesh.transform * mesh.get_aabb()).end.y)

	return top * piece.scale.y


func _say(words: String) -> void:
	_words.text = words
	_until_quiet = SAYS_SECONDS
	_words.show()


func _pay(xp: float, coins: int) -> void:
	if not is_inside_tree():
		return

	if coins > 0:
		get_tree().call_group(Inventory.GROUP, &"add_coins", coins)

	if xp > 0.0:
		get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", xp)


static func _kept(key: String, otherwise: Variant) -> Variant:
	var file: ConfigFile = ConfigFile.new()

	return (
		file.get_value(SECTION, key, otherwise) if file.load(BossLedger.path) == OK else otherwise
	)


static func _keep(key: String, value: Variant) -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, key, value)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the stowaway to %s" % BossLedger.path)
