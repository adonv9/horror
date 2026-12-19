extends SceneTree
# Packs the Blender street parts, and measures the wall kits they sit against.
const B:="C:/path/to/last-service-blender/data/"
func _initialize():
	var raw:=FileAccess.get_file_as_bytes(B+"street_kit.bin"); var all:=Node3D.new(); all.name="StreetKit"; var idx:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(B+"street_kit.json"))
	for nm in idx:
		var mesh:=ArrayMesh.new()
		for d in idx[nm]:
			var n:=int(d.n); var A:=[]; A.resize(Mesh.ARRAY_MAX)
			for off in 2:
				var f:=raw.slice(int(d.at)+off*n*12,int(d.at)+(off+1)*n*12).to_float32_array(); var o:=PackedVector3Array(); o.resize(n)
				for i in n: o[i]=Vector3(f[i*3]-(0.0 if nm in ["span","litter"] else 1.5),f[i*3+1],f[i*3+2])
				A[off]=o
			var st:=SurfaceTool.new(); st.create_from_arrays(A); st.index(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays()); mesh.surface_set_name(mesh.get_surface_count()-1,d.mat)
		var item:=MeshInstance3D.new(); item.mesh=mesh; item.name=nm; all.add_child(item); item.owner=all
	var scene:=PackedScene.new(); scene.pack(all); print("KIT ",all.get_child_count()," save ",ResourceSaver.save(scene,"res://assets/real/street_kit.scn",ResourceSaver.FLAG_COMPRESS)); all.free()
	for kit in ["modular_urban_apartments_facade","modular_factory_facade","rollershutter_window_01"]:
		var s=load("res://assets/real/%s/%s.gltf"%[kit,kit]).instantiate()
		for m in s.find_children("*","MeshInstance3D",true,false):
			var n=str(m.name).trim_prefix(kit+"_")
			if "cornice" in n and "standard_standard" in n or "crown_standard" in n or "base_standard" in n or n in ["window_centered_small_01","window_centered_large_01","window_centered_double_01","door_centered_small_01","door_centered_large_01"] or "shutter" in n: print("BOX ",kit.substr(8,5)," ",n," ",m.mesh.get_aabb())
		s.free()
	quit()
