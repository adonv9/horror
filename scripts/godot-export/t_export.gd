extends SceneTree
# Writes the station and the town out for Blender: world-space triangles per material, plus lights.
var g; var dir:="C:/path/to/last-service-blender/data/"; var saved:={}
func _initialize(): run()
func tex(t)->String:
	if t==null: return ""
	var p:String=t.resource_path
	if p!="" and not "::" in p and FileAccess.file_exists(p): return ProjectSettings.globalize_path(p)
	if saved.has(t.get_instance_id()): return saved[t.get_instance_id()]
	var im:Image=t.get_image(); if im==null: return ""
	if im.is_compressed(): im.decompress()
	var f:=dir+"tex_%d.png"%saved.size(); im.save_png(f); saved[t.get_instance_id()]=f; return f
func describe(m)->Dictionary:
	if m==null: return {"c":[.5,.5,.5,1]}
	if m is ShaderMaterial: return {"shader":m.shader.resource_path,"c":[.2,.2,.2,1]}
	var d:={"n":m.resource_name,"c":[m.albedo_color.r,m.albedo_color.g,m.albedo_color.b,m.albedo_color.a],"rough":m.roughness,"metal":m.metallic,"tex":tex(m.albedo_texture),"nor":tex(m.normal_texture) if m.normal_enabled else "","rt":tex(m.roughness_texture),"rc":m.roughness_texture_channel,"tri":m.uv1_triplanar,"s":[m.uv1_scale.x,m.uv1_scale.y,m.uv1_scale.z],"o":[m.uv1_offset.x,m.uv1_offset.y],"tr":m.transparency}
	if m.emission_enabled: d.e=[m.emission.r,m.emission.g,m.emission.b,m.emission_energy_multiplier]; d.et=tex(m.emission_texture)
	return d
func dump(name:String,top:Node,skip:Array):
	var groups:={}; var lights:=[]
	var todo:=[top]
	while todo:
		var n=todo.pop_back()
		if n in skip: continue
		todo.append_array(n.get_children())
		if n is Light3D and n.is_visible_in_tree() and not n is DirectionalLight3D: lights.append({"p":[n.global_position.x,n.global_position.y,n.global_position.z],"c":[n.light_color.r,n.light_color.g,n.light_color.b],"e":n.light_energy,"r":n.omni_range if n is OmniLight3D else n.spot_range,"spot":n is SpotLight3D})
		var xs:=[]; var mesh:Mesh=null
		if n is MeshInstance3D and n.is_visible_in_tree() and n.mesh and n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: mesh=n.mesh; xs=[n.global_transform]
		elif n is MultiMeshInstance3D and n.is_visible_in_tree() and n.multimesh and n.multimesh.mesh:
			mesh=n.multimesh.mesh; var many=n.multimesh; var count:int=many.visible_instance_count if many.visible_instance_count>=0 else many.instance_count
			for i in count: xs.append(n.global_transform*many.get_instance_transform(i))
		if mesh==null: continue
		for s in mesh.get_surface_count():
			var m=n.material_override if n.material_override else (n.get_active_material(s) if n is MeshInstance3D else mesh.surface_get_material(s))
			var key:int=m.get_instance_id() if m else 0
			if not groups.has(key): groups[key]={"m":m,"v":PackedVector3Array(),"u":PackedVector2Array(),"i":PackedInt32Array()}
			var a:=mesh.surface_get_arrays(s); var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]; var u=a[Mesh.ARRAY_TEX_UV]; var ix=a[Mesh.ARRAY_INDEX]
			if u==null or u.size()!=v.size(): u=PackedVector2Array(); u.resize(v.size())
			if ix==null or ix.size()==0: ix=PackedInt32Array(range(v.size()))
			for x:Transform3D in xs:
				var b:int=groups[key].v.size(); groups[key].v.append_array(x*v); groups[key].u.append_array(u); var j:=PackedInt32Array(); j.resize(ix.size())
				var flip:=x.basis.determinant()<0
				for k in ix.size(): j[k]=ix[k]+b
				if flip:
					for k in range(0,j.size(),3): var t:=j[k]; j[k]=j[k+1]; j[k+1]=t
				groups[key].i.append_array(j)
	var f:=FileAccess.open(dir+name+".bin",FileAccess.WRITE); var info:=[]; var tris:=0
	for k in groups:
		var q=groups[k]; var d:=describe(q.m); d.v=q.v.size(); d.i=q.i.size(); d.at=f.get_position(); f.store_buffer(q.v.to_byte_array()); f.store_buffer(q.u.to_byte_array()); f.store_buffer(q.i.to_byte_array()); info.append(d); tris+=q.i.size()/3
	f.close(); var j:=FileAccess.open(dir+name+".json",FileAccess.WRITE); j.store_string(JSON.stringify({"groups":info,"lights":lights})); j.close(); print("EXPORT ",name," materials ",info.size()," tris ",tris," lights ",lights.size())
func run():
	g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	if g.mode=="scene": g.cutscene.index=99; g.cutscene.finish()
	g.finish_intro(); g.immunity=9999; g.player.set_physics_process(false)
	for c in g.creatures: c.process_mode=Node.PROCESS_MODE_DISABLED
	g.station.restore_power(); await create_timer(1.6).timeout
	dump("station",g.station,g.creatures)
	g.enter_town({"pistol":true,"rounds":6,"reserve":6,"spares":2,"battery":100.,"medkits":0}); g.immunity=9999; g.player.set_physics_process(false)
	for c in g.creatures: c.process_mode=Node.PROCESS_MODE_DISABLED
	await create_timer(1.0).timeout; dump("town",g.station,g.creatures); quit()
