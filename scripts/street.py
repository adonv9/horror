# Last Service - street, built from the project's own free (CC0) scans. Nothing from Cry of Fear is loaded here.
import bpy, sys, os, math, random
import numpy as np
from mathutils import Vector, Matrix
args=sys.argv[sys.argv.index('--')+1:]
A=args[0]; OUT=args[1]; SHOTS=args[2].split(','); RES=float(args[3]); SAMPLES=int(args[4])
random.seed(11)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
S=bpy.context.scene; COL=S.collection

# ---------- surfaces ----------
def add_grime(m, color, tint=(1,1,1), sat=1, val=1, dirt=1.0, wet=0.0):
    """colour -> washed out -> tinted -> rain streaks, blotches and a filthy foot of the wall"""
    nt=m.node_tree; N=nt.nodes; L=nt.links; b=next(n for n in N if n.type=='BSDF_PRINCIPLED')
    hs=N.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=sat; hs.inputs['Value'].default_value=val; L.new(color,hs.inputs['Color'])
    t=N.new('ShaderNodeMixRGB'); t.blend_type='MULTIPLY'; t.inputs[0].default_value=1; t.inputs[2].default_value=(*tint,1); L.new(hs.outputs[0],t.inputs[1])
    geo=N.new('ShaderNodeNewGeometry'); last=t.outputs[0]
    def layer(scale,detail,lo,hi,dark,mask=None):
        nonlocal last
        mp=N.new('ShaderNodeVectorMath'); mp.operation='MULTIPLY'; mp.inputs[1].default_value=scale; L.new(geo.outputs['Position'],mp.inputs[0])
        n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=1; n.inputs['Detail'].default_value=detail; n.inputs['Roughness'].default_value=.68; L.new(mp.outputs[0],n.inputs['Vector'])
        r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=lo; r.inputs[2].default_value=hi; L.new(n.outputs[0],r.inputs[0]); f=r.outputs[0]
        if mask:
            k=N.new('ShaderNodeMath'); k.operation='MULTIPLY'; k.use_clamp=True; L.new(f,k.inputs[0]); L.new(mask,k.inputs[1]); f=k.outputs[0]
        a=N.new('ShaderNodeMath'); a.operation='MULTIPLY'; a.inputs[1].default_value=dirt; a.use_clamp=True; L.new(f,a.inputs[0])
        x=N.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; x.inputs[2].default_value=(*dark,1); L.new(a.outputs[0],x.inputs[0]); L.new(last,x.inputs[1]); last=x.outputs[0]
    sep=N.new('ShaderNodeSeparateXYZ'); L.new(geo.outputs['Position'],sep.inputs[0])
    foot=N.new('ShaderNodeMapRange'); foot.inputs[1].default_value=2.6; foot.inputs[2].default_value=.1; foot.inputs[4].default_value=1.7; L.new(sep.outputs[2],foot.inputs[0])
    layer((.55,.55,.4),6,.42,.66,(.42,.43,.40))
    layer((3.1,3.1,.22),6,.52,.74,(.36,.36,.34))
    layer((1.3,1.3,1.0),8,.22,.62,(.36,.37,.34),foot.outputs[0])
    L.new(last,b.inputs['Base Color'])
    return m

TEX={}
def scan(name, tex, tint=(1,1,1), sat=.8, val=1, dirt=1, rough=None, bump=1, metal=0, puddles=False):
    m=bpy.data.materials.new(name); m.use_nodes=True; N=m.node_tree.nodes; L=m.node_tree.links; b=N['Principled BSDF']; b.inputs['Metallic'].default_value=metal
    def img(f,data=False):
        t=N.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{A}/tex/{tex}/{f}.jpg',check_existing=True)
        if data: t.image.colorspace_settings.name='Non-Color'
        return t
    d=img('Diffuse'); r=img('Rough',True); n=img('nor_gl',True)
    nm=N.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=bump; L.new(n.outputs[0],nm.inputs['Color'])
    add_grime(m,d.outputs[0],tint,sat,val,dirt)
    L.new(r.outputs[0],b.inputs['Roughness']); L.new(nm.outputs[0],b.inputs['Normal'])
    if puddles:
        g=N.new('ShaderNodeNewGeometry'); mp=N.new('ShaderNodeVectorMath'); mp.operation='MULTIPLY'; mp.inputs[1].default_value=(.62,.30,.5); L.new(g.outputs['Position'],mp.inputs[0])
        z=N.new('ShaderNodeTexNoise'); z.inputs['Scale'].default_value=1; z.inputs['Detail'].default_value=5; L.new(mp.outputs[0],z.inputs['Vector'])
        k=N.new('ShaderNodeMapRange'); k.inputs[1].default_value=.50; k.inputs[2].default_value=.60; L.new(z.outputs[0],k.inputs[0])
        q=N.new('ShaderNodeMapRange'); q.inputs[3].default_value=.42; q.inputs[4].default_value=.04; L.new(k.outputs[0],q.inputs[0])
        mi=N.new('ShaderNodeMath'); mi.operation='MULTIPLY'; L.new(r.outputs[0],mi.inputs[0]); L.new(q.outputs[0],mi.inputs[1]); ad=N.new('ShaderNodeMath'); ad.operation='ADD'; ad.inputs[1].default_value=.03; L.new(mi.outputs[0],ad.inputs[0]); L.new(ad.outputs[0],b.inputs['Roughness'])
        st=N.new('ShaderNodeMapRange'); st.inputs[3].default_value=bump; st.inputs[4].default_value=.06; L.new(k.outputs[0],st.inputs[0]); L.new(st.outputs[0],nm.inputs['Strength'])
        c=b.inputs['Base Color'].links[0].from_socket; x=N.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; x.inputs[2].default_value=(.34,.36,.36,1); L.new(k.outputs[0],x.inputs[0]); L.new(c,x.inputs[1]); L.new(x.outputs[0],b.inputs['Base Color'])
    return m
