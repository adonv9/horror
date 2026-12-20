extends Node3D
var cam=Camera3D.new()
var parts={}
var blockers=[]
var lines=[]
var sound={}
var voice=AudioStreamPlayer.new()
var ring=AudioStreamPlayer.new()
var caption:Label
var tip:Label
var goal:Label
var hud:Label
var eye=Vector3(0,1.58,14.4)
var yaw=0.0
var pitch=0.0
var phase=0
var end_time=0.0
var step=0.0
var elapsed=0.0
var guard:Node3D
var dolls=Node3D.new()
var life=5
var bullets=7
var cooldown=0.0
var timer=0.0
var action=""
var knocks=0
var latch=Node3D.new()
var chasing=false
var lamp=SpotLight3D.new()
var door:Node3D
var amb=AudioStreamPlayer.new()
var film=ShaderMaterial.new()
var optics=CameraAttributesPractical.new()
var previous=Vector2.ZERO
var blur=true
var gain=1.0
var name_tag="A. REED"
func ui(y,size):
 var l=Label.new()
 add_child(l)
 l.position=Vector2(0,y)
 l.size=Vector2(1280,48)
 l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("eae5d5"))
 l.add_theme_constant_override("outline_size",6)
 return l
func play(key,db=-9.0,spd=1.0):
 var s=AudioStreamPlayer.new()
 add_child(s)
 s.stream=sound[key]
 s.volume_db=db
 s.pitch_scale=spd
 s.finished.connect(s.queue_free)
 s.play()
func figure(file,h):
 var o=load("res://"+file).instantiate()
 add_child(o)
 var bounds=AABB()
 for m in o.find_children("*","MeshInstance3D",true,false):
  bounds=bounds.merge(m.global_transform*m.get_aabb())
 var a=o.find_child("AnimationPlayer",true,false)
 if a:
  print(file,a.get_animation_list(),bounds)
  for k in a.get_animation_list():
   if "walk" in k.to_lower():
    a.get_animation(k).loop_mode=Animation.LOOP_LINEAR
    a.play(k)
    break
 o.scale*=h/max(.1,bounds.size.y)
 var parent=Node3D.new()
 add_child(parent)
 o.reparent(parent)
 o.position.y-=bounds.position.y*h/max(.1,bounds.size.y)
 return parent
