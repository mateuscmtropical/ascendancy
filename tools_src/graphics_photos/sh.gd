extends SceneTree
func _init():
	for p in ["lamp_globe","foliage_canopy","foliage_canopy_falling","foliage_canopy_solid_sooty","foliage_canopy_fading","town_masonry","window_glass"]:
		var s:Shader=load("res://art/shaders/%s.gdshader"%p)
		print(p," ",s.get_shader_uniform_list().size())
	var b=Shader.new(); b.code="shader_type spatial; void fragment(){ ALBEDO = 3; foo(); }"; print("bad ",b.get_shader_uniform_list().size())
	quit()