def plain(name,c,rough=.8,emit=0,ec=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=rough
    if emit: b.inputs['Emission Color'].default_value=(*(ec or c),1); b.inputs['Emission Strength'].default_value=emit
    return m
COBBLE=scan('wet cobbles','cobblestone_floor_04',(.62,.64,.66),.35,.8,.7,puddles=True,bump=1.5)
PAVE=scan('old pavement','concrete_pavement',(.75,.78,.78),.5,.9,1,puddles=True)
KERB=scan('kerb stone','granite_tile',(1.5,1.5,1.45),.5,1.2)
STONE=scan('soot black stone','worn_tile_floor',(1.35,1.38,1.36),.45,1.35,.8,bump=1.4)
PLINTH=scan('stained plinth','white_plaster_02',(.60,.63,.60),.5,.8,1.5,bump=1.3)
TRIM=scan('stone trim','white_plaster_02',(.62,.62,.58),.5,.8,1.2)
RUST=scan('rusty iron','rusty_metal_04',(.7,.7,.7),.75,.7,.6)
WOOD=scan('old boards','dark_wooden_planks',(1.5,1.45,1.35),.6,1.2)
SIDE=scan('gable brick','dark_brick_wall',(.8,.8,.8),.5,.8)
DARK=plain('dark room',(.006,.007,.008)); IRON=plain('black iron',(.018,.02,.021),.55)
GLASS=plain('dirty shop glass',(.010,.013,.014),.09)
def curtain(name,c,emit):
    m=plain(name,c,.95); N=m.node_tree.nodes; L=m.node_tree.links; b=N['Principled BSDF']; g=N.new('ShaderNodeNewGeometry')
    w=N.new('ShaderNodeTexNoise'); v=N.new('ShaderNodeVectorMath'); v.operation='MULTIPLY'; v.inputs[1].default_value=(14,14,.5); L.new(g.outputs['Position'],v.inputs[0]); L.new(v.outputs[0],w.inputs['Vector']); w.inputs['Scale'].default_value=1; w.inputs['Detail'].default_value=3
    r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=.35; r.inputs[2].default_value=.65; r.inputs[3].default_value=.25; L.new(w.outputs[0],r.inputs[0])
    x=N.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; x.inputs[1].default_value=(*c,1); L.new(r.outputs[0],x.inputs[2]); L.new(x.outputs[0],b.inputs['Base Color'])
    if emit: L.new(x.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=emit
    return m
NET=curtain('net curtain',(.30,.33,.31),0); LIT=curtain('lit curtain',(.95,.60,.28),1.1); COLD=curtain('tv light',(.35,.55,.62),.5)

# ---------- geometry with real-size texture mapping ----------
def mesh(name,faces,mat,M=Matrix(),tile=2.0):
    vs=[];fs=[]
    for f in faces: fs.append(tuple(range(len(vs),len(vs)+len(f)))); vs+=[M@Vector(p) for p in f]
    me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.update(); uv=me.uv_layers.new()
    for p in me.polygons:
        n=p.normal; a=max(range(3),key=lambda i:abs(n[i]))
        for li in p.loop_indices:
            c=vs[me.loops[li].vertex_index]; uv.data[li].uv=((c.y if a==0 else c.x)/tile,(c.y if a==2 else c.z)/tile)
    me.materials.append(mat); o=bpy.data.objects.new(name,me); COL.objects.link(o); return o
def box(name,x0,x1,y0,y1,z0,z1,mat,M=Matrix(),tile=2.0):
    a=[(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
    F=[[(*a[i],z0),(*a[(i+1)%4],z0),(*a[(i+1)%4],z1),(*a[i],z1)] for i in range(4)]+[[(*p,z1) for p in a],[(*p,z0) for p in a[::-1]]]
    return mesh(name,F,mat,M,tile)
def tube(name,pts,r,mat,M=Matrix()):
    cu=bpy.data.curves.new(name,'CURVE'); cu.dimensions='3D'; cu.bevel_depth=r; cu.bevel_resolution=3; s=cu.splines.new('POLY'); s.points.add(len(pts)-1)
    for p,c in zip(s.points,pts): p.co=(*(M@Vector(c)),1)
    o=bpy.data.objects.new(name,cu); cu.materials.append(mat); COL.objects.link(o); return o

# ---------- scanned kits and props ----------
KIT={}
def load(path,key=None):
    b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); bpy.context.view_layer.update(); new=[o for o in bpy.data.objects if o not in b]; r=[]
    for o in new:
        if o.type=='MESH':
            bb=[o.matrix_world@Vector(c) for c in o.bound_box]; r.append((o.name.split('.')[0],o.data,o.matrix_world.copy(),Vector(map(min,zip(*bb))),Vector(map(max,zip(*bb)))))
    for o in new: bpy.data.objects.remove(o)
    return r
for tag,k in (('A','modular_urban_apartments_facade'),('F','modular_factory_facade')):
    for n,me,mw,lo,hi in load(f'{A}/{k}/{k}.gltf'): KIT[tag+n]=(me,mw,lo,hi)
VAR={}
def variant(m,key,**kw):
    k=(m.name,key)
    if k not in VAR:
        c=m.copy(); b=next(n for n in c.node_tree.nodes if n.type=='BSDF_PRINCIPLED'); s=b.inputs['Base Color']
        if s.links: add_grime(c,s.links[0].from_socket,**kw)
        VAR[k]=c
    return VAR[k]
def put(me,M,look=None,swap=None):
    o=bpy.data.objects.new(me.name,me); o.matrix_world=M; COL.objects.link(o)
    for i,m in enumerate(me.materials):
        if look and m and 'glass' not in m.name:
            o.material_slots[i].link='OBJECT'; o.material_slots[i].material=variant(m,look[0],**look[1])
    return o
def piece(name,cell,M,look,trim=None):
    me,mw,lo,hi=KIT[name]; put(me,M@Matrix.Translation(-Vector(cell))@mw,look if 'wall' in name else (trim or look))
PROP={}; GROUPS=[]
def prop(k,pos,rot=0,scale=1,only=None,look=('dirty',dict(sat=.65,val=.75,dirt=1.1)),tilt=0,length=0,flush=0):
    if k not in PROP:
        p=f'{A}/{k}' ; p=p if p.endswith('.glb') else p+'/'+[f for f in os.listdir(p) if f.endswith('.gltf')][0]; PROP[k]=load(p)
    L=[q for q in PROP[k] if only is None or q[0]==only]
    lo=Vector(map(min,zip(*[q[3] for q in L]))); hi=Vector(map(max,zip(*[q[4] for q in L]))); c=Vector(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z))
    W=Matrix.Translation(pos)@Matrix.Rotation(math.radians(rot),4,'Z')@Matrix.Rotation(math.radians(tilt),4,'X')@Matrix.Scale(scale,4)@Matrix.Translation(-c)
    if length: scale=length/max(hi.x-lo.x,hi.y-lo.y); W=Matrix.Translation(pos)@Matrix.Rotation(math.radians(rot),4,'Z')@Matrix.Scale(scale,4)@Matrix.Translation(-c)
    if tilt or flush:
        zs=[(W@mw@v.co).z for _,me,mw,_,_ in L for v in me.vertices]; W=Matrix.Translation((0,0,pos[2]+flush-(max(zs) if flush else min(zs))))@W
    GROUPS.append((k,[put(me,W@mw,look) for n,me,mw,_,_ in L]))

# ---------- buildings: 3 m bays, kit frame = front looks to -Y ----------
APT=dict(small=[('12,0,4','small_01'),('12,0,8','small_02'),('12,0,12','small_03')],double=[('16,0,4','double_01'),('16,0,8','double_02'),('16,0,12','double_03')],large=[('8,0,4','large_01'),('8,0,8','large_02'),('8,0,12','large_03')])
def window(tag,kind,M,look,trim):
    if tag=='A':
        c,n=random.choice(APT[kind][1:2]+APT[kind][1:]); c=[float(v) for v in c.split(',')]; n='centered_'+n
    else:
        n,c={'small':('centered_small_01',(8,0,4)),'medium':('centered_medium_02',(4,0,8)),'double':('centered_double_01',(12,0,4)),'large':('centered_large_01',(0,0,4))}[kind]
    piece(tag+'wall_window_'+n,c,M,look); piece(tag+'window_'+n,c,M,look,trim)
    r=random.random(); back=LIT if r<.06 else COLD if r<.085 else NET if r<.62 else DARK
    mesh('room behind',[[(.1,.30,.1),(2.9,.30,.1),(2.9,.30,2.9),(.1,.30,2.9)]],back,M)
def door(tag,M,look,trim):
    if tag=='A': n,c='centered_small_01',(12,0,0)
    else: n,c='centered_small_01',(20,0,0)
    piece(tag+'wall_door_'+n,c,M,look); piece(tag+'door_'+n,c,M,look,trim)
    mesh('behind door',[[(.1,.35,0),(2.9,.35,0),(2.9,.35,3),(.1,.35,3)]],DARK,M)
    box('door step',.6,2.4,-.42,.1,0,.13,KERB,M)
def arch(M,H=3.75,fill='glass',w=1.06):
    cx=1.5; z0=.62; sp=H-.62-w; n=14; ring=.24
    arc=[(cx+math.cos(math.pi*(1-i/n))*w,sp+math.sin(math.pi*(1-i/n))*w) for i in range(n+1)]
    out=[(cx+math.cos(math.pi*(1-i/n))*(w+ring),sp+math.sin(math.pi*(1-i/n))*(w+ring)) for i in range(n+1)]
    F=[[(0,0,0),(cx-w,0,0),(cx-w,0,sp),(0,0,sp)],[(cx+w,0,0),(3,0,0),(3,0,sp),(cx+w,0,sp)],[(cx-w,0,0),(cx+w,0,0),(cx+w,0,z0),(cx-w,0,z0)],[(0,0,sp),(cx-w,0,sp),(cx-w,0,H),(0,0,H)],[(cx+w,0,sp),(3,0,sp),(3,0,H),(cx+w,0,H)]]
    for (a,b),(c,d) in zip(arc,arc[1:]): F+=[[(a,0,b),(c,0,d),(c,0,H),(a,0,H)],[(a,0,b),(a,.5,b),(c,.5,d),(c,0,d)]]
    F+=[[(cx-w,0,z0),(cx-w,.5,z0),(cx-w,.5,sp),(cx-w,0,sp)],[(cx+w,0,z0),(cx+w,0,sp),(cx+w,.5,sp),(cx+w,.5,z0)]]
    mesh('arched stone bay',F,STONE,M,1.7)
    R=[]
    for i in range(n):   # cut stones around the arch, every other one standing proud
        a,b,c,d=arc[i],arc[i+1],out[i],out[i+1]; y=-.07 if i%2 else -.045
        R+=[[(a[0],y,a[1]),(b[0],y,b[1]),(d[0],y,d[1]),(c[0],y,c[1])],[(c[0],y,c[1]),(d[0],y,d[1]),(d[0],0,d[1]),(c[0],0,c[1])],[(a[0],0,a[1]),(b[0],0,b[1]),(b[0],y,b[1]),(a[0],y,a[1])],[(a[0],0,a[1]),(a[0],y,a[1]),(c[0],y,c[1]),(c[0],0,c[1])],[(b[0],0,b[1]),(d[0],0,d[1]),(d[0],y,d[1]),(b[0],y,b[1])]]
    mesh('arch stones',R,STONE,M,1.1)
    for e in (cx-w-ring,cx+w): 
        z=0; k=0
        while z<sp-.02:
            h=min(.46,sp-z); box('pier stone',e-.02*(k%2),e+ring+.02*(k%2),-.06 if k%2 else -.035,0,z+.012,z+h-.012,STONE,M,1.3); z+=h; k+=1
    box('sill',cx-w-.02,cx+w+.02,-.12,.3,z0,z0+.09,KERB,M)
    if fill=='boards':
        for k in range(9):
            t=box('board',cx-w-.05,cx+w+.05,.16+.02*(k%2),.2+.02*(k%2),z0+.1+k*.3,z0+.36+k*.3,WOOD,M@Matrix.Translation((cx,0,z0+k*.3))@Matrix.Rotation(random.uniform(-.03,.03),4,'Y')@Matrix.Translation((-cx,0,-z0-k*.3)))
        mesh('b',[[(.3,.45,0),(2.7,.45,0),(2.7,.45,H),(.3,.45,H)]],DARK,M)
    else:
        mesh('shop glass',[[(.3,.42,0),(2.7,.42,0),(2.7,.42,H),(.3,.42,H)]],GLASS,M)
        for x in (cx-.36,cx+.36): box('glazing bar',x-.025,x+.025,.34,.42,z0,H-.6,IRON,M)
        box('glazing bar',cx-w,cx+w,.33,.42,sp-.05,sp+.03,IRON,M)
        for k in range(17): tube('window grille',[(cx-w+.06+k*(2*w-.12)/16,.1,z0+.08),(cx-w+.06+k*(2*w-.12)/16,.1,z0+.72)],.011,IRON,M)
        tube('grille rail',[(cx-w,.1,z0+.74),(cx+w,.1,z0+.74)],.016,IRON,M)
def shutter(tag,M,look,graffiti):
    piece(tag+'wall_standard_standard_01',KIT[tag+'wall_standard_standard_01'][2],M,look)
    k='rollershutter_window_01'+('_graffiti' if graffiti else ''); R=M.to_3x3().to_euler().z
    p=M@Vector((1.5,-.205,.71)); prop('rollershutter_window_01',p,math.degrees(R),1.15,only=k)
def building(M,bays,floors,tag,look,trim,ground,kinds,seed,gable=True):
    random.seed(seed); W=3*bays; arcade=ground[0] in('arch','boards'); H0=3.75 if arcade else 3.0
    for b in range(bays):
        B=M@Matrix.Translation((3*b,0,0)); g=ground[b%len(ground)]
        if g in('arch','boards'): arch(B,H0,'boards' if g=='boards' else 'glass')
        elif g=='door': door(tag,B,look,trim)
        elif g.startswith('shut'): shutter(tag,B,look,g.endswith('g'))
        else: window(tag,kinds[0],B,look,trim)
        if not arcade:
            for x0,x1 in (((0,.70),(2.30,3)) if g=='door' else ((0,3),)): 
                box('plinth',x0,x1,-.09,0,0,.62+.0*seed,PLINTH,B); box('plinth cap',x0,x1,-.13,0,.62,.70,TRIM,B)
        for f in range(floors):
            window(tag,kinds[(f+b)%len(kinds)] if len(kinds)>2 else kinds[b%len(kinds)],B@Matrix.Translation((0,0,H0+.16+3*f)),look,trim)
    T=H0+.16+3*floors
    box('string course',0,W,-.14,.3,H0,H0+.16,TRIM,M); box('string lip',0,W,-.20,-.02,H0+.10,H0+.16,TRIM,M)
    for a,b,c in ((0,.22,.12),(.22,.40,.26),(.40,.52,.40)): box('cornice',-.0,W,-c,.5,T+a,T+b,TRIM,M)
    box('gutter',0,W,-.52,-.38,T+.36,T+.48,RUST,M)
    box('house',0.02,W-.02,.5,9,0,T+.5,SIDE,M,1.8)
    for x in (0,W-.06): box('party wall',x,x+.06,.02,.52,0,T+.5,SIDE,M,1.8)
    px=.16; pts=[(px,-.45,T+.36),(px,-.45,T+.2),(px,-.17,T-.15),(px,-.17,.35),(px,-.30,.2)]   # drainpipe from the gutter
    tube('drainpipe',pts,.055,RUST,M)
    z=1
    while z<T-.5: box('pipe bracket',px-.085,px+.085,-.23,0,z,z+.05,RUST,M); z+=2.1
    return T
X=3.35
def right(y): return Matrix.Translation((X,y,0))@Matrix.Rotation(-math.pi/2,4,'Z')    # bays run towards the camera
def left(y): return Matrix.Translation((-X,y,0))@Matrix.Rotation(math.pi/2,4,'Z')
BR=('brick',dict(sat=.72,val=.82,dirt=1.0)); BD=('sooty brick',dict(sat=.45,val=.62,dirt=1.15,tint=(.95,1,1)))
OC=('ochre',dict(sat=.62,val=1.0,tint=(1.0,.88,.60),dirt=1.25)); GR=('grey plaster',dict(sat=.18,val=1.0,tint=(.86,.93,.86),dirt=1.35)); GN=('green plaster',dict(sat=.25,val=.85,tint=(.66,.82,.70),dirt=1.4))
TW=('worn white paint',dict(sat=.2,val=3.2,tint=(.82,.86,.80),dirt=1.3)); TB=('black paint',dict(sat=.6,val=1.3,dirt=.8)); TF=('grey steel',dict(sat=.5,val=.8,dirt=1.3))
# right side, near to far (right() origin is the far end of each house)
building(right(1),4,5,'A',OC,TB,['arch','arch','boards','arch'],['small','small'],3)
building(right(10),3,4,'F',BD,TF,['shut_g','door','shut'],['medium','small','medium'],5)
building(right(22),4,5,'A',GR,TB,['arch','boards','arch','arch'],['double','small'],7)
building(right(31),3,6,'F',BR,TF,['win','door','shut'],['small','double','small'],9)
# left side, near to far
building(left(-11),3,4,'F',BR,TF,['door','win','shut_g'],['double','small','medium'],13)
building(left(-2),3,5,'A',GN,TW,['win','door','win'],['small','double'],15)
building(left(7),4,5,'F',BD,TF,['shut','win','door','win'],['small','medium','small'],17)
building(left(26),2,5,'A',OC,TB,['arch','arch'],['small','double'],19)     # gap 19..26 = side alley
# the street ends on a house standing across it
building(Matrix.Translation((-9,33.5,0)),6,5,'A',GR,TB,['arch','arch','arch','boards','arch','arch'],['small','double'],21)
building(Matrix.Translation((9,-13.5,0))@Matrix.Rotation(math.pi,4,'Z'),6,4,'F',BR,TF,['win','shut_g','door','arch','win','shut'] if 0 else ['win','shut_g','door','win','win','shut'],['small','medium','small'],23)
# city behind: real facades, far up in the murk
def tower(x,y,w,h,f,lit):
    m=bpy.data.materials.new('tower'); m.use_nodes=True; N=m.node_tree.nodes; t=N.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{A}/facade/{f}.jpg',check_existing=True); add_grime(m,t.outputs[0],sat=.3,val=.6,dirt=1); N['Principled BSDF'].inputs['Roughness'].default_value=.9
    box('tower',x-w/2,x+w/2,y,y+w,0,h,m,tile=3)
    for _ in range(lit):
        a=(math.floor(random.uniform(-w/2,w/2)/3)+.5)*3; z=(math.floor(random.uniform(h*.5,h)/3)+.45)*3; mesh('far light',[[(x+a-.6,y-.03,z-.7),(x+a+.6,y-.03,z-.7),(x+a+.6,y-.03,z+.8),(x+a-.6,y-.03,z+.8)]],LIT)
tower(-2,48,15,48,'flats_01',4); tower(15,52,18,63,'brick_01',4); tower(-19,44,18,39,'brick_02',4); tower(19,20,15,42,'flats_02',3); tower(-19,14,15,36,'brick_01',3)

# ---------- ground ----------
box('road',-2.15,2.15,-16,33.5,-.3,0,COBBLE,tile=2.4); box('side alley',-14,-2.15,18.9,26,-.3,.0,COBBLE,tile=2.4)
box('pavement',2.15,X+.1,-16,33.5,-.3,.13,PAVE,tile=2); box('pavement',-X-.1,-2.15,-16,19,-.3,.13,PAVE,tile=2); box('pavement',-X-.1,-2.15,26,33.5,-.3,.13,PAVE,tile=2)
random.seed(4)
for s in (-1,1):
    y=-16
    while y<33.4:
        l=random.uniform(.8,1.15); 
        if not(s<0 and 18.2<y<26): box('kerb',min(s*2.02,s*2.18),max(s*2.02,s*2.18),y+.012,y+l-.012,-.1,.135+random.uniform(-.012,.012),KERB,tile=1.2)
        y+=l
box('alley end',-14.3,-14,18,27,0,14,SIDE,tile=1.8)

# ---------- life, long gone ----------
def canopy(y,s,w=2.2):
    M=left(y) if s<0 else right(y); box('canopy',0,w,-1.15,0,2.95,3.03,RUST,M); box('canopy edge',0,w,-1.19,-1.15,2.90,3.06,IRON,M)
    for x in (.1,w-.1): tube('strut',[(x,-1.1,2.95),(x,-.02,2.35)],.022,IRON,M)
LAMP=(1,.60,.27)
def lamp(p,power,size=.07,col=LAMP,spot=True):
    d=bpy.data.lights.new('lamp','SPOT' if spot else 'POINT'); d.energy=power; d.color=col; d.shadow_soft_size=size
    if spot: d.spot_size=math.radians(150); d.spot_blend=.7
    o=bpy.data.objects.new('lamp',d); o.location=p; COL.objects.link(o)
def wall_lamp(y,s,z=2.75,power=95,bay=1.5):
    M=left(y) if s<0 else right(y); p=M@Vector((bay,-.34,z)); tube('lamp arm',[(bay,0,z+.33),(bay,-.2,z+.40),(bay,-.34,z+.32)],.016,IRON,M)
    bpy.ops.mesh.primitive_cone_add(vertices=20,radius1=.17,radius2=.04,depth=.17,location=(p.x,p.y,z+.26),end_fill_type='NOTHING'); bpy.context.object.data.materials.append(IRON)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.045,location=(p.x,p.y,z+.20)); bpy.context.object.data.materials.append(BULB); lamp((p.x,p.y,z+.13),power)
CAR=0
BULB=plain('bulb',(1,.7,.4),emit=22,ec=LAMP)
wall_lamp(10,1,2.85,110,4.5); canopy(-1.0+3-.6,-1,2.2); wall_lamp(-2,-1,2.5,70,4.5); wall_lamp(7,-1,2.85,120,7.5); wall_lamp(31,1,2.9,130,4.5); wall_lamp(26,-1,3.05,90,3.0); wall_lamp(1,1,2.75,110,6.0); wall_lamp(-11,-1,2.85,90,1.5)
prop('cars/car_beige.glb',(.98,7.6,.0),CAR,length=4.4,look=('filthy car',dict(sat=.3,val=.36,tint=(.95,.95,.85),dirt=1.7)))
f=.13
for p,r,s in (((-2.85,4.75,f),20,1.05),((-2.72,5.35,f),130,1.2),((-2.95,5.95,f),250,.95),((-2.35,4.28,f),70,.8),((2.85,-3.2,f),10,1.1),((2.6,-2.7,f),190,1.0),((2.95,24.2,f),40,1.2)): prop('trashbag',p,r,s)
prop('metal_trash_can',(-2.85,6.7,f),30,only='metal_trash_can'); prop('utility_box_02',(-3.0,8.2,f),90); prop('utility_box_01',(3.02,10.7,f),-90,only='utility_box_01_box')
prop('cardboard_box_01',(2.75,7.35,f),25,1.3); prop('cardboard_box_01',(2.9,6.75,f),-12,1.0); prop('old_tyre',(-2.7,-4.6,f),15,tilt=90); prop('water_manhole_cover',(-.75,3.6,0),20,flush=.012); prop('water_manhole_cover',(.5,17,0),0,flush=.012)
prop('concrete_road_barrier_02',(-.9,29.5,0),8); prop('plastic_crate_02',(2.8,0.2,f),35)
for y,s,z,b in ((-2,-1,4.15,7.3),(7,-1,7.2,3.1),(10,1,4.1,6.1),(31,1,7.1,3.0)):
    M=left(y) if s<0 else right(y); prop('exterior_aircon_unit',M@Vector((b,-.22,z)),math.degrees(M.to_euler().z),.8,only='exterior_aircon_unit') if any(q[0]=='exterior_aircon_unit' for q in PROP.get('exterior_aircon_unit',[])) else prop('exterior_aircon_unit',M@Vector((b,-.22,z)),math.degrees(M.to_euler().z),.8)
for y,z in ((-6,7.2),(3.5,8.6),(4.1,8.2),(15,7.6),(22.5,9.0)): tube('cable',[(-X+k/12*2*X,y+.12*k,z-.55*(1-((k-6)/6)**2)) for k in range(13)],.012,IRON)
for s,y0,y1,z in ((1,-11,30,3.25),(-1,-11,18.5,3.12)): tube('wall cable',[(s*(X-.23),y0+k*(y1-y0)/40,z-.05*(k%4>0)-.02*(k%4==2)) for k in range(41)],.011,IRON)
random.seed(8)
PAPER=scan('wet paper','white_plaster_02',(.42,.42,.37),.4,.8,1)
for i in range(34):   # sodden paper and flakes against the kerbs
    s=random.choice((-1,1)); x=s*random.choice((random.uniform(1.4,1.98),random.uniform(1.4,1.98),random.uniform(0,1.3))); y=random.uniform(-9,28); a=random.uniform(0,6.3); w=random.uniform(.03,.09); n=7
    mesh('litter',[[(x+math.cos(a+k*2*math.pi/n)*w*random.uniform(.7,1.1),y+math.sin(a+k*2*math.pi/n)*w*random.uniform(.8,1.5),.008+random.uniform(0,.02)) for k in range(n)]],PAPER)

# ---------- nothing may go inside anything ----------
from mathutils.bvhtree import BVHTree
bpy.context.view_layer.update(); DG=bpy.context.evaluated_depsgraph_get(); mine={o for _,g in GROUPS for o in g}
def tree(obs):
    V=[];P=[]
    for o in obs:
        e=o.evaluated_get(DG); me=e.to_mesh(); b=len(V); V+=[o.matrix_world@v.co for v in me.vertices]; P+=[tuple(b+i for i in q.vertices) for q in me.polygons]; e.to_mesh_clear()
    return BVHTree.FromPolygons(V,P),Vector(map(min,zip(*V))),Vector(map(max,zip(*V)))
T1=[(k,)+tree(g) for k,g in GROUPS]
rest=[]
for o in COL.objects:
    if o.type in('MESH','CURVE') and o not in mine and o.name.split('.')[0] not in('road','pavement','side alley','litter','tower','far light'):
        if o.type=='MESH' and not o.data.polygons: continue
        bb=[o.matrix_world@Vector(c) for c in o.bound_box]; rest.append((o,Vector(map(min,zip(*bb))),Vector(map(max,zip(*bb)))))
near=lambda a,b,c,d: all(a[i]<=d[i] and c[i]<=b[i] for i in range(3))
for i,(k,t,lo,hi) in enumerate(T1):
    for k2,t2,l2,h2 in T1[i+1:]:
        if near(lo,hi,l2,h2) and t.overlap(t2): print('INSIDE',k,k2,[round(v,1) for v in lo])
    for o,l2,h2 in rest:
        if near(lo,hi,l2,h2):
            n=len(t.overlap(tree([o])[0]))
            if n: print('INSIDE',k,o.name,[round(v,2) for v in lo],n)
print('CHECKED',len(T1),'props')

# ---------- night ----------
w=bpy.data.worlds.new('night'); S.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.105,.145,.165,1); bg.inputs[1].default_value=6.0
sun=bpy.data.lights.new('moon','SUN'); sun.energy=3.6; sun.color=(.62,.80,.95); sun.angle=.12; o=bpy.data.objects.new('moon',sun); o.rotation_euler=(math.radians(34),math.radians(-13),math.radians(8)); COL.objects.link(o)
fog=bpy.data.materials.new('murk'); fog.use_nodes=True; N=fog.node_tree.nodes; N.clear(); v=N.new('ShaderNodeVolumePrincipled'); v.inputs['Density'].default_value=.011; v.inputs['Color'].default_value=(.75,.86,.88,1); v.inputs['Anisotropy'].default_value=.35; q=N.new('ShaderNodeOutputMaterial'); fog.node_tree.links.new(v.outputs[0],q.inputs['Volume'])
box('fog',-40,40,-17,75,-.2,60,fog)

