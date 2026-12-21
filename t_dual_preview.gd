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
	ok("Talon on stool",current_scene.station.pistol_pickup.get_child(0).name=="Talon")
	ok("Talon inventory",current_scene.player.pocket.pistol.get_child(0).name=="Talon")
	await press("Animation Room")
	await press("Pistol tests  >")
	var l=current_scene.player.loadout
	await press("Cransh reload")
	for i in 45: await physics_frame
	ok("Cransh preview", l.selected==l.CRANSH and l.reload_time>0 and l.cransh.visible and not l.talon.visible)
	for i in 170: await physics_frame
	ok("loaded",l.cransh_rounds==6 and l.talon_rounds==6)
	await press("Play reload")
	for i in 40: await physics_frame
	ok("repeat preview",l.selected==l.CRANSH and l.reload_time>0)
	await press("Talon reload")
	for i in 55: await physics_frame
	ok("Talon preview",l.selected==l.PISTOL and l.reload_time>0 and l.talon.visible and not l.cransh.visible)
	unload_current_scene()
	await process_frame
	print("FAILED ",bad)
	quit(bad)
