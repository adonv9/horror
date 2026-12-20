extends SceneTree
# Check the moving pistol frame rather than a fixed screen position.
func _initialize() -> void:
	var lab := preload("res://pistol_gallery.gd").new()
	root.add_child(lab)
	var gear := Node3D.new()
	root.add_child(gear)
	await process_frame
	var failures := 0
	var samples := 0
	for clip in 2:
		for pose in 4:
			lab.pose = pose
			lab.start(clip,gear)
			var last := .17
			for i in 145:
				lab.tick(1./120.)
				var t := lab.elapsed
				if t<.895 or t>1.099: continue
				var s := lab.source
				var relative := s.get_bone_global_pose(lab.body_id).affine_inverse()*s.get_bone_global_pose(lab.mag_id)
				var offset := lab.seated.origin-relative.origin
				var depth := offset.dot(lab.axis)
				if (offset-depth*lab.axis).length()>.0001 or depth>last+.0001 or depth<-.0001:
					failures+=1
				if t<.90 and depth<.16 or t>=1.055 and depth>.0001:
					failures+=1
				if relative.basis.y.distance_to(lab.seated.basis.y)>.0001:
					failures+=1
				last=depth
				samples+=1
			lab.finish()
	print("Aligned insertion samples ",samples," failures ",failures)
	quit(int(failures>0 or samples==0))
