extends Node
## Por que a primeira vez de um efeito trava o jogo: a cada quadro em que a placa compilou pipeline
## novo, imprime uma linha "COMPILA" com quantos vieram de cada origem, quanto o quadro demorou, o
## que entrou na cena ("novos") e o que mudou de cara ("mudaram": apareceu, trocou de material ou
## passou a se ver através) nos últimos RECENT quadros. "mesh", "surface" e "draw" seguram o quadro;
## "special" corre ao lado, sem travar. Só diz a verdade com a placa de verdade (sem tela não há
## pipeline nenhum). keep_halls_film --watch.

const COUNTERS: Dictionary[String, RenderingServer.RenderingInfo] = {
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
}
const RECENT: int = 3
const MOST_NAMES: int = 24

var _last: Dictionary[String, int] = {}
var _born: Dictionary[String, int] = {}
var _changed: Dictionary[String, int] = {}
## Número de quem se desenha -> a cara dele no quadro anterior.
var _faces: Dictionary[int, int] = {}
var _ticks: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_last = _counted()
	_ticks = Time.get_ticks_usec()
	get_tree().node_added.connect(_note)


func _process(_delta: float) -> void:
	var now: Dictionary[String, int] = _counted()
	var ticks: int = Time.get_ticks_usec()
	var grown: PackedStringArray = []
	var frame: int = Engine.get_process_frames()

	for source in now:
		if now[source] > _last[source]:
			grown.append("%s=+%d" % [source, now[source] - _last[source]])

	for id: int in _faces.keys():
		_compare(id, frame)

	if not grown.is_empty():
		print(
			(
				"COMPILA quadro=%d ms=%d %s novos: %s mudaram: %s"
				% [
					frame,
					(ticks - _ticks) / 1000,
					" ".join(grown),
					", ".join(_born.keys().slice(0, MOST_NAMES)),
					", ".join(_changed.keys().slice(0, MOST_NAMES)),
				]
			)
		)

	_forget_old(_born, frame)
	_forget_old(_changed, frame)
	_last = now
	_ticks = ticks


func _note(node: Node) -> void:
	if node is GeometryInstance3D or node is Decal:
		_born[_title_of(node, node.get_class())] = Engine.get_process_frames()

	if node is GeometryInstance3D:
		_faces[node.get_instance_id()] = 0


func _compare(id: int, frame: int) -> void:
	var drawn: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
	var face: int

	if drawn == null:
		_faces.erase(id)

		return

	face = _face_of(drawn)

	if face != _faces[id] and face != 0:
		_changed["%s%s" % [_title_of(drawn, drawn.name), _seen_through(drawn)]] = frame

	_faces[id] = face


## 0 para quem não se vê. São centenas por quadro: só conta, sem listas.
static func _face_of(drawn: GeometryInstance3D) -> int:
	var body: MeshInstance3D = drawn as MeshInstance3D
	var face: int

	if not drawn.is_visible_in_tree():
		return 0

	face = 7 + _number_of(drawn.material_override) + _number_of(drawn.material_overlay) * 3

	if drawn.transparency > 0.0:
		face += 1

	if body != null and body.mesh != null:
		for surface in body.get_surface_override_material_count():
			face = face * 5 + _number_of(body.get_surface_override_material(surface))

	return face


static func _number_of(worn: Material) -> int:
	return 0 if worn == null else worn.get_instance_id()


static func _seen_through(drawn: GeometryInstance3D) -> String:
	return " (através)" if drawn.transparency > 0.0 else ""


static func _forget_old(named: Dictionary[String, int], frame: int) -> void:
	for called: String in named.keys():
		if named[called] < frame - RECENT:
			named.erase(called)


static func _title_of(node: Node, called: String) -> String:
	var owner_of_it: Node = node

	while owner_of_it != null and _script_of(owner_of_it).is_empty():
		owner_of_it = owner_of_it.get_parent()

	return "%s>%s" % [_script_of(owner_of_it), called]


static func _script_of(node: Node) -> String:
	var script: Script = node.get_script() if node != null else null

	return "" if script == null else String(script.resource_path).get_file().get_basename()


static func _counted() -> Dictionary[String, int]:
	var counted: Dictionary[String, int] = {}

	for source in COUNTERS:
		counted[source] = RenderingServer.get_rendering_info(COUNTERS[source])

	return counted