func _ready():
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 var map=JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
 lines=JSON.parse_string(FileAccess.get_file_as_string("res://dialogue.json"))
 for key in ["Dispatch","Train","Platform","Terminus","Exit"]:
  var o=load("res://"+key+".glb").instantiate()
  add_child(o)
  parts[key]=o
 for q in map[0]:
  if q[2]-q[5]/2<1.6:
   blockers.append([q[0],Rect2(q[1]-q[4]/2,q[3]-q[6]/2,q[4],q[6]).grow(.215)])
 for q in map[1]:
  var l=OmniLight3D.new()
  parts[q[0]].add_child(l)
  l.position=Vector3(q[1],q[2],q[3])
  l.omni_range=5.1
  l.light_color=Color(q[5],q[6],q[7])
  l.light_energy=q[4]/float({"Dispatch":310,"Platform":440,"Terminus":350,"Train":470}[q[0]])
  if q[0]=="Platform" and q[1]<0:l.light_energy*=.48
  l.shadow_enabled=q[0]=="Dispatch" or (q[0]=="Platform" and q[1]>0)
 parts.Terminus.hide()
 door=parts.Exit
 for n in parts.Terminus.get_children():
  if n.name.begins_with("Grille"):n.reparent(latch_in_scene())
 add_child(cam)
 cam.position=eye
 cam.fov=75
 cam.near=.04
 cam.add_child(lamp)
 lamp.spot_range=14
 lamp.spot_angle=29
 lamp.spot_angle_attenuation=1.5
 lamp.light_energy=1.28
 lamp.shadow_enabled=true
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("030507")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("818da3")
 env.ambient_light_energy=.16
 env.fog_enabled=true
 env.fog_density=.028
 env.fog_light_color=Color("141c22")
 env.adjustment_enabled=true
 env.adjustment_brightness=1.0
 cam.environment=env
 get_viewport().msaa_3d=Viewport.MSAA_2X
 get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
 env.ssao_enabled=true
 env.ssao_radius=.68
 env.ssao_intensity=2.25
 env.ssil_enabled=true
 env.ssil_intensity=.65
 env.ssr_enabled=true
 env.glow_enabled=true
 env.glow_intensity=.44
 env.glow_bloom=.045
 env.glow_hdr_threshold=.9
 env.volumetric_fog_enabled=true
 env.volumetric_fog_density=.021
 env.volumetric_fog_albedo=Color("759095")
 env.volumetric_fog_length=39
 env.volumetric_fog_ambient_inject=.14
 lamp.light_volumetric_fog_energy=.26
 cam.attributes=optics
 optics.dof_blur_amount=.095
 optics.dof_blur_far_transition=3.0
 for y in [2,17,32]:
  var beam=SpotLight3D.new()
  parts.Platform.add_child(beam)
  beam.position=Vector3(.59,3.27,-y)
  beam.rotation_degrees.x=-78
  beam.spot_angle=23
  beam.spot_range=4.5
  beam.light_color=Color("a7dfde")
  beam.light_energy=.33
  beam.light_volumetric_fog_energy=16
  beam.shadow_enabled=true
 for node in parts.Platform.find_children("*","MeshInstance3D",true,false):
  if node.mesh.get_aabb().size.z>35 and node.mesh.get_aabb().size.x>6 and node.position.y<0:
   var paving=ShaderMaterial.new()
   paving.shader=load("res://paving.gdshader")
   paving.set_shader_parameter("bake",load("res://platform_light.png"))
   paving.set_shader_parameter("stone",node.get_active_material(0).albedo_texture)
   node.material_override=paving
   print("LIGHTMAP ",node.name)
 var post=ColorRect.new()
 add_child(post)
 post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 post.mouse_filter=Control.MOUSE_FILTER_IGNORE
 film.shader=load("res://film.gdshader")
 post.material=film
 guard=figure("the-tall-one.glb",2.35)
 guard.position=Vector3(.4,0,-13)
 add_child(dolls)
 var d=figure("demon-doll.scn",1.58)
 d.reparent(dolls)
 for a in d.find_children("*","AnimationPlayer",true,false):a.pause()
 for i in range(72):
  var clone=d if i==0 else Node3D.new()
  if i:
   dolls.add_child(clone)
   var fresh=load("res://demon-doll.scn").instantiate()
   clone.add_child(fresh)
   fresh.transform=d.get_child(0).transform
  clone.position=Vector3(1.86-(i%3)*.89,0,-1.15-floor(i/3.0)*1.45)
  clone.rotation.y=1.57
  for anim in clone.find_children("*","AnimationPlayer",true,false):
   anim.play("walk")
   anim.seek(.07+(i%7)*.09,true)
   anim.pause()
  var model=clone.get_child(0)
  for side in [["joint14","LeftForeArm","joint12",1],["joint14_2","RightForeArm","joint12_2",-1]]:
   aim(model,side[0],side[1],Vector3(.1*side[3],-1,.04))
   aim(model,side[1],side[2],Vector3(-.12*side[3],-.93,.12+.12*(i%3)))
  look(model,(i%7-3)*.07,(i%5)*.064)
 dolls.visibility_changed.connect(pose_crowd)
 dolls.hide()
 for k in ["ring","knock","locker-shut","radio","door","wind","keys","doll-1","hit","unlock","creature-breath","footstep","pistol-shot","player-hurt","equipment-click"]:
  sound[k]=load("res://"+k+(".ogg" if k in ["creature-breath","footstep","pistol-shot","player-hurt","equipment-click"] else ".wav"))
 add_child(voice)
 voice.stream=load("res://call.mp3")
 add_child(ring)
 ring.stream=sound.ring
 ring.finished.connect(func():
  if phase==0:ring.play())
 add_child(amb)
 amb.stream=sound.wind
 amb.volume_db=-27
 amb.finished.connect(amb.play)
 amb.play()
 goal=ui(20,18)
 tip=ui(524,18)
 caption=ui(615,24)
 hud=ui(663,16)
 ui(332,22).text="·"
 dispatch()
func dispatch():
 for n in parts:parts[n].visible=n in ["Train","Dispatch","Platform","Exit"]
 guard.show()
 eye=Vector3(0,1.58,14.4)
 phase=0
 yaw=0
 pitch=0
 timer=0
 ring.play()
 cam.environment.ambient_light_energy=.04
 cam.environment.fog_density=.022

func latch_in_scene():
 if not latch.is_inside_tree():parts.Terminus.add_child(latch)
 return latch
func talk(start,stop):
 end_time=stop
 voice.play(start)
func _input(e):
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  yaw-=e.relative.x*.0024
  pitch=clamp(pitch-e.relative.y*.0024,-1.45,1.45)
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  if e.keycode in [KEY_EQUAL,KEY_MINUS,KEY_0]:
   gain=1.0 if e.keycode==KEY_0 else clampf(gain+(.1 if e.keycode==KEY_EQUAL else -.1),.3,2.)
   film.set_shader_parameter("gain",gain)
   DisplayServer.window_set_title("Last Service   /   Brightness %.1f"%gain)
  if e.keycode==KEY_B:blur=!blur
  if e.keycode==KEY_F6:cam.fov=65 if cam.fov>=90 else cam.fov+5
  if e.keycode==KEY_F:lamp.visible=!lamp.visible
  if e.keycode==KEY_E and action!="":use()
  if e.keycode==KEY_F5:get_tree().reload_current_scene()
 if e is InputEventMouseButton and e.pressed and e.button_index==1:
  if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
  elif phase==2 and bullets>0 and cooldown<=0:
   bullets-=1
   cooldown=.32
   play("pistol-shot")
   var v=guard.position+Vector3.UP*1.35-eye
   if life>0 and (-cam.basis.z).dot(v.normalized())>.975 and clear_path(eye,guard.position):
    life-=1
    play("hit")
    if life==0:guard.hide()
