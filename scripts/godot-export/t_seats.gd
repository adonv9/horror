extends SceneTree
# Where every dead person sits, for Blender.
func _initialize(): run()
func run():
	var g=load("res://main.tscn").instantiate(); root.add_child(g); current_scene=g; await physics_frame
	if g.mode=="scene": g.cutscene.index=99; g.cutscene.finish()
	g.station.restore_power(); await create_timer(.5).timeout; var r=g.station.rooms; var o:=[]
	for k in [["rider",r.riders],["guest",r.guests],["clerk",r.clerk.get_children().filter(func(n): return n is MeshInstance3D and n.mesh is ArrayMesh)]]:
		for n in k[1]: o.append({"kind":k[0],"mesh":n.mesh.resource_path.get_file().get_basename(),"p":[n.global_position.x,n.global_position.y,n.global_position.z],"turn":n.global_rotation.y})
	var f=FileAccess.open("C:/path/to/last-service-blender/data/seats.json",FileAccess.WRITE); f.store_string(JSON.stringify(o)); f.close(); print("SEATS ",o.size()); quit()
