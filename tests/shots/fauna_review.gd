extends Node3D
## Ensaio de dia. Lê os dois GLTF diretamente para a comparação também
## enxergar as chaves da revisão anterior sem depender do cache do editor.

var _watcher := Node3D.new()
@onready var _eye: Camera3D = $Camera


func _ready() -> void:
	seed(3112)
	add_child(_watcher)
	_run.call_deferred()


func _run() -> void:
	await _farm("cow", "WalkSlow", 1.4)
	await _farm("pig", "Walk", 0.7)
	await _cats()
	await _hens()
	await _doves()
	await _heron()
	await _flock()
	print("FAUNA COMPLETE")
	get_tree().quit()


func _view(center: Vector3, offset: Vector3) -> void:
	_eye.look_at_from_position(center + offset, center)


func _farm(kind: String, clip: String, height: float) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := "res://art/town/farm/animals/%s.gltf" % kind
	if doc.append_from_file(path, state) != OK:
		push_error(path)
		get_tree().quit(1)
		return
	var animal := doc.generate_scene(state) as Node3D
	add_child(animal)
	var player: AnimationPlayer = animal.find_child("AnimationPlayer", true, false)
	_view(Vector3.UP * height * 0.54, Vector3(2.3, 0.48, 1.45) * height)
	for action in ["Idle", clip]:
		var animation := player.get_animation(action)
		animation.loop_mode = Animation.LOOP_LINEAR
		player.play(action, 0.16)
		print("PROBE ", kind, " ", action, " ", animation.length)
		for frame in 270:
			await get_tree().physics_frame
	animal.queue_free()


func _cats() -> void:
	var cat := StreetCat.new(StreetCat.Pose.SIT, Color.ORANGE, Color.BROWN, ["Purr"])
	add_child(cat)
	cat.set_process(false)
	_view(Vector3.UP * 0.32, Vector3(0.5, 0.2, 1.16))
	for frame in 330:
		if frame == 65:
			cat.notice(Vector3.BACK, 10.0)
		if frame == 138:
			cat.purr()
		cat.live(Vector3(sin(frame * 0.035), 0, 1), 1.0 / 60.0)
		await get_tree().physics_frame
	cat.queue_free()


func _hens() -> void:
	var terrain := WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var place := GlasshavenSite.place_among(terrain.clearing.pads.places)
	var hens := HavenHens.new(place, _watcher, null)
	add_child(hens)
	var spot := hens.coops[0]
	_watcher.global_position = Vector3(spot.x, 0, spot.y)
	hens.look_around()
	var target := hens.spot_of(HavenHens.PENNED)
	$Ground.position.y = hens._floor_at(target) - 0.04
	for frame in 300:
		if frame == 160:
			target = hens.spot_of(HavenHens.PENNED)
			_watcher.position = Vector3(target.x, 0, target.y + 0.6)
		if frame == 161:
			_watcher.position.z -= 0.2
		var here := hens.spot_of(HavenHens.PENNED)
		_view(Vector3(here.x, hens._floor_at(here) + 0.23, here.y), Vector3(1.8, 0.78, 1.7))
		await get_tree().physics_frame
	hens.queue_free()
	$Ground.position.y = 0


func _doves() -> void:
	var doves := SquareDoves.new()
	add_child(doves)
	doves.position = -SquareDoves.CENTER
	doves.set_process(false)
	for frame in 690:
		doves._flight = (frame - 90) / 60.0
		doves.pose(frame / 60.0)
		var bird := doves.to_global(doves._stand_of(0, frame / 60.0).origin)
		_view(bird + Vector3.UP * 0.1, Vector3(1.25, 0.46, 1.36))
		await get_tree().physics_frame
	doves.queue_free()


func _heron() -> void:
	_watcher.position = Vector3.FORWARD * 12.0
	var bird := LanternHeron.new(Transform3D.IDENTITY, Vector3.ZERO, null, _watcher)
	add_child(bird)
	for frame in 460:
		if frame == 64:
			_watcher.position = Vector3.FORWARD * 3.0
		_view(bird.position + Vector3.UP, Vector3(4.4, 0.75, 1.4))
		await get_tree().physics_frame
	bird.queue_free()


func _flock() -> void:
	var flock := BirdFlock.new()
	add_child(flock)
	flock._random.seed = 3112
	flock.multimesh = flock._build_multimesh()
	flock.launch_across(Vector3.ZERO)
	for frame in 390:
		_view(flock.position + flock.basis.z * 5, Vector3(13, -7, 14))
		await get_tree().physics_frame
	print("PROBE flock ", flock.is_flying())
