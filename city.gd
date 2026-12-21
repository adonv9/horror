extends RefCounted

# Separate batches keep the riverside district out of the square's draw calls.
static func skyline(town: Node3D, centre: Vector3, radius: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var towers := []
	var fittings := []
	for side in 4:
		var b := Basis(Vector3.UP,side*PI*.5)
		for i in range(-3,4):
			var floors := rng.randi_range(6,17)
			var h := floors*3.05
			var w := rng.randf_range(11.,17.8)
			var d := rng.randf_range(10.,15.)
			var foot := centre+b*Vector3(i*19.,0,radius+rng.randf_range(0.,13.))
			var roof := foot+Vector3.UP*h
			towers.append(Transform3D(b.scaled_local(Vector3(w,h,d)),foot+Vector3.UP*h*.5))
			fittings.append(Transform3D(b.scaled_local(Vector3(w+.35,.46,d+.35)),roof+Vector3.UP*.23))
			var lift := roof+b*Vector3(w*.18,1.71,0)
			fittings.append(Transform3D(b.scaled_local(Vector3(5,2.5,4)),lift))
			if floors>=13:
				fittings.append(Transform3D(Basis.from_scale(Vector3(.17,6,.17)),lift+Vector3.UP*4.25))
				for j in 3:
					fittings.append(Transform3D(b.scaled_local(Vector3(2.4-j*.48,.09,.09)),lift+Vector3.UP*(4.7+j*.8)))
	var facade := ShaderMaterial.new()
	facade.shader = preload("res://city.gdshader")
	var cube := BoxMesh.new()
	town.pour(cube,facade,towers)
	town.pour(cube,town.material(Color("#131a1c")),fittings)


# Details are batched by finish, separately for each side of the river.
var metal := []
var painted := []
var timber := []
var cloth := []
var chalk := []

func frontage(town: Node3D, item: MeshInstance3D, kind: String, depth: float) -> void:
	if kind in ["Church","Mini_Mart"]: return
	var face := item.transform.orthonormalized()
	face.origin.y=0.
	face.origin-=face.basis.z*depth
	var b := face.basis
	var half := item.mesh.get_aabb().size.x*item.scale.x*.5
	var seed_value := absi(roundi(face.origin.x*3.+face.origin.z*7.))
	var sign_x := 1. if seed_value%2 else -1.
	var edge := sign_x*(half-.77)
	var height := 6.25 if kind in ["1","2","4","5","7"] else 9.35
	# Clamped downpipes, patched at the foot.
	part(metal,face,Vector3(edge,height*.5,.096),Vector3(.105,height,.11))
	part(painted,face,Vector3(edge,.51,.096),Vector3(.14,1.02,.15))
	for i in 4:
		part(metal,face,Vector3(edge,.42+i*(height-.55)/3.,.094),Vector3(.21,.086,.2))
	if kind in ["1","4","6"]: return
	var x := 1.55*item.scale.x if kind in ["8","Hotel"] else .14*item.scale.x
	var hospital := item.position.z < -249.
	if hospital and abs(item.position.x)<1.: return
	if hospital or kind=="5" or seed_value%3==1:
		# Sloping shop canopy with a scalloped, torn edge.
		for k in range(-5,6):
			var surface := cloth if k%2 else painted
			var width := .39
			var drop := .14 if k!=(seed_value%9-4) else .045
			part(surface,face,Vector3(x+k*width,2.89,.59),Vector3(width,.068,1.24),.32)
			part(surface,face,Vector3(x+k*width,2.69-drop*.5,1.17),Vector3(width,drop,.055))
		for side in [-1,1]:
			part(metal,face,Vector3(x+side*1.98,2.47,.56),Vector3(.04,.04,1.24),-.39)
		var title := "NIGHT PHARMACY" if kind=="5" else "ROOMS"
		if hospital: title="RADIOLOGY" if item.position.x<0 else "OUTPATIENTS"
		elif kind!="Hotel": title="MILLINER" if seed_value%2 else "LAUNDRY"
		town.enamel(town.outside,title,face*Vector3(x,3.35,.032),b.get_euler().y,Vector2(3.66,.44),Color("#bdb392"))
	else:
		# Unlit transom, address plaque, letter boxes and evacuation notice.
		part(timber,face,Vector3(x,2.36,.083),Vector3(1.72,.15,.22))
		var post := x-1.04
		town.enamel(town.outside,str(10+seed_value%88),face*Vector3(post,1.81,.025),b.get_euler().y,Vector2(.33,.21),Color("#d0cfc4"))
		for k in 3:
			part(painted,face,Vector3(post,1.02+k*.21,.086),Vector3(.41,.19,.175))
			part(metal,face,Vector3(post,1.05+k*.21,.182),Vector3(.32,.036,.023))
		part(chalk,face,Vector3(x+.97,1.57,.013),Vector3(.37,.54,.022))
		for k in 8:
			part(metal,face,Vector3(x+.97,1.77-k*.052,.026),Vector3(.29 if k%3 else .22,.033 if k==0 else .012,.006))

func part(batch: Array, f: Transform3D, p: Vector3, size: Vector3, pitch:=0.) -> void:
	batch.append(Transform3D((f.basis*Basis(Vector3.RIGHT,pitch)).scaled_local(size),f*p))

func finish(town: Node3D) -> void:
	var cube := BoxMesh.new()
	for layer in [[metal,"rusty_metal_04","#625954"],[painted,"green_metal_rust","#385354"],[timber,"dark_wooden_planks","#785643"],[cloth,"white_plaster_02","#aa9471"],[chalk,"white_plaster_02","#c9b899"]]:
		if layer[0]: town.pour(cube,town.scanned(layer[1],Color(layer[2]),1.2),layer[0])
		layer[0].clear()
