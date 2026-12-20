extends SceneTree
func _initialize():
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	await physics_frame
	var game=current_scene
	var p=game.player
	p.set_physics_process(false)
	var kit=p.loadout
	p.battery=12
	p.spares=2
	p.torch_on=true
	p.update_light(.1)
	assert(p.torch.visible and p.torch.light_energy>0.)
	game.recharge()
	assert(p.battery==12 and p.spares==2)
	p.battery=0
	p.update_light(.1)
	assert(not p.torch.visible and p.torch.light_energy==0.)
	kit.select(kit.PHONE)
	game.recharge()
	assert(p.spares==2)
	for i in 45: await physics_frame
	assert(p.torch_equipped())
	game.recharge()
	p.update_light(.1)
	assert(p.battery==p.FULL_CHARGE and p.spares==1 and p.torch.visible)
	kit.collect_pistol()
	kit.select(kit.PISTOL)
	for i in 60: await physics_frame
	p.battery=8
	game.recharge()
	assert(kit.selected==kit.PISTOL and p.battery==8 and p.spares==1)
	print("PASS battery gate and beam")
	quit()
