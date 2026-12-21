extends SceneTree
# Check the authored elbow-to-wrist segments through both reloads.
func _initialize() -> void:
	var lab := preload("res://pistol_gallery.gd").new()
	root.add_child(lab)
	await process_frame
	var failures := 0
	var samples := 0
	for k in 2:
		for p in lab.POSES.size():
			lab.pose = p
			lab.play_clip(k)
			var sk := lab.actor.get_node("Armature/Skeleton3D") as Skeleton3D
			for i in range(1+ceili(lab.length*60)):
				lab.tick(1./60.)
				for side in ["L","R"]:
					var elbow := sk.global_transform*sk.get_bone_global_pose(sk.find_bone(side+"_elbow"))
					var wrist := sk.global_transform*sk.get_bone_global_pose(sk.find_bone(side+"_wrist"))
					var reach := elbow.origin.distance_to(wrist.origin)
					if not wrist.is_finite() or not elbow.is_finite() or reach<.15 or reach>.55 or wrist.origin.z>-.04:
						failures += 1
					samples += 1
	# In ADS the shoulder must stay below the camera, without moving the wrist.
	lab.pose = 2
	lab.play_clip(2)
	var rig := lab.sleeves
	var wrist_id := rig.find_bone("R_wrist")
	var idle := rig.get_bone_global_pose(wrist_id)
	for cycle in 3:
		lab.sights = 1.
		lab.align_hands()
		var shoulder := rig.global_transform*rig.get_bone_global_pose(lab.shoulder)
		if shoulder.origin.y>-.1 or not rig.get_bone_global_pose(wrist_id).is_equal_approx(idle):
			failures += 1
		lab.sights = 0.
		lab.align_hands()
		samples += 1
	print("Sleeve samples ",samples," failures ",failures)
	quit(int(failures>0))
