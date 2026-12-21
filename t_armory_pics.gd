extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var station=preload("res://town.gd").new()
	root.add_child(station)
	station.set_process(false)
	var cam=Camera3D.new()
	root.add_child(cam)
	var light=SpotLight3D.new()
	cam.add_child(light)
	light.spot_range=15
	light.spot_angle=36
	light.light_energy=2.2
	var y=station.yard
	var p=y.wing.position
	for i in 4:
		y.crowd[i].position=y.wing.vent+Vector3((i-1.5)*.49,0,.88+(i%2)*.48)
		y.time=2.3
		y.impact_time=1.
		if i==1:
			y.climber = i
			y.climb_after_player(y.crowd[i],4.15)
		else:
			y.reach_up(y.crowd[i],i)
	for spec in [["tunnel",Vector3(12,2.48,-36.8),Vector3(12,2.48,-43)],["door",Vector3(0,1.56,-30),Vector3(2,1.42,-30)],["unit",Vector3(.34,1.56,-10),Vector3(-1,1.15,-10)],["entry",Vector3(0,1.58,1.45),Vector3(-1,1.4,-7)],["lockers",Vector3(.8,1.58,-18),Vector3(-11,1.45,-18)],["evidence",Vector3(5,1.58,-26),Vector3(12,1.4,-26)],["vent",Vector3(9,1.58,-34),Vector3(12,1.7,-36)],["reach",Vector3(12,2.48,-36.1),Vector3(12,1.48,-35)]]:
		if spec[0]=="vent":
			for girl in y.crowd: girl.hide()
		if spec[0]=="reach":
			for girl in y.crowd: girl.show()
		cam.look_at_from_position(p+spec[1],p+spec[2])
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		frame.resize(880,495,Image.INTERPOLATE_LANCZOS)
		frame.save_jpg(ProjectSettings.globalize_path("res://../Development Archive/Screenshots/arm-"+spec[0]+".jpg"),.9)
		print("PIC ",spec[0])
	quit()
