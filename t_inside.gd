extends SceneTree
# Nothing out of doors may stand inside anything else.
var list:=[]; var trees:={}
func tri(m):
	if not trees.has(m): trees[m]=m.generate_triangle_mesh()
	return trees[m]
func crossing(a,b):
	# edges of a through the faces of b
	var t=tri(b.mesh); if t==null: return 0
	var to=b.at.affine_inverse()*a.at; var f=a.mesh.get_faces(); var n=0; var box=b.mesh.get_aabb()
	for i in range(0,f.size(),3):
		var p=[to*f[i],to*f[i+1],to*f[i+2]]; var bb=AABB(p[0],Vector3.ZERO).expand(p[1]).expand(p[2])
		if not box.grow(.001).intersects(bb.grow(.0005)): continue
		for k in 3:
			var hit=t.intersect_segment(p[k],p[(k+1)%3])
			if not hit.is_empty():
				var l=(p[(k+1)%3]-p[k]).length(); var d=(hit.position-p[k]).length()
				if d>.012 and d<l-.012: n+=1
	return n
func inset(bounds: AABB) -> AABB:
	return bounds.grow(-minf(.004, bounds.size[bounds.size.min_axis_index()] * .45))
func add(nm,mesh,at,new): list.append({"name":nm,"mesh":mesh,"at":at,"box":inset(at*mesh.get_aabb()),"new":new})
func _initialize(): run()
func run():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	g.finish_intro(); g.enter_town({"pistol":true,"rounds":6,"reserve":6,"spares":2,"battery":100.,"medkits":0}); await physics_frame
	var s=g.station
	for item in s.outside.find_children("*","GeometryInstance3D",true,false):
		if item is MultiMeshInstance3D:
			var m=item.multimesh; var part=item.get_meta("part",""); var a=m.mesh.get_aabb().size
			if part in ["litter","kerb"]: continue
			if part=="" and m.mesh is BoxMesh or m.mesh is QuadMesh: continue
			var nm=part if part else "kit:"+(m.mesh.resource_name if m.mesh.resource_name else str(a.snapped(Vector3.ONE*.1)))
			for i in m.instance_count: add(nm,m.mesh,item.global_transform*m.get_instance_transform(i),part!="")
		elif item is MeshInstance3D and item.mesh and not (item.mesh is BoxMesh and item.mesh.size.y<.35 and item.mesh.size.x>2.5):
			var root_item=item; while root_item.get_parent()!=s.outside and root_item.get_parent(): root_item=root_item.get_parent()
			var path=item.name; for j in item.mesh.get_surface_count(): var mt=item.mesh.surface_get_material(j); if mt and mt.resource_name: path=mt.resource_name
			list.append({"name":"prop:"+str(path),"mesh":item.mesh,"at":item.global_transform,"box":inset(item.global_transform*item.mesh.get_aabb()),"new":false,"root":root_item})
	list.sort_custom(func(a,b): return a.box.position.x < b.box.position.x)
	var found={}; var pairs=0
	for i in list.size():
		var a=list[i]
		for j in range(i+1,list.size()):
			var b=list[j]
			if b.box.position.x > a.box.end.x: break
			if minf(a.box.position.y,b.box.position.y)>12: continue
			if not a.box.intersects(b.box) or a.get("root")!=null and a.get("root")==b.get("root"): continue
			if a.name.begins_with("kit:") and b.name.begins_with("kit:"): continue
			pairs+=1; var n=crossing(a,b)+crossing(b,a)
			if n:
				var k="%s  IN  %s"%[a.name,b.name]; if not found.has(k): found[k]=[0,[]]
				found[k][0]+=1; if found[k][1].size()<3: found[k][1].append("%s"%((a.box.intersection(b.box).get_center())/3.2).snapped(Vector3.ONE*.01))
	for k in found: print("INSIDE ",found[k][0],"x ",k," cells ",found[k][1])
	print("CHECKED ",list.size()," things, ",pairs," close pairs"); quit()
