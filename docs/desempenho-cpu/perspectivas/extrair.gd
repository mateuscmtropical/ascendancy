extends SceneTree
## Offscreen test only. Uses the game's build path; exports no sound, texture or file from an external service.
var city: bool = false
var seen: Dictionary = {}
var meshes: Array = []
var instances: Array = []
var lamps: Array = []
var omitted: Dictionary = {}
var file: FileAccess
var mm_placements:Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func pack_floats(v: Variant) -> Array:
	if v == null or v.size()==0: return [0,0]
	var b: PackedByteArray = v.to_byte_array()
	var off:=file.get_position()
	file.store_buffer(b)
	return [off,b.size()]

func triple(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func trans(t: Transform3D) -> Array:
	return [triple(t.basis.x), triple(t.basis.y), triple(t.basis.z),triple(t.origin)]

func material_info(m: Material) -> Dictionary:
	if m==null:return {}
	var d: Dictionary={"tint":[0.65,0.65,0.65],"shader":"","opaque":true,"mask":false}
	var c:=Color.WHITE
	if m is BaseMaterial3D:
		c=m.albedo_color
		d.opaque=m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
	elif m is ShaderMaterial and m.shader:
		var shader_name:=String(m.shader.resource_path).get_file()
		d.shader=shader_name
		d.opaque=not ("ALPHA =" in m.shader.code or "ALPHA=" in m.shader.code or "blend_add" in m.shader.code or "depth_draw_never" in m.shader.code)
		if shader_name=="cave_rock.gdshader":
			d.mask=true
			c=Color(.56,.53,.49)
			var wall:Variant=m.get_shader_parameter(&"wall_tint")
			if wall is Color:c=wall
			elif wall is Vector3:c=Color(wall.x,wall.y,wall.z)
		else:
			var v:Variant=m.get_shader_parameter(&"tint")
			if v is Color:c=v
			elif v is Vector3:c=Color(v.x,v.y,v.z)
	d.tint=[c.r,c.g,c.b]
	return d

func mesh_id(mesh: Mesh) -> int:
	var key:=mesh.get_instance_id()
	if seen.has(key):return seen[key]
	var ix:=meshes.size()
	seen[key]=ix
	var surfaces: Array = []
	for s in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX]==null:
			omitted['unreadable_surface']=omitted.get('unreadable_surface',0)+1
			continue
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES:
			omitted['non_triangles']=omitted.get('non_triangles',0)+1
			continue
		surfaces.append([pack_floats(arrays[Mesh.ARRAY_VERTEX]),pack_floats(arrays[Mesh.ARRAY_NORMAL]),pack_floats(arrays[Mesh.ARRAY_COLOR]),pack_floats(arrays[Mesh.ARRAY_INDEX]),material_info(mesh.material if mesh is PrimitiveMesh else mesh.surface_get_material(s))])
	meshes.append(surfaces)
	return ix

func walk(node: Node, p: Transform3D) -> void:
	var x:=p
	if node is Node3D:
		if not node.visible:
			omitted['hidden_subtrees']=omitted.get('hidden_subtrees',0)+1
			return
		x = p*node.transform
	if city and node is MeshInstance3D and (node.visibility_range_begin > 0.0 or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY):
		omitted['distant_or_shadow_only_mesh']=omitted.get('distant_or_shadow_only_mesh',0)+1
		return
	if node is MeshInstance3D and node.mesh:
		if node.skin!=null:
			omitted["skinned_meshes"]=omitted.get("skinned_meshes",0)+1
			return
		instances.append([mesh_id(node.mesh),trans(x),node.visibility_range_end,material_info(node.material_override)])
	elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		var mm:MultiMesh=node.multimesh
		var end:=mm.instance_count if mm.visible_instance_count<0 else mini(mm.instance_count,mm.visible_instance_count)
		var idx:=mesh_id(mm.mesh)
		if mm_placements.has(node.get_instance_id()):
			var placed:Array=mm_placements[node.get_instance_id()]
			if end!=placed.size():push_error("Unexpected mismatch for "+str(node.name));quit(4);return
			for i in end:
				instances.append([idx,trans(x*(placed[i] as Transform3D)),node.visibility_range_end,material_info(node.material_override)])
		else:
			# Dummy does not keep a CPU copy of transforms. Refuse default identity values.
			omitted["unavailable_multimesh_transforms"]=omitted.get("unavailable_multimesh_transforms",0)+end
	elif node is OmniLight3D:
		lamps.append([triple(x.origin),node.omni_range,node.light_energy,[node.light_color.r,node.light_color.g,node.light_color.b]])
	elif node is GPUParticles3D or node is CPUParticles3D:
		omitted['particle_systems']=omitted.get('particle_systems',0)+1
	for child in node.get_children(): walk(child,x)