func valid(pos):
 var p=Vector2(pos.x,pos.z)
 if p.x<(-4.37 if phase>=7 else -3.87) or p.x>4.96 or p.y< -35.6 or p.y>15.6:return false
 if phase==6 and p.x<3.04:return false
 if phase>=7 and p.y>-.36:return false
 if phase<2 and p.y<10.36:return false
 if phase<7 and p.y>0 and p.x>3.14:return false
 if p.y<=0 and p.x>2.5 and p.x<3.05 and (door.visible or abs(p.y+18.75)>.49):return false
 for pair in blockers:
  if parts[pair[0]].visible and pair[1].has_point(p):return false
 return true
func clear_path(a,b):
 for i in range(1,21):
  if not valid(a.lerp(b,i/21.0)):return false
 return true
func use():
 action=""
 match phase:
  0:
   ring.stop()
   talk(0,24.48)
   phase=1
   timer=0
  2:
   play("knock")
   knocks+=1
   cooldown=.28
   if knocks==2:
    phase=3
    timer=0
    guard.hide()
  4:
   phase=5
   timer=0
   play("keys")
  5:
   ring.stop()
   phase=6
   timer=0
   talk(24.48,36.68)
   door.show()
   dolls.show()
   play("locker-shut")
  7:
   phase=8
   play("unlock")
  8:
   phase=9
   play("keys")
  9:
   phase=10
   timer=0
   play("door")
  10:
   phase=11
   timer=0
   play("knock")
func near_at(x,y,r):
 return Vector2(eye.x-x,eye.z+y).length()<r
func patrol(dt):
 if life<=0 or phase!=2 or eye.z>0:return
 var v=eye-guard.position
 v.y=0
 if v.length()<6 and clear_path(guard.position,eye):
  if not chasing:play("creature-breath",-9)
  chasing=true
 elif v.length()>8 or not clear_path(guard.position,eye):chasing=false
 var dest=Vector3(.32,0,-12+8*sin(elapsed*.46))
 if chasing:dest=Vector3(eye.x,0,eye.z)
 var next=guard.position.move_toward(dest,dt*(2.45 if chasing else 1.65))
 if valid(next):guard.position=next
 if guard.position.distance_to(dest)>.025:guard.look_at(dest,Vector3.UP,true)
 if v.length()<.79 and chasing:
  play("player-hurt")
  eye=Vector3(2.5,1.58,4)
  guard.position=Vector3(.32,0,-13)
  chasing=false
  bullets=7
  life=5
  knocks=0
