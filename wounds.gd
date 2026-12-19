extends Control

var hurt := 0.0
# Seconds of complete darkness left.
var dark := 0.0
var hp := 5
var pulse := AudioStreamPlayer.new()
var wait := 0.0
var stains: Array[Vector3] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	pulse.stream = preload("res://assets/pulse.wav")
	pulse.volume_db = -14
	add_child(pulse)
	var rng := RandomNumberGenerator.new()
	rng.seed = 217
	for i in 140:
		var x := pow(rng.randf(), 3.0) * 0.17
		stains.append(Vector3(x if i%2 else 1-x, rng.randf(), rng.randf_range(0.001,0.015)))

func tick(delta: float) -> void:
	hurt = maxf(0, hurt-delta*1.35)
	wait -= delta
	dark = maxf(0, dark - delta)
	if hp <= 2 and wait <= 0:
		pulse.play()
		wait = 0.72 if hp == 1 else 0.98
	queue_redraw()

func _draw() -> void:
	if dark > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var blood := maxf(hurt, 0.24 if hp <= 2 else 0.0)
	if blood > 0:
		for i in 48:
			var width := size.y*0.004
			draw_rect(Rect2(Vector2.ZERO,size).grow(-width*i),Color(0.37,0.005,0.01,blood*0.81*pow(1-i/48.0,3)),false,width+1)
		for p in stains:
			draw_circle(Vector2(p.x,p.y)*size,p.z*size.y,Color(0.23,0,0,blood*0.57))
	if hp < 5:
		for i in 5:
			draw_rect(Rect2(28+i*15,size.y-36,11,4), Color("#e0a996") if i<hp else Color("#452322"))
