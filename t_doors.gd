extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await physics_frame
	g.finish_intro()
	g.enter_town({"pistol":true,"rounds":6,"reserve":6,"spares":2,"battery":100.,"medkits":0})
	await physics_frame
	var c=g.station.crossing
	g.player.set_physics_process(false)
	var failures=0
	var tested=0
	for district in 2:
		if district:
			g.station.step=g.station.LEAVING
			c.cross(g)
			await physics_frame
			for side in [-1,1]:
				var lane=Transform3D(Basis.IDENTITY,c.QUAY+Vector3(side*10,-.018,-38.94))
				if g.player.test_move(lane,Vector3(side*26,0,0)):
					print("BLOCK service lane ",side)
					failures+=1
		for item in c.get_children():
			if not item.has_meta("building") or (item.position.z<0)!=(district==1): continue
			var kind=item.get_meta("building")
			var x=1.55 if kind in ["8","Hotel"] else (2.1 if kind=="Church" else .15)
			var dir=item.basis.z
			var start=item.position+item.basis.x*x+dir*.65
			start.y=-.018
			var hit=KinematicCollision3D.new()
			var move=-dir*3.85
			var blocked=g.player.test_move(Transform3D(Basis.IDENTITY,start),move,hit)
			if not blocked:
				blocked=g.player.test_move(Transform3D(Basis.IDENTITY,start+move),-move,hit)
			tested+=1
			if blocked:
				print("BLOCK ",kind," ",start," ",hit.get_travel()," ",hit.get_position()," ",hit.get_collider())
				failures+=1
	print("DOORS ",tested," failed ",failures)
	quit(1 if failures or tested!=29 else 0)
