extends SceneTree
# Talon carries the magazine as a rigid child of the gun, in centimetres.
func _initialize() -> void:
	var lab := preload("res://pistol_gallery.gd").new()
	root.add_child(lab)
	await process_frame
	var failures := 0
	var samples := 0
	for clip in 3:
		for pose in 4:
			lab.pose = pose
			if clip == 2: lab.inspect()
			else: lab.play_clip(clip)
			var seated := lab.magazine.transform
			var last := INF
			for i in range(1,ceili(lab.length*120)+1):
				lab.tick(1./120.)
				var t := lab.elapsed
				var offset := lab.magazine.position-seated.origin
				var depth := offset.length()
				if absf(t-1.02)<.004 and depth<8.: failures+=1
				if t<1.02: continue
				if depth>last+.03 or absf(offset.x)>.6: failures+=1
				if t>=1.31 and (depth>.01 or lab.magazine.basis.y.distance_to(seated.basis.y)>.001): failures+=1
				last=depth
				samples+=1
	print("Talon insertion samples ",samples," failures ",failures)
	quit(int(failures>0 or samples==0))
