extends Control

var game: Node3D
var font := preload("res://assets/plex.ttf")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	queue_redraw()


func bar(at: Vector2, height: float, fill: float, dark: Color, bright: Color) -> void:
	draw_rect(Rect2(at, Vector2(17, height)), Color("#050708dd"))
	var extent := (height - 6) * clampf(fill, 0, 1)
	for step in range(0, floori(extent), 2):
		var fraction := float(step) / maxf(height - 6, 1)
		var rough := sin(step * 2.71 + at.x) * .75
		var shade := dark.lerp(bright, fraction)
		draw_rect(Rect2(at + Vector2(3 + rough, height - 3 - step), Vector2(11 - absf(rough), 2)), shade)
		if step % 11 == 0:
			draw_rect(Rect2(at + Vector2(4 + posmod(step * 3, 7), height - 3 - step), Vector2(2, 1)), Color("#16100f"))
	draw_rect(Rect2(at, Vector2(17, height)), Color("#9da9a9"), false, 1.0)


func _draw() -> void:
	if not game or game.mode != "play":
		return
	var view := size
	var bottom := view.y - 32.0
	bar(Vector2(40, bottom - 100), 100, clampf(float(game.health) / game.FULL_HEALTH, 0, 1), Color("#5a171a"), Color("#db6a60"))
	bar(Vector2(70, bottom - 100), 100, game.player.stamina, Color("#344653"), Color("#c4d2d3"))
	draw_string(font, Vector2(39, bottom + 19), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("#df6962"))
	draw_string(font, Vector2(70, bottom + 19), "↟", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("#c5d3d5"))
	var kit = game.player.loadout
	if not kit.holding_pistol() or kit.swapping:
		return
	if kit.aim == 0. and kit.pistol.sights == 0.:
		var center := view * .5
		var ink := Color("#d9e3debb")
		for offset in [Vector2(-9, 0), Vector2(5, 0)]:
			draw_rect(Rect2(center + offset, Vector2(4, 1)), ink)
		for offset in [Vector2(0, -9), Vector2(0, 5)]:
			draw_rect(Rect2(center + offset, Vector2(1, 4)), ink)
	var icon := Vector2(view.x - 83, bottom - 56)
	draw_rect(Rect2(icon, Vector2(27, 24)), Color("#342d27"))
	draw_rect(Rect2(icon + Vector2(3, 3), Vector2(21, 17)), Color("#7f7060"))
	draw_rect(Rect2(icon, Vector2(27, 24)), Color("#aeb4ac"), false, 1.0)
	for slot in 3:
		draw_rect(Rect2(icon + Vector2(6 + slot * 6, 6), Vector2(3, 11)), Color("#bba46d"))
	draw_string(font, Vector2(view.x-100,bottom-64),"Talon" if kit.selected==kit.PISTOL else "Cransh",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	var ammo := "%02d / %02d" % [kit.rounds, kit.reserve]
	draw_string(font, Vector2(view.x - 100, bottom - 8), ammo, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#d9dfd9"))
	if kit.inspecting_mag and kit.pistol.elapsed>=.35 and kit.pistol.elapsed<.99:
		draw_string(font, Vector2(view.x - 130, bottom - 150), "MAGAZINE OUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#aebcbc"))
		var top := Vector2(view.x - 85, bottom - 140)
		draw_rect(Rect2(top, Vector2(32, 83)), Color("#11191c"))
		draw_rect(Rect2(top, Vector2(32, 83)), Color("#9ba7a6"), false, 1.0)
		for round_index in mini(kit.rounds, kit.MAGAZINE_SIZE):
			draw_rect(Rect2(top + Vector2(7, 9 + round_index * 11), Vector2(18, 5)), Color("#bba46d"))
