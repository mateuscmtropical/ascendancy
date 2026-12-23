extends SceneTree
func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var t: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	var r: PackedFloat64Array = a[1].split_floats(",")
	var f: FileAccess = FileAccess.open(a[0], FileAccess.WRITE)
	for j in int(r[3]):
		for i in int(r[2]):
			var x: float = r[0] + i * r[4]
			var z: float = r[1] + j * r[4]
			f.store_float(t.height_at(x, z))
			f.store_float(t.water_level_at(x, z))
			f.store_float(t.clearing.trails.edge_at(x, z))
	f.close()
	quit()
