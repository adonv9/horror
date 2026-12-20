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
	game.finish_intro()
	p.set_physics_process(false)
	assert(kit.selected==kit.KNIFE and kit.knife.visible)
	kit.cycle(1)
	key(game,KEY_3)
	assert(kit.pending==kit.KNIFE and not kit.swapping)
	p.battery=12
	p.spares=2
	p.torch_on=true
	key(game,KEY_F)
	p.update_light(.1)
	assert(not p.torch.visible and kit.knife.visible)
	key(game,KEY_B)
	assert(p.battery==p.FULL_CHARGE and p.spares==1 and not p.torch_on)
	key(game,KEY_F)
	p.update_light(.1)
	assert(p.torch.visible and p.torch.light_energy>0.)
	kit.collect_pistol()
	for i in 45: await physics_frame
	key(game,KEY_3)
	assert(kit.selected==kit.PISTOL and kit.pistol.visible and not kit.swapping)
	p.battery=0
	p.update_light(.1)
	assert(not p.torch.visible and p.torch.light_energy==0.)
	p.pocket.hovered="battery"
	game.use_item()
	p.update_light(.1)
	assert(p.battery==p.FULL_CHARGE and p.spares==0 and p.torch.visible)
	key(game,KEY_F)
	p.update_light(.1)
	assert(not p.torch.visible and kit.pistol.visible and kit.rounds==6)
	kit.cycle(-1)
	for i in 45:await physics_frame
	assert(kit.selected==kit.KNIFE)
	kit.cycle(1)
	for i in 45:await physics_frame
	assert(kit.selected==kit.PISTOL)
	print("PASS F toggle, B and inventory batteries, two weapon slots")
	quit()

func key(game,k):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=true
	game._unhandled_input(e)
