class_name HoldfastWater
extends Node3D
## A queda de Holdfast: o córrego do alto acaba na beira da garganta e cai 23 m debaixo da ponte de
## raiz. A água de cima e a de baixo são do rio (HoldfastGround.pour); aqui, a cortina, a bruma e a
## voz. Números do Claude.

const SOUND: AudioStream = preload("res://art/audio/ambience/stream_loop.wav")
## De onde a fita sai e a beira de onde cai, a partir do pé da árvore (x, z do mapa).
const FROM: Vector2 = Vector2(72.0, 51.0)
const LIP: Vector2 = Vector2(79.6, 39.4)
const HALF: float = 3.3
## A que velocidade ela deixa a beira: a parede da garganta avança 7 m até o fundo.
const LEAVES: float = 4.3
const LIFT: float = 0.03
const MISTS: Array[Vector2] = [
	Vector2(-2.2, 0.0), Vector2(0.0, 0.8), Vector2(2.2, -0.2), Vector2(0.4, 3.4)
]
const HEARD_TO: float = 210.0
const SEEN_TO: float = 900.0

var foot: Vector3


## level: a altura da água do córrego na beira, neste espaço; pool: a da garganta.
func _init(level: float, pool: float) -> void:
	var ribbon: WaterRibbon = WaterRibbon.new()
	var from: Vector3 = Vector3(FROM.x, level + LIFT, FROM.y)
	var lip: Vector3 = Vector3(LIP.x, level + LIFT, LIP.y)
	var way: Vector3 = (lip - from).normalized()
	var side: Vector3 = way.cross(Vector3.UP)
	var long: float = from.distance_to(lip)
	var curtain: MeshInstance3D = MeshInstance3D.new()
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	name = "Fall"
	ribbon.half = HALF
	ribbon.leaves = LEAVES
	ribbon.lay(from, side, way, 0.0)
	ribbon.lay(lip, side, way, long)
	foot = ribbon.fall(lip, way, pool, long)
	curtain.mesh = ribbon.mesh()
	curtain.material_override = ArchesWater.new_paint(1.0e6)
	curtain.visibility_range_end = SEEN_TO
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curtain)

	for at in MISTS:
		var mist: WaterMist = WaterMist.new(level - pool)

		mist.position = foot + side * at.x + way * at.y
		mist.scale = Vector3.ONE * 1.7
		mist.visibility_range_end = WaterMist.SEEN_TO
		add_child(mist)

	voice.stream = SOUND
	voice.unit_size = 26.0
	voice.max_distance = HEARD_TO
	voice.position = foot
	voice.pitch_scale = 0.72
	voice.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") >= 0 else &"Master"
	voice.autoplay = true
	add_child(voice)
