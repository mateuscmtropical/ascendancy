class_name KnightRift
extends Node3D
## The floor splits from where the great sword of the forsworn knight fell (owner, 2026-12-31:
## "falta o cavaleiro lançar poder"): the crack runs at the hero burning, and out of it burst
## columns of fire, one after the other, each warned by its ring (WarnRing); in the last phase
## lightning takes root under each. Numbers of Claude, the owner chose none.

const RADIUS: float = 1.2
const COLUMN: Vector2 = Vector2(1.9, 5.2)
const COLUMN_SECONDS: float = 0.6
const MARK: float = 3.0
## How wide (m) the fire that bursts out with each column is, and how far the roots go.
const PYRE: float = 4.4
const ROOTS: float = 1.9
## Where the blade fell and where the first column stands (m ahead of him), how far past the hero
## the last one is, and how far it goes at least.
const FELL: float = 2.3
const FIRST: float = 3.4
const BEYOND: float = 2.6
const LEAST: float = 9.0
## The columns stand to one side and the other of the straight way (m).
const SWAY: float = 0.4
## How far (m) the crack wanders off the line between two columns.
const WANDERS: float = 0.17
const SOUND: AudioStream = preload("res://art/audio/break_stone.tres")

var author: Boss
var energy: float = 40.0

var _is_raging: bool = false
## The way of the crack: where the blade fell and then each column, and when it is there.
var _spots: PackedVector3Array = []
var _seconds: PackedFloat32Array = []
var _clock: float = 0.0
var _next: int = 1
var _furrow: KnightFurrow


## From `boss` to his prey. rift: how many columns in y, the first in z seconds and the others w
## seconds apart, as the spikes of BossHazards.
static func open(
	world: Node, boss: Boss, rift: Vector4, strength: float, is_raging: bool = false
) -> void:
	var crack: KnightRift = KnightRift.new()

	crack.author = boss
	crack.energy = strength
	crack._is_raging = is_raging
	crack._lay_out(rift)
	crack.top_level = true
	world.add_child(crack)


## The columns, where there is floor for them.
func _lay_out(rift: Vector4) -> void:
	var from: Vector3 = author.global_position
	var offset: Vector3 = (author.prey.global_position - from) * Vector3(1.0, 0.0, 1.0)
	var way: Vector3 = offset.normalized()
	var reach: float = maxf(offset.length() + BEYOND, LEAST)

	_spots.append(from + way * FELL)
	_seconds.append(0.0)

	for index in int(rift.y):
		var far: float = lerpf(FIRST, reach, index / maxf(rift.y - 1.0, 1.0))
		var side: float = SWAY if index % 2 == 0 else -SWAY
		var spot: Vector3 = from + way * far + way.cross(Vector3.UP) * side
		var height: float = from.y

		if author.ground.is_valid():
			height = author.ground.call(spot.x, spot.z)

		if not is_nan(height):
			_spots.append(Vector3(spot.x, height, spot.z))
			_seconds.append(rift.z + rift.w * index)


func _ready() -> void:
	_furrow = KnightFurrow.new(_is_raging)
	add_child(_furrow)

	for index in range(1, _spots.size()):
		WarnRing.lay(get_parent(), _spots[index], RADIUS, _seconds[index])


func _physics_process(delta: float) -> void:
	_clock += delta
	_furrow.follow(_where_it_runs(), _spots[0].y, delta)

	while _next < _spots.size() and _clock >= _seconds[_next]:
		_break_out(_next)
		_next += 1

	if _next >= _spots.size() and _clock > _seconds[-1] + KnightImpact.SECONDS:
		queue_free()


## The crack gets to each column when that one stands up; after the last it is over.
func _where_it_runs() -> Vector3:
	if _next >= _spots.size():
		return _spots[-1] + Vector3.UP

	var before: Vector3 = _spots[_next - 1]
	var share: float = inverse_lerp(_seconds[_next - 1], _seconds[_next], _clock)
	var aside: Vector3 = (_spots[_next] - before).normalized().cross(Vector3.UP)
	# straight at both ends, and no two stretches of it alike
	var wander: float = sin(share * 17.0 + _next * 2.0) + 0.6 * sin(share * 31.0 + _next)

	return before.lerp(_spots[_next], share) + aside * wander * sin(share * PI) * WANDERS


func _break_out(index: int) -> void:
	var spot: Vector3 = _spots[index]
	var ahead: Vector3 = spot - _spots[index - 1]
	var color: Color = KnightPower.fire_of(float(_is_raging))
	var column: MeshInstance3D = KnightImpact.column(COLUMN, color)
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	KnightImpact.strike(self, spot, ahead, MARK, color)
	KnightPyre.burst(self, spot, ahead, PYRE, _is_raging)

	if _is_raging:
		KnightRoots.spread(self, spot, ROOTS, KnightModel.FURY_COLOR)

	column.top_level = true
	column.position = spot
	add_child(column)
	KnightImpact.burn(column, COLUMN_SECONDS)
	Destruction.strike(
		Impact.new(spot + Vector3.UP * 0.9, Vector3.UP, RADIUS, energy),
		author if is_instance_valid(author) else self
	)
	sound.stream = SOUND
	sound.bus = Destruction.SOUND_BUS
	sound.volume_db = -5.0
	sound.pitch_scale = 1.3
	sound.top_level = true
	sound.position = spot
	add_child(sound)
	sound.play()