func _physics_process(dt):
 var angle=Vector2(yaw,pitch)
 film.set_shader_parameter("motion",(angle-previous)*.065 if blur else Vector2.ZERO)
 previous=angle
 optics.dof_blur_far_enabled=phase in [1,5,11]
 optics.dof_blur_far_distance=2.0 if phase==1 else 2.45
 elapsed+=dt
 timer+=dt
 cooldown-=dt
 step-=dt
 cam.rotation=Vector3(pitch,yaw,0)
 var dir=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).normalized().rotated(Vector3.UP,yaw)
 var run=Input.is_key_pressed(KEY_SHIFT)
 if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and phase not in [1,5,11]:
  var delta=dir*dt*(4.7 if run else 2.45)
  var prev=eye
  for axis in [Vector3.RIGHT,Vector3.BACK]:
   if valid(eye+axis*delta):eye+=axis*delta
  if prev!=eye and step<=0:
   play("footstep",-17,randf_range(.86,1.07))
   step=.29 if run else .49
 patrol(dt)
 cam.position=eye
 if phase==11:cam.position.y=lerp(1.58,.71,min(timer,1.0))
 action=""
 caption.text=""
 hud.text=""
 if voice.playing:
  var t=voice.get_playback_position()
  if t>=end_time:voice.stop()
  else:
   for q in lines:
    if t>=q[0]:caption.text=q[1]+"   "+q[2]
 match phase:
  0:
   goal.text="03     THE LAST PASSENGER    /    Answer the phone"
   if near_at(1.18,-10.42,1.64):action="Pick up"
  1:
   goal.text=""
   if timer>=11.63 and timer-dt<11.63:play("knock",-6,.68)
   if not voice.playing:phase=2
  2:
   goal.text="Staff passage   /   Find carriage 03 on Platform 6"
   if eye.z<0:
    goal.text="Knock twice on the last carriage window"
    hud.text="PISTOL    %02d    /    LMB"%bullets
   if near_at(2.6,32.2,2.1) and cooldown<=0:action="Knock again" if knocks else "Knock on glass"
  3:
   goal.text="Listen"
   for t in [1.12,1.56]:
    if timer>=t and timer-dt<t:play("knock",-10,.86)
   if timer>2.42:
    door.hide()
    play("door")
    phase=4
  4:
   goal.text="Board through the middle carriage   /   02" if eye.x<2.77 else "Find Liv in carriage 03"
   if eye.x>3 and near_at(4,34.4,1.67):action="Read the ticket"
  5:
   goal.text="LAST SERVICE     /     00:17     /     "+name_tag
   caption.text="YOU   That's my name."
   if timer>1.6:
    if not ring.playing:ring.play()
    if eye.x>3 and near_at(4.37,35.24,3.1):action="Answer the phone"
  6:
   ring.stop()
   goal.text="Look out the left window"
   if timer>9:
    parts.Platform.position.z+=dt*min(11,(timer-9)*2)
    dolls.position.z=parts.Platform.position.z
    cam.position.y+=.018*sin(timer*25)
    amb.volume_db=-12
   if timer>14:
    parts.Platform.hide()
    parts.Dispatch.hide()
    dolls.hide()
    parts.Terminus.show()
    amb.volume_db=-26
    phase=7
    talk(36.68,43)
    play("locker-shut")
  7:
   goal.text="04     OUT OF SERVICE    /    Release the door in carriage 02"
   if near_at(2.78,18.75,1.63):action="Pull emergency release"
  8:
   door.hide()
   goal.text="Follow the red light"
   if near_at(-4.4,25,1.72):action="Check the grille"
  9:
   goal.text="Slide the lower bolt free"
   if near_at(-4.4,25,1.72):action="Lift the grille"
  10:
   latch.position.y=min(timer*1.14,1.31)
   goal.text="Get down and listen"
   if timer>1.2 and near_at(-4.4,25,1.72):action="Kneel and knock"
  11:
   for t in [1.6,2.02]:
    if timer>=t and timer-dt<t:play("knock",-6,.75)
   goal.text="Two knocks from below.    /    End of preview    ·    F5 to replay" if timer>2.6 else ""
 tip.text="E    "+action if action else ""
 if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:tip.text="Click to resume    /    F5 restart    /    Alt + F4 close"

static func skeleton(model: Node3D) -> Skeleton3D:
 if not model.has_meta("rig"):
  model.set_meta("rig", model.find_child("*Skeleton*", true, false))
 return model.get_meta("rig")


# The skeleton's place within the model, whatever sits between them.
static func inside(model: Node3D) -> Transform3D:
 var place := Transform3D.IDENTITY
 var node: Node = skeleton(model)
 while node != model:
  place = (node as Node3D).transform * place
  node = node.get_parent()
 return place


# Point one bone at its child along a direction in the model's own frame.
static func aim(model: Node3D, bone: String, child: String, direction: Vector3) -> void:
 var rig := skeleton(model)
 var id := rig.find_bone(bone)
 var spot := rig.get_bone_global_pose(id)
 var now := (rig.get_bone_global_pose(rig.find_bone(child)).origin - spot.origin).normalized()
 var wanted := (inside(model).basis.orthonormalized().inverse() * direction).normalized()
 spot.basis = Basis(Quaternion(now, wanted)) * spot.basis
 rig.set_bone_global_pose(id, spot)


static func look(model: Node3D, yaw: float, pitch: float) -> void:
 var rig := skeleton(model)
 var neck := rig.find_bone("Neck")
 if not model.has_meta("neck"):
  model.set_meta("neck", rig.get_bone_global_pose(neck))
 var spot: Transform3D = model.get_meta("neck")
 var frame := inside(model).basis.orthonormalized()
 spot.basis = frame.inverse() * Basis.from_euler(Vector3(pitch, yaw, 0)) * frame * spot.basis
 rig.set_bone_global_pose(neck, spot)
 model.set_meta("gaze", Vector2(yaw, pitch))


func pose_crowd():
 if not dolls.visible:return
 for clone in dolls.get_children():
  var model=clone.get_child(0)
  for anim in model.find_children("*","AnimationPlayer",true,false):
   anim.play("walk")
   anim.advance(.12+.08*(clone.get_index()%6))
   anim.speed_scale=0.0
  for mesh in model.find_children("*","MeshInstance3D",true,false):
   mesh.skeleton=mesh.get_path_to(skeleton(model))
   mesh.extra_cull_margin=2.
