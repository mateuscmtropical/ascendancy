class_name LightningStrikes
extends Node3D
## Os raios da tempestade (Storm) que caem perto: procuram a árvore mais alta em volta, partem e
## queimam o que acertam, abrem um buraco chamuscado no chão e o fogo corre pela relva: é o estouro
## de uma bola de fogo (Fireball) caída do céu. Nunca em quem joga, na água nem na vila.

const LAND_CHANCE: float = 0.4
## Distância de quem vê, em metros, e abertura (radianos) em volta do rumo da câmera.
const DISTANCE: Vector2 = Vector2(28.0, 110.0)
const FRONT_SPREAD: float = 0.65
## O raio é puxado para a árvore mais alta até esta distância (m).
const TREE_PULL: float = 16.0
## Metros da beira da estrada em que ele não cai: a árvore partida ficava atravessada na pista, e o
## herói da volta a pé na chuva parava nela.
const ROAD_ROOM: float = 10.0
const ENERGY: float = 500.0
## Altura do estouro: no chão ele cava; alto (WildsSpellMarks.GROUND_REACH) só pega na árvore.
const DIG_LIFT: float = 0.2
const CROWN_LIFT: float = 2.0
## Os buracos de raio deixam lugar para as crateras das magias (WildsScars.MAX_SCARS); daí em
## diante, e no chão em que a explosão cai daqui a um instante, o raio só chamusca.
const MAX_HOLES: int = 3
const BURST: PackedScene = preload("res://features/combat/fireball.tscn")

var streamer: WildsStreamer
var scars: WildsScars

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
## O estouro do próximo raio, já montado fora da cena: montar a cena da bola de fogo no quadro do
## raio pesava junto com o estrago dele.
var _next_burst: Fireball


func _ready() -> void:
	_ready_next_burst()


func _exit_tree() -> void:
	if is_instance_valid(_next_burst):
		_next_burst.free()


## Onde o próximo raio cai, se cai perto de quem está em viewer olhando para heading (radianos);
## Vector3.INF se ele fica para longe.
func pick(viewer: Vector3, heading: float) -> Vector3:
	var turn: float = heading + _random.randf_range(-FRONT_SPREAD, FRONT_SPREAD)
	var distance: float = _random.randf_range(DISTANCE.x, DISTANCE.y)
	var spot: Vector3 = viewer + Vector3(sin(turn), 0.0, cos(turn)) * distance

	if _random.randf() > LAND_CHANCE:
		return Vector3.INF

	return aim_near(spot, viewer)


## O pé da árvore mais alta perto de spot, ou o chão dele; Vector3.INF onde raio não cai.
func aim_near(spot: Vector3, viewer: Vector3) -> Vector3:
	var tree: Vector3 = streamer.breakables.tallest_tree_near(spot, TREE_PULL)
	var foot: Vector3 = tree if tree.is_finite() else spot
	var away: float = Vector2(foot.x - viewer.x, foot.z - viewer.z).length()

	if away < DISTANCE.x or not scars.covers(foot) or streamer.is_water_at(foot.x, foot.z):
		return Vector3.INF

	if _is_by_the_road(foot):
		return Vector3.INF

	foot.y = scars.height_at(foot)

	return foot


func _is_by_the_road(foot: Vector3) -> bool:
	var clearing: WildsClearing = streamer.terrain.clearing

	if clearing == null or clearing.trails == null:
		return false

	return clearing.trails.edge_at(foot.x, foot.z) < ROAD_ROOM


## O raio bateu em foot (dado por pick).
func land(foot: Vector3) -> void:
	var burst: Fireball = _take_next_burst()
	var digs: bool = scars.scars().size() < MAX_HOLES and not _is_blast_due_at(foot)
	var lift: float = DIG_LIFT if digs else CROWN_LIFT

	burst.energy = ENERGY
	burst.is_bolt = true
	add_child(burst)
	burst.explode(foot + Vector3.UP * lift, Vector3.UP, null)

	if not digs:
		ScorchMark.place(get_tree().root, foot, Vector3.UP, Fireball.bolt_radius_for(ENERGY))


## A explosão prevista cai daqui a um instante no chão de cratera de foot, que já está pronto: outro
## buraco nele jogaria a conta fora, e o estouro acertaria planta por planta.
func _is_blast_due_at(foot: Vector3) -> bool:
	var spot: Vector2 = Vector2(foot.x, foot.z)

	return scars.scars().any(
		func(scar: WildsScar) -> bool: return scar.draft != null and scar.rect.has_point(spot)
	)


## O estouro já montado (ou um novo, se dois raios caem no mesmo quadro); o próximo é montado no
## quadro seguinte.
func _take_next_burst() -> Fireball:
	var burst: Fireball = _next_burst if is_instance_valid(_next_burst) else BURST.instantiate()
	var next_frame: Signal = get_tree().process_frame

	_next_burst = null

	if not next_frame.is_connected(_ready_next_burst):
		next_frame.connect(_ready_next_burst, CONNECT_ONE_SHOT)

	return burst


func _ready_next_burst() -> void:
	if is_inside_tree() and not is_instance_valid(_next_burst):
		_next_burst = BURST.instantiate()
