extends SceneTree
var failures := 0
func check(label, passed):
	if not passed: failures+=1
	print("OK " if passed else "FAIL ",label)
func wait_frames(n):
	for i in n: await physics_frame
func _initialize():
	change_scene_to_file("res://main.tscn")
	await wait_frames(3)
	var g=current_scene
	g.finish_intro()
	var p=g.player
	p.set_physics_process(false)
	var kit=p.loadout
	p.position=g.station.at(g.station.PISTOL_CELL)
	await wait_frames(3)
	var slot=kit.PISTOL
	var target=g.station.pistol_pickup
	p.camera.look_at(target.global_position)
	await wait_frames(2)
	check("aim "+str(slot),g.pistol_target()==slot)
	check("take "+str(slot),g.interact() and not target.visible)
	await wait_frames(30)
	check("equip",kit.selected==slot and kit.pistol.visible and kit.rounds==6)
	var gun=kit.pistol
	gun.sights=1.
	gun.play_clip(2)
	var height=.054
	var front=gun.last_frame*Vector3(0,height,.09)
	var rear=gun.last_frame*Vector3(0,height,-.07)
	check("iron sights aligned",front.normalized().distance_to(rear.normalized())<.001)
	var old_fov=p.camera.fov
	for zoom in [77.,65.,54.]:
		p.camera.fov=zoom
		var lens=77.
		var ray=p.camera.global_basis.inverse()*gun.aim_direction(p.camera)
		var sight_y=front.y/(-front.z*tan(deg_to_rad(lens)*.5))
		var shot_y=ray.y/(-ray.z*tan(deg_to_rad(zoom)*.5))
		check("shot aligned at "+str(zoom),abs(ray.x)<.001 and abs(sight_y-shot_y)<.001)
		if zoom==54.:
			check("full zoom sight height",abs(sight_y+.069)<.001)
	p.camera.fov=old_fov
	gun.sights=0.
	gun.play_clip(2)
	check("fire",kit.attack()==3 and kit.rounds==5 and kit.pistol.which==4)
	await wait_frames(32)
	kit.cycle(1)
	await wait_frames(35)
	check("knife only alternative",kit.selected==kit.KNIFE and not kit.owns(3))
	kit.cycle(1)
	await wait_frames(35)
	check("Cransh retained",kit.selected==kit.PISTOL and kit.rounds==5 and kit.pistol.visible)
	kit.reserve=9
	kit.reload()
	check("quick",kit.pistol.which==1)
	await wait_frames(165)
	check("magazine",kit.rounds==6 and kit.reserve==8)
	kit.rounds=0
	kit.reload()
	check("full",kit.pistol.which==0)
	await wait_frames(180)
	check("refilled",kit.rounds==6 and kit.reserve==2)
	kit.check_mag()
	await wait_frames(100)
	check("inspect",not kit.inspecting_mag and kit.rounds==6 and kit.reserve==2)
	g.enter_town()
	var checkpoint=root.get_meta("checkpoint")
	check("checkpoint",checkpoint.pistol and checkpoint.rounds==6 and not checkpoint.has("cransh") and checkpoint.reserve==2)
	print("FAILED ",failures)
	quit(failures)
