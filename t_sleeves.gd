extends SceneTree

# Check both sleeves at 60 Hz in every F1 pose. Margin includes cuff radius.
func _initialize() -> void:
	var lab := preload("res://pistol_gallery.gd").new()
	root.add_child(lab)
	var gear := Node3D.new()
	root.add_child(gear)
	await process_frame
	var failures := 0
	var samples := 0
	for k in 2:
		lab.start(k,gear)
		for p in lab.POSES.size():
			lab.pose = p
			for i in range(1+ceili(lab.length*60)):
				lab.elapsed = minf(i/60.,lab.length)
				lab.player.seek(lab.elapsed,true)
				lab.align_hands()
				for h in lab.arms:
					var sk := h.arm.skeleton
					var t := sk.global_transform*sk.get_bone_global_pose(h.arm.forearm)
					var tip := t*Vector3(0,0,.49)
					if not t.is_finite() or tip.y+maxf(-tip.z*1.1,0.)+.13>0:
						failures += 1
					if -t.origin.z<.06 and t.origin.y+.1>-.06:
						failures += 1
					samples += 1
		lab.finish()
	print("Sleeve samples ",samples," failures ",failures)
	quit(int(failures>0))
