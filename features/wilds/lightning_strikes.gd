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
const ENERGY: float = 500.0
## Altura do estouro: no chão ele cava; alto (WildsSpellMarks.GROUND_REACH) só pega na árvore.
const DIG_LIFT: float = 0.2
const CROWN_LIFT: float = 2.0
## Os buracos de raio deixam lugar para as crateras das magias (WildsScars.MAX_SCARS); daí em
## diante o raio só chamusca.
const MAX_HOLES: int = 3
const BURST: PackedScene = preload("res://features/combat/fireball.tscn")

var streamer: WildsStreamer
var scars: WildsScars

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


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

	foot.y = scars.height_at(foot)

	return foot


## O raio bateu em foot (dado por pick).
func land(foot: Vector3) -> void:
	var burst: Fireball = BURST.instantiate()
	var digs: bool = scars.scars().size() < MAX_HOLES
	var lift: float = DIG_LIFT if digs else CROWN_LIFT

	burst.energy = ENERGY
	add_child(burst)
	burst.explode(foot + Vector3.UP * lift, Vector3.UP, null)

	if not digs:
		ScorchMark.place(get_tree().root, foot, Vector3.UP, Fireball.radius_for(ENERGY))
