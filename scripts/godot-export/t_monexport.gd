extends SceneTree
# Writes every monster, posed as in play, for Blender.
const Stalker:=preload("res://stalker.gd")
var dir:="C:/path/to/last-service-blender/data/"; var saved:={}
func _initialize(): run()
func tex(t)->String:
	if t==null or not t is Texture2D: return ""
	if saved.has(t.get_instance_id()): return saved[t.get_instance_id()]
	var im:Image=t.get_image(); if im==null: return ""
	if im.is_compressed(): im.decompress()
	im.clear_mipmaps(); var f:=dir+"mon_tex_%d.png"%saved.size(); im.save_png(f); saved[t.get_instance_id()]=f; return f
func describe(m)->Dictionary:
	if m is ShaderMaterial:
		var p:={}
		for u in m.shader.get_shader_uniform_list():
			var v=m.get_shader_parameter(u.name)
			if v==null: v=RenderingServer.shader_get_parameter_default(m.shader.get_rid(),u.name)
			p[u.name]=tex(v) if v is Texture2D else ([v.r,v.g,v.b] if v is Color else ([v.x,v.y,v.z] if v is Vector3 else v))
		return {"shader":m.shader.resource_path.get_file(),"params":p}
	if m==null: return {"c":[.5,.5,.5,1]}
	return {"n":m.resource_name,"c":[m.albedo_color.r,m.albedo_color.g,m.albedo_color.b,m.albedo_color.a],"rough":m.roughness,"metal":m.metallic,"tex":tex(m.albedo_texture),"nor":tex(m.normal_texture) if m.normal_enabled else "","vc":m.vertex_color_use_as_albedo,"tr":m.transparency}
func run():
	var w:=Node3D.new(); root.add_child(w); var cam:=Camera3D.new(); w.add_child(cam); cam.position=Vector3(0,1,5)
	for k in [["watcher",0,"walk",.35],["reach",0,"attack1_r",.55],["crawler",1,"walk",.45],["doll",2,"walk",.2],["ceiling",2,"crawl",.5],["baby",3,"stare",.5],["tall",4,"walk",.6]]:
		var m=load(Stalker.VISUALS[k[1]]).instantiate(); w.add_child(m); var ap=m.find_child("AnimationPlayer",true,false); ap.play(k[2]); ap.seek(minf(k[3],ap.current_animation_length*.9),true); ap.pause()
		if k[0]=="ceiling": m.rotation=Vector3(PI*.5,0,0); m.position=Stalker.CEILING_POSE
		await process_frame; await process_frame
		var info:=[]; var f:=FileAccess.open(dir+"mon_%s.bin"%k[0],FileAccess.WRITE); var lo:=Vector3.ONE*99; var hi:=-lo
		for n:MeshInstance3D in m.find_children("*","MeshInstance3D",true,false):
			if not n.is_visible_in_tree() or n.mesh==null: continue
			var sk=n.get_node_or_null(n.skeleton); var baked:Mesh=n.bake_mesh_from_current_skeleton_pose() if n.skin and sk is Skeleton3D else n.mesh
			for s in n.mesh.get_surface_count():
				var a:=baked.surface_get_arrays(s); var src:=n.mesh.surface_get_arrays(s); var x:Transform3D=n.global_transform
				var v:PackedVector3Array=x*(a[0] as PackedVector3Array); var nn:=PackedVector3Array()
				var b:=x.basis.inverse().transposed()
				for q in (a[1] if a[1]!=null else PackedVector3Array()): nn.append((b*q).normalized())
				if nn.size()!=v.size(): nn.resize(v.size())
				var u=src[4]; if u==null or u.size()!=v.size(): u=PackedVector2Array(); u.resize(v.size())
				var c=src[3]; if c==null or c.size()!=v.size(): c=PackedColorArray(); c.resize(v.size()); c.fill(Color.WHITE)
				var ix=a[12]; if ix==null or ix.size()==0: ix=PackedInt32Array(range(v.size()))
				var d:=describe(n.get_active_material(s)); d.node=str(n.name); d.v=v.size(); d.i=ix.size(); d.at=f.get_position(); d.size=x.basis.y.length(); info.append(d)
				for q in [v.to_byte_array(),nn.to_byte_array(),u.to_byte_array(),c.to_byte_array(),ix.to_byte_array()]: f.store_buffer(q)
				for q in v: lo=lo.min(q); hi=hi.max(q)
		f.close(); var j:=FileAccess.open(dir+"mon_%s.json"%k[0],FileAccess.WRITE); j.store_string(JSON.stringify(info)); j.close(); print("MON ",k[0]," ",info.size()," ",lo," ",hi," ",info.map(func(d): return d.node+":"+str(d.i/3)+":"+str(d.get("shader","")))); m.free()
	quit()
