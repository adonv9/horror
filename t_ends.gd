extends SceneTree
# Every pipe and wire must end inside something solid, and every sign must touch its wall.
var bad:=0
func _initialize(): run()
func run():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame; await physics_frame
	var space=g.get_world_3d().direct_space_state
	var solid=func(p,r=.03):
		var q:=PhysicsShapeQueryParameters3D.new(); var s:=SphereShape3D.new(); s.radius=r; q.shape=s; q.transform.origin=p; return not space.intersect_shape(q,1).is_empty()
	var runs=[]
	for p in get_nodes_in_group("pipes"):
		var m=p if p is MeshInstance3D and p.mesh else p.find_children("*","MeshInstance3D",true,false)[0]; var b=m.mesh.get_aabb(); var c=b.get_center()
		runs.append(["pipe",m.global_transform*Vector3(c.x,b.position.y,c.z),m.global_transform*Vector3(c.x,b.end.y,c.z),p])
	for w in get_nodes_in_group("wires"): var e=w.get_meta("ends"); runs.append(["wire",e[0],e[1],w])
	for r in runs:
		for e in [r[1],r[2]]:
			if not solid.call(e): bad+=1; print("LOOSE ",r[0]," end ",e.snapped(Vector3.ONE*.01)," cell ",g.station.cell_at(e)," other end ",(r[2] if e==r[1] else r[1]).snapped(Vector3.ONE*.01))
	for s in get_nodes_in_group("signs"):
		for x in [-1.15,0,1.15]:
			var back=s.global_transform*Vector3(x,0,-.03)
			if not solid.call(back,.012): bad+=1; print("SIGN off the wall at ",s.position," side ",x)
	print("CHECKED ",runs.size()," pipes and wires, ",get_nodes_in_group("signs").size()," signs, bad ",bad); quit()