# ---------- camera + render ----------
cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera')); COL.objects.link(cam); S.camera=cam; cam.data.sensor_width=36
VIEWS={'street':((-.75,-9.2,1.62),(.15,12,2.75),20),'back':((1.1,27,1.62),(-.5,6,2.5),20),'wall':((1.4,-2.2,1.6),(-3.3,3.0,1.95),22),'up':((-1.3,3,1.62),(1.2,20,7.2),18),'arcade':((-1.5,-7.5,1.6),(3.4,-2.2,1.9),22)}
S.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences
for t in ('OPTIX','CUDA'):
    try:
        pr.compute_device_type=t; pr.get_devices(); [setattr(d,'use',True) for d in pr.devices]; S.cycles.device='GPU'; print('GPU',t); break
    except Exception as e: print('no',t,e)
c=S.cycles; c.samples=SAMPLES; c.use_denoising=True; c.max_bounces=6; c.volume_bounces=0; c.sample_clamp_indirect=3; c.use_adaptive_sampling=True; c.adaptive_threshold=.02
S.render.resolution_x=int(1600*RES); S.render.resolution_y=int(900*RES); S.view_settings.view_transform='AgX'; S.view_settings.look='AgX - Medium High Contrast'; S.view_settings.exposure=1.75
def aim(v): p,t,l=VIEWS[v]; cam.location=p; cam.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler(); cam.data.lens=l
def finish(path):   # cold grade, vignette and film grain
    i=bpy.data.images.load(path); w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); a=a.reshape(h,w,4); c=a[...,:3]; g=c.mean(2,keepdims=True); c=g+(c-g)*.82; c*=np.array([.97,1.0,.985])
    y,x=np.mgrid[0:h,0:w]; r=((x/w-.5)**2*1.1+(y/h-.5)**2*1.3); c*=(1-.62*r)[...,None]; n=np.random.default_rng(1).normal(0,1,(h,w,1)); c+=n*.012*(1.1-g)+.004; a[...,:3]=np.clip(c,0,1); i.pixels.foreach_set(a.ravel()); i.filepath_raw=path; i.file_format='PNG'; i.save()
aim('street'); print('TRIS',sum(len(o.data.loop_triangles) if o.data.loop_triangles else len(o.data.polygons) for o in bpy.data.objects if o.type=='MESH'),'objects',len(bpy.data.objects))
if 'save' in args: bpy.ops.wm.save_as_mainfile(filepath=OUT+'/last-service-street.blend',compress=True)
import time
for v in SHOTS:
    t=time.time(); aim(v); S.render.filepath=f'{OUT}/{v}.png'; bpy.ops.render.render(write_still=True); finish(S.render.filepath); print('SHOT',v,round(time.time()-t,1),'s')
