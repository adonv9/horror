extends "res://t_inside.gd"
# New pipes, wires and signs against every prop in the station. Walls are meant to be entered.
func run():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame; await physics_frame
	var fresh=[]
	for n in ["pipes","wires","signs"]:
		for p in get_nodes_in_group(n):
			for m in ([p] if p is MeshInstance3D and p.mesh else [])+p.find_children("*","MeshInstance3D",true,false): fresh.append([m,p,n])
	var mine={}; for f in fresh: mine[f[0]]=f
	var rest=[]
	for m in g.station.find_children("*","MeshInstance3D",true,false):
		if not m.mesh or m.mesh is QuadMesh or m.mesh is PlaneMesh: continue
		var size=(m.global_transform*m.mesh.get_aabb()).size
		if m.mesh is BoxMesh and [size.x,size.y,size.z].max()>2.4: continue
		rest.append(m)
	var found={}; var pairs=0
	for f in fresh:
		var a={"mesh":f[0].mesh,"at":f[0].global_transform}; var box=(a.at*a.mesh.get_aabb()).grow(-.004)
		for m in rest:
			if mine.has(m) and mine[m][1]==f[1] or mine.has(m) and m.get_instance_id()<f[0].get_instance_id(): continue
			if not box.intersects(m.global_transform*m.mesh.get_aabb()): continue
			pairs+=1; var b={"mesh":m.mesh,"at":m.global_transform}; var n=crossing(a,b)+crossing(b,a)
			if n: print("THROUGH ",f[2]," at ",(box.intersection(m.global_transform*m.mesh.get_aabb())).get_center().snapped(Vector3.ONE*.01)," hits ",mine[m][2] if mine.has(m) else str(m.get_path()).right(70)," ",n)
	print("CHECKED ",fresh.size()," against ",rest.size(),", close pairs ",pairs); quit()
