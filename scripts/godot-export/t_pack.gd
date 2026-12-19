extends SceneTree
# Packs the Blender people and the station's dressing into game files.
const B:="C:/path/to/last-service-blender/"
const DST:="res://assets/real/dead/"
const WHO:=["a_desk","b_thrown","c_sideways","d_folded","d_chair","e_slumped","f_sideways","g_slumped","h_thrown","h_chair","j_thrown","k_slumped","l_sideways","m_folded","n_chair","p_thrown","q_slumped"]
func v3(p):
	var a:=FileAccess.get_file_as_bytes(p).to_float32_array(); var o:=PackedVector3Array(); o.resize(a.size()/3)
	for i in o.size(): o[i]=Vector3(a[i*3],a[i*3+1],a[i*3+2])
	return o
func _initialize():
	for old in DirAccess.get_files_at(DST):
		if old.ends_with(".res"): DirAccess.remove_absolute(DST+old)
	var src:=B+"people/out/"; var done:={}; var src_names:=JSON.parse_string(FileAccess.get_file_as_string(B+"data/cast.json")) as Dictionary
	for nm:String in WHO:
		var k:=nm[0]
		if not done.has(k):
			done[k]=true
			Image.create_from_data(1024,1024,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(src+k+".rgb")).save_jpg(DST+k+".jpg",.9)
			var r:=Image.create_from_data(1024,1024,false,Image.FORMAT_L8,FileAccess.get_file_as_bytes(src+k+".r8")); r.resize(512,512); r.save_jpg(DST+k+"_rough.jpg",.85)
			var cloth:=Image.load_from_file(B+"people/raw/"+src_names[k]+"_normal.jpg"); cloth.resize(1024,1024,Image.INTERPOLATE_LANCZOS); cloth.save_jpg(DST+k+"_cloth.jpg",.88)
			for part in [["",2,0],["_rough",2,0],["_cloth",2,1]]:
				var file:String=DST+k+part[0]+".jpg"; var imp:=FileAccess.open(file+".import",FileAccess.WRITE)
				imp.store_string('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="%s"\n\n[params]\n\ncompress/mode=%d\ncompress/normal_map=%d\nmipmaps/generate=true\n'%[file,part[1],part[2]]); imp.close()
		var u:=FileAccess.get_file_as_bytes(src+k+".uv").to_float32_array(); var uv:=PackedVector2Array(); uv.resize(u.size()/2)
		for i in uv.size(): uv[i]=Vector2(u[i*2],u[i*2+1])
		var A:=[]; A.resize(Mesh.ARRAY_MAX); A[0]=v3(src+nm+".v"); A[1]=v3(src+nm+".n"); A[4]=uv; var ix:=FileAccess.get_file_as_bytes(src+nm+".i").to_int32_array()
		var flip:=0.0
		for i in range(0,ix.size()-2,300): flip+=(A[0][ix[i+1]]-A[0][ix[i]]).cross(A[0][ix[i+2]]-A[0][ix[i]]).dot(A[1][ix[i]])
		if flip>0:
			for i in ix.size()/3: var t:=ix[i*3+1]; ix[i*3+1]=ix[i*3+2]; ix[i*3+2]=t
		A[12]=ix; var st:=SurfaceTool.new(); st.create_from_arrays(A); st.generate_tangents()
		var im:=ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays()); im.generate_lods(50,0,[]); print("DEAD ",nm," ",ix.size()/3," save ",ResourceSaver.save(im.get_mesh(),DST+nm+".res",ResourceSaver.FLAG_COMPRESS))
	# the dressing: one mesh per material and 9.6 m square, so each stays within the lamp limit
	var raw:=FileAccess.get_file_as_bytes(B+"data/dress.bin"); var all:=Node3D.new(); all.name="StationDress"
	for d in JSON.parse_string(FileAccess.get_file_as_string(B+"data/dress.json")):
		var n:=int(d.n); var A:=[]; A.resize(Mesh.ARRAY_MAX); var arr:=[]
		for off in 2:
			var f:=raw.slice(int(d.at)+off*n*12,int(d.at)+(off+1)*n*12).to_float32_array(); var o:=PackedVector3Array(); o.resize(n)
			for i in n: o[i]=Vector3(f[i*3],f[i*3+1],f[i*3+2])
			arr.append(o)
		A[0]=arr[0]; A[1]=arr[1]; var st:=SurfaceTool.new(); st.create_from_arrays(A); st.index(); var item:=MeshInstance3D.new(); item.mesh=st.commit(); item.name="%s_%d"%[d.kind,all.get_child_count()]; item.set_meta("kind",d.kind); item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; all.add_child(item); item.owner=all
	var scene:=PackedScene.new(); scene.pack(all); print("DRESS pieces ",all.get_child_count()," save ",ResourceSaver.save(scene,"res://assets/real/station_dress.scn",ResourceSaver.FLAG_COMPRESS)); all.free(); quit()
