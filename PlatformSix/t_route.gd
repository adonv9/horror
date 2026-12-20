extends SceneTree
var g
var failures=0
func _initialize():run()
func walk(points):
 for q in points:
  var target=Vector3(q[0],1.58,q[1])
  while g.eye.distance_to(target)>.001:
   g.eye=g.eye.move_toward(target,.05)
   if not g.valid(g.eye):
    print("Blocked ",g.phase,g.eye," toward ",target)
    failures+=1
    g.eye=target
    break
func press():
 g._physics_process(.4)
 print(g.phase," ",g.action)
 if g.action.is_empty():failures+=1
 else:g.use()
func run():
 g=load("res://main.tscn").instantiate()
 root.add_child(g)
 await process_frame
 g.set_physics_process(false)
 g.life=0
 walk([[1.1,11.67]])
 press()
 g.voice.stop()
 g._physics_process(.01)
 walk([[2.16,11.65],[2.16,-1],[1.4,-3],[1.4,-32.2]])
 press()
 press()
 g._physics_process(3)
 walk([[1.4,-18.75],[4,-18.75],[4,-33.95]])
 press()
 g.timer=2
 press()
 g._physics_process(15)
 walk([[4,-18.75]])
 press()
 g._physics_process(.05)
 walk([[-1.9,-18.75],[-1.9,-25],[-3.85,-25]])
 press()
 press()
 g.timer=2
 press()
 print("END ",g.phase," failures ",failures)
 quit(failures)
