extends SceneTree
func _init():
	var base:=StandardMaterial3D.new()
	var seen={}
	for f in ["res://art/town/ground.gltf","res://art/town/casarao.gltf","res://art/town/houses/artdeco_w8_1.gltf","res://art/town/houses/palacete_w10_0.gltf","res://art/town/houses/chale_w10_1.gltf","res://art/town/houses/torre_w8_0.gltf","res://art/town/shops/shop_school.gltf","res://art/town/farm/farmhouse.gltf","res://art/town/town_wall.gltf","res://art/town/town_gate.gltf"]:
		var s=load(f).instantiate()
		for m in s.find_children("*","MeshInstance3D",true,false):
			for i in m.mesh.get_surface_count():
				var mat=m.mesh.surface_get_material(i)
				if mat==null: continue
				var n=mat.resource_name
				var d=""
				if mat is StandardMaterial3D:
					for p in base.get_property_list():
						if p.usage&PROPERTY_USAGE_STORAGE and not p.name.begins_with("resource") and mat.get(p.name)!=base.get(p.name):
							var v=mat.get(p.name)
							d+=" "+p.name+"="+(v.resource_path.get_file() if v is Resource else str(v))
				else: d=" SHADER "+mat.resource_path.get_file()
				var fmt=m.mesh.surface_get_format(i)
				var a=m.get_aabb()
				print(f.get_file()," ",m.name," ",a.position.snappedf(.1)," ",a.size.snappedf(.1)," ",n," uv=",bool(fmt&Mesh.ARRAY_FORMAT_TEX_UV)," uv2=",bool(fmt&Mesh.ARRAY_FORMAT_TEX_UV2)," col=",bool(fmt&Mesh.ARRAY_FORMAT_COLOR)," tan=",bool(fmt&Mesh.ARRAY_FORMAT_TANGENT),"" if seen.has(n+d) else d)
				seen[n+d]=1
	quit()