func run() -> void:
	var prefix:=OS.get_environment("SCENE_GEOMETRY_OUT")
	if prefix.is_empty():quit(2);return
	var id:=StringName(OS.get_environment("SCENE_BOSS"))
	if id==&"glasshaven":
		city=true
		var terrain=load("res://world/wilds_terrain.gd").new(load("res://features/wilds/wilds.gd").DEFAULT_SEED,0,null)
		var site=load("res://world/glasshaven_site.gd")
		var at=site.place_among(terrain.clearing.pads.places)
		var hero:=Node3D.new()
		hero.position=Vector3(site.GATE.x,14,site.GATE.y)
		var street=load("res://features/town/glasshaven.gd").new(at,null,hero)
		file=FileAccess.open(prefix+".bin",FileAccess.WRITE)
		var plan:Dictionary=site.document()["pieces"]
		for key:String in plan:
			var art=street.get_node_or_null(NodePath(key.to_pascal_case()))
			if art==null:push_error("Missing built street piece: "+key);quit(3);return
			walk(art,Transform3D.IDENTITY)
		file.close()
		file=FileAccess.open(prefix+".json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"meshes":meshes,"instances":instances,"point_lights":lamps,"omitted":omitted,"opaque_street_piece_ids":plan.keys()}))
		file.close()
		print("SCENE_GEOMETRY ",id," ",meshes.size()," meshes ",instances.size()," instances ",plan.size()," pieces ",omitted)
		street.free();hero.free();quit()
		return
	var place=load("res://world/wilds_place.gd").new()
	place.boss_id=id
	var dungeon=load("res://features/floor/dungeon.gd").make(place)
	# All coordinates in local plan metres, rather than absolute world origin.
	file=FileAccess.open(prefix+".bin",FileAccess.WRITE)
	if id==&"boss_2":
		# Same source array sent by DungeonKeep._drawing to set_instance_transform. Match name and count,
		# fail if a structural draw is missing, never guess readback from Dummy.
		var keep=dungeon.keep
		for letter in keep._pieces_by_region:
			var grouped:Dictionary={}
			for part in keep._pieces_by_region[letter]:
				grouped.get_or_add(String(part[0]).to_pascal_case(),[]).append(part[1])
			for draw in grouped:
				var node=keep.regions[letter].get_node_or_null(NodePath(draw))
				if not node is MultiMeshInstance3D or node.multimesh.instance_count!=grouped[draw].size():
					push_error("Readback mismatch: "+str(letter)+"/"+str(draw));quit(3);return
				mm_placements[node.get_instance_id()]=grouped[draw]
		for child in keep.get_children():walk(child,Transform3D.IDENTITY)
	else:
		for child in dungeon.get_children():walk(child,Transform3D.IDENTITY)
	file.close()
	file=FileAccess.open(prefix+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"meshes":meshes,"instances":instances,"point_lights":lamps,"omitted":omitted}))
	file.close()
	print("SCENE_GEOMETRY ",id," ",meshes.size()," meshes ",instances.size()," instances ",lamps.size()," lamps ",omitted)
	dungeon.free()
	quit()
