extends SceneTree
# Presses every button in the F1 menu with real key and mouse events.
var bad:=0
func _initialize(): run()
func tools(): 
	for c in current_scene.get_children():
		if c is CanvasLayer and c.has_method("jump"): return c
func key(k):
	for on in [true,false]:
		var e=InputEventKey.new(); e.physical_keycode=k; e.keycode=k; e.pressed=on; Input.parse_input_event(e); await process_frame
func ok(n,v):
	if not v: bad+=1
	print("OK   " if v else "FAIL ",n)
func press(words):
	if not tools().back.visible: await key(KEY_F1)
	await process_frame; await process_frame
	var b=tools().find_child(words.validate_node_name(),true,false); var at=root.get_final_transform()*b.get_global_rect().get_center()
	for on in [true,false]:
		var e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=on; e.position=at; e.global_position=at; Input.parse_input_event(e); await process_frame
	for i in 12: await physics_frame
func run():
	change_scene_to_file("res://main.tscn"); await process_frame; await process_frame; await physics_frame
	await key(KEY_F1); ok("F1 opens during the intro",tools().back.visible); ok("fits the window",tools().back.get_child(0).get_rect().end.y<root.get_visible_rect().size.y)
	await key(KEY_F1); ok("F1 closes",not tools().back.visible)
	ok("Cransh on stool",current_scene.station.pistol_pickup.get_child(0).name=="Cransh")
	ok("Cransh inventory",current_scene.player.pocket.pistol.get_child(0).name=="Cransh")
	await press("Animation Room")
	await press("Pistol tests  >")
	var l=current_scene.player.loadout
	for a in 3:
		for b in 3:
			await press(["Auto","Full","Quick"][a])
			await press(["1   Short","2   Sharp","3   Deep"][b])
			await press("Play reload")
			for i in 145:
				await physics_frame
				if l.reload_time>0 and l.reload_time/l.duration<.48:
					break
			ok("choices",l.pistol.which==(1 if a==2 else 0) and l.pistol.sound_set==b and l.reload_time>0)
			ok("mag visible",l.pistol.actor.is_visible_in_tree() and l.pistol.mag_id>=0)
			for i in 90:
				await physics_frame
				if l.reload_time<=0:break
			ok("ammo",l.rounds==6 and l.reserve==54)
			ok("cues",l.pistol.fired==(3 if a==2 else 4) and l.pistol.sources.size()==11)
			await key(KEY_F1)
	await press("Camera shake")
	await press("Play reload")
	for i in 16:await physics_frame
	ok("shake disabled",not l.shake_enabled and l.pulse==Vector2.ZERO)
	await key(KEY_1)
	ok("cancel",l.reload_time==0 and l.rounds==0)
	for i in 24:await physics_frame
	ok("holstered",not l.pistol.visible)
	await key(KEY_2)
	for i in 60:await physics_frame
	l.rounds=2
	l.reserve=1
	var hold=InputEventKey.new()
	hold.physical_keycode=KEY_R
	hold.keycode=KEY_R
	hold.pressed=true
	Input.parse_input_event(hold)
	for i in 85:await physics_frame
	ok("hold R inspects",l.inspecting_mag and l.hold_mag and is_equal_approx(l.pistol.elapsed,l.pistol.CHECK_TIME))
	hold=hold.duplicate()
	hold.pressed=false
	Input.parse_input_event(hold)
	for i in 145:await physics_frame
	ok("inspection preserves ammo",not l.inspecting_mag and l.rounds==2 and l.reserve==1)
	await key(KEY_R)
	for i in 145:await physics_frame
	ok("partial refill",l.rounds==3 and l.reserve==0)
	ok("shot",l.attack()==3 and l.rounds==2 and l.pistol.fx.flame.visible and l.pistol.sources[10].playing)
	for i in 45:await physics_frame
	ok("flash ends",not l.pistol.fx.flame.visible)
	l.pistol.sights=1.
	l.pistol.play_clip(2)
	var front=l.pistol.last_frame*Vector3(0,.054,.09)
	var rear=l.pistol.last_frame*Vector3(0,.054,-.07)
	var camera=current_scene.player.camera
	var ray=camera.global_basis.inverse()*l.pistol.aim_direction(camera)
	var y=front.y/(-front.z*tan(deg_to_rad(77.)*.5))
	ok("sight",abs(front.x)<.001 and front.normalized().distance_to(rear.normalized())<.001 and abs(y+.069)<.001)
	ok("ray matches sight",abs(ray.y/(-ray.z*tan(deg_to_rad(camera.fov)*.5))-y)<.001)
	l.rounds=0
	ok("dry click",l.attack()==0 and l.pistol.sources[5].playing and not l.pistol.fx.flame.visible)
	for i in 12:await physics_frame
	unload_current_scene()
	await process_frame
	print("FAILED ",bad)
	quit(bad)
