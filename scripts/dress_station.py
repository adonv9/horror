# Dirt, wiring, litter and the dead for the subway. Runs inside polish.py. Game coordinates in, Blender out.
from mathutils.bvhtree import BVHTree
random.seed(217); B3=lambda x,y,z:(x,-z,y); AR=sys.argv[sys.argv.index('--')+1]
A=AR; solid_v=[];solid_f=[];n0=0
for d in D['groups']:
    if d['i']<3 or '/dead/' in d.get('tex','').replace('\\','/') or d.get('tr',0)>0: continue
    v=np.frombuffer(raw,np.float32,d['v']*3,d['at']).reshape(-1,3); i=np.frombuffer(raw,np.int32,d['i'],d['at']+d['v']*20).reshape(-1,3); solid_v.append(v); solid_f.append(i+n0); n0+=len(v)
WORLD=BVHTree.FromPolygons(np.concatenate(solid_v).tolist(),np.concatenate(solid_f).tolist())
ADDED=[]; SKIP=[0]
def free(lo,hi,gap=.004):
    a=[lo[k]+gap for k in range(3)]; b=[hi[k]-gap for k in range(3)]
    if any(all(p[0][k]<b[k] and p[1][k]>a[k] for k in range(3)) for p in ADDED): return False
    q=[(x,y,z) for x in (a[0],b[0]) for y in (a[1],b[1]) for z in (a[2],b[2])]
    return not WORLD.overlap(BVHTree.FromPolygons(q,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]))
def gbox(name,lo,hi,mat,guard=True):
    if guard and not free(lo,hi): SKIP[0]+=1; return False
    if guard: ADDED.append((lo,hi))
    box(name,lo[0],hi[0],-hi[2],-lo[2],lo[1],hi[1],mat); return True
def decal(name,img,p,size,spin=0,wall=None,tint=(1,1,1),rough=.5):
    k=(img,tint)
    if k not in decal.m:
        m=bpy.data.materials.new(name); m.use_nodes=True; N=m.node_tree.nodes; L=m.node_tree.links; b=N['Principled BSDF']; t=N.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img); x=N.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; x.inputs[2].default_value=(*tint,1); L.new(t.outputs[0],x.inputs[1]); L.new(x.outputs[0],b.inputs['Base Color']); L.new(t.outputs[1],b.inputs['Alpha']); b.inputs['Roughness'].default_value=rough; decal.m[k]=m
    me=bpy.data.meshes.new(name); w,h=size[0]/2,size[1]/2; c,s=math.cos(spin),math.sin(spin); q=[(a*c-b_*s,a*s+b_*c) for a,b_ in ((-w,-h),(w,-h),(w,h),(-w,h))]
    if wall is None: V=[B3(p[0]+a,p[1],p[2]-b_) for a,b_ in q]
    else: V=[B3(p[0]+a*math.cos(wall),p[1]+b_,p[2]-a*math.sin(wall)) for a,b_ in q]
    me.from_pydata(V,[],[(0,1,2,3)]); u=me.uv_layers.new(); u.data.foreach_set('uv',[0,0,1,0,1,1,0,1]); me.materials.append(decal.m[k]); COL.objects.link(bpy.data.objects.new(name,me))
decal.m={}
POOL,SMEAR=AR+'/dead/pool.png',AR+'/dead/smear.png'
RAW=scan('bare concrete','concrete_pavement',(.50,.51,.48),.4,.9,1.4,bump=1.6); BLACKRUB=plain('old cable',(.012,.012,.013),.6); PLASTER=scan('wall under the tiles','white_plaster_02',(.95,.88,.74),.7,.9,.5,bump=2.0); PAPERS=[plain('wet paper',c,.8) for c in ((.085,.078,.058),(.06,.052,.036),(.11,.10,.08),(.04,.037,.03))]
GRIT=scan('grit','concrete_pavement',(.22,.21,.19),.5,.9,.8,bump=1.5)
RUST=scan('rusty duct','rusty_metal_04',(.5,.5,.48),.6,.8,1.1,bump=1.2)
CE=3.2
# platform: ribs under the ceiling, piers on the wall, sagging cables, fallen tiles
for n in range(3,15):
    x=(n+.5)*CE
    gbox('ceiling rib',(x-.15,2.64,46.545),(x+.15,2.918,52.66),RAW); gbox('wall pier',(x-.21,.004,46.465),(x+.21,2.638,46.62),RAW,False)
def cable(x0,x1,y,z,r=.016,drop=.05,bay=1.6):
    P=[];n=max(1,round((x1-x0)/bay))
    for k in range(n):
        for j in range(8): t=j/8; P.append(B3(x0+(k+t)*(x1-x0)/n,y-drop*4*t*(1-t)*random.uniform(.7,1.3),z))
    P.append(B3(x1,y,z)); tube('cable',P,r,BLACKRUB)
for y,r in ((2.585,.020),(2.535,.014),(2.50,.011)): cable(8.2,49.4,y,46.66,r,.035)
for k in range(26):
    x=random.uniform(8.6,49.0); y=random.uniform(.25,1.5)
    if abs((x/CE)%1-.5)<.12: continue
    for a in range(9):
        for c in range(5):
            if random.random()<.75-.12*math.hypot(a-4,(c-2)*1.6): xx=x+(a-4)*.105; yy=y+(c-2)*.075; gbox('missing tile',(xx,yy,46.55),(xx+.104,yy+.074,46.5555),PLASTER,False)
TILES=scan('grimy corridor tiles','long_white_tiles',(.36,.40,.35),.7,.95,1.35,bump=1.4)
# every corridor: wiring high on one wall, boxes, litter, seepage
ROW=["###################","#S....#.....#....X#","#.###.#.###.#.....#","#.#...#.#...#.....#","#.#.###.#.#####.#.#","#.#.....#...#...#.#","#.#####.###.#.###.#","#.....#...#.#.....#","###.#.###.#.#####.#","#K..#.....#.....#.#","#...#####.#####.#.#","#...A...#...#...#.#","#.#####.###.#.###.#","#.......T.........#","####.####.#########","###...........B.###","###.............###","###################"]
op=lambda x,z:ROW[z][x]!='#'; pieces=0
for z in range(1,15):
    for x in range(1,18):
        if not op(x,z): continue
        for dz in (-1,1):
            if not op(x,z+dz) and (x*5+z*3+dz)%3:
                w=z*CE+dz*1.452
                for y,r in ((2.62,.018),(2.575,.013)):
                    if free((x*CE-1.46,y-.06,min(w,w-dz*.06)),(x*CE+1.46,y+.03,max(w,w-dz*.06))): cable(x*CE-1.46,x*CE+1.46,y,w-dz*.03,r,.02); pieces+=1
clad=lambda x,z:(1<=x<=3 and 9<=z<=11) or (13<=x<=17 and 1<=z<=3) or z>=15
for z in range(1,15):
    for x in range(1,18):
        if not op(x,z) or clad(x,z): continue
        for dx,dz in ((0,1),(0,-1),(1,0),(-1,0)):
            if op(x+dx,z+dz) or (x,z,dx)==(1,1,-1): continue
            cx,cz=x*CE,z*CE
            for lo,hi,t,m in ((.0,1.32,.010,TILES),(1.32,1.365,.022,RAW),(.0,.11,.024,RAW)):
                f=1.4752
                e0=1.475 if op(x-(1 if dz else 0),z-(1 if dx else 0)) is False else 1.6; e1=1.475 if op(x+(1 if dz else 0),z+(1 if dx else 0)) is False else 1.6
                if dz: gbox('wainscot',(cx-e0,lo,min(cz+dz*(f-t),cz+dz*f)),(cx+e1,hi,max(cz+dz*(f-t),cz+dz*f)),m,False)
                else: gbox('wainscot',(min(cx+dx*(f-t),cx+dx*f),lo,cz-e0),(max(cx+dx*(f-t),cx+dx*f),hi,cz+e1),m,False)
for z in range(1,17):
    for x in range(1,18):
        if not op(x,z): continue
        for k in range(random.choice((1,2,3,4))):      # papers flat on the floor
            px,pz=x*CE+random.uniform(-1.25,1.25),z*CE+random.uniform(-1.25,1.25); s=random.uniform(.5,1)
            if pz>52.5 or not free((px-.16,.004,pz-.16),(px+.16,.05,pz+.16)): continue
            a=random.uniform(0,6.28); G4=[]
            for i in range(5):
                for j in range(5): u,v=(i/4-.5)*.21*s,(j/4-.5)*.297*s; G4.append(B3(px+u*math.cos(a)-v*math.sin(a),.006+abs(random.gauss(0,.004))*(1 if 0<i<4 else 1.8),pz+u*math.sin(a)+v*math.cos(a)))
            me=bpy.data.meshes.new('paper'); me.from_pydata(G4,[],[(i*5+j,i*5+j+1,i*5+j+6,i*5+j+5) for i in range(4) for j in range(4)]); me.materials.append(random.choice(PAPERS)); COL.objects.link(bpy.data.objects.new('paper',me))
        for k in range(random.choice((0,0,6,14))):     # crumbs of plaster along the walls
            px,pz=x*CE+random.choice((-1,1))*random.uniform(1.1,1.4),z*CE+random.uniform(-1.4,1.4); s=random.uniform(.012,.045); 
            if pz<52.4 and free((px-s,.002,pz-s),(px+s,.002+s,pz+s)):
                q=[(math.cos(j*1.2566+s*90)*s*random.uniform(.5,1),h*s*random.uniform(.6,1),math.sin(j*1.2566+s*90)*s*random.uniform(.5,1)) for h in (0,.6) for j in range(5)]
                mesh('rubble',[[B3(px+q[w][0],.002+(0 if w<5 else q[w][1]),pz+q[w][2]) for w in f] for f in ([5,6,7,8,9],*[[j,(j+1)%5,(j+1)%5+5,j+5] for j in range(5)])],GRIT)
# blood: somebody was pulled from the pillar to the open train door
for k in range(9): decal('blood trail',SMEAR,(27.6+k*.28+random.uniform(-.06,.06),.012+k*.0004,49.0+k*.42),(.55,1.0),.55+random.uniform(-.2,.2),rough=.2)
decal('blood pool',POOL,(27.2,.0118,48.6),(1.5,1.2),.4,rough=.12)
for p,a in (((30.0,1.15,46.552),.1),((36.4,1.0,46.552),-.3),((15.4,1.2,46.552),.2)): decal('hand smear',SMEAR,p,(.55,.95),a,0,rough=.35)
# ---- the dead
SEAT=json.load(open(HERE+'/data/seats.json')); RID=['g_slumped','c_sideways','b_thrown','q_slumped','k_slumped','j_thrown','f_sideways','d_folded','e_slumped','p_thrown','m_folded','l_sideways','h_thrown']; GUEST=[('n_chair',0),('h_chair',1),('d_chair',1)]
from importlib.util import spec_from_file_location
src=open(HERE+'/people/cast.py',encoding='utf-8').read(); SRC={l.split("'")[1]:l.split("'")[3] for l in src.splitlines() if l.startswith(" '")}
def corpse(nm,p,turn,tint=0):
    w=nm[0]; H=HERE+'/people'; v=np.fromfile(f'{H}/out/{nm}.v','f4').reshape(-1,3); uv=np.fromfile(f'{H}/out/{w}.uv','f4').reshape(-1,2); i=np.fromfile(f'{H}/out/{nm}.i','i4').reshape(-1,3); c,s=math.cos(turn),math.sin(turn)
    q=np.stack([v[:,0]*c+v[:,2]*s+p[0],v[:,1]+p[1],-v[:,0]*s+v[:,2]*c+p[2]],1); hit=WORLD.overlap(BVHTree.FromPolygons(q.tolist(),i.tolist())); deep=[h for h in hit if max(q[i[h[1]],1])>p[1]+.03 and min(q[i[h[1]],1])>.06]; print('BODY',nm,'touching',len(deep))
    me=bpy.data.meshes.new(nm); me.from_pydata([B3(*t) for t in q.tolist()],[],i.tolist()); u=me.uv_layers.new(); t=uv[i.ravel()].copy(); t[:,1]=1-t[:,1]; u.data.foreach_set('uv',t.ravel().astype('f4')); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    key=f'{w}{tint}'
    if key not in corpse.m:
        T=np.fromfile(f'{H}/out/{w}.rgb','u1').reshape(1024,1024,3)[::-1]/255.; R=np.fromfile(f'{H}/out/{w}.r8','u1').reshape(1024,1024)[::-1]/255.
        def pic(n,a,data):
            im=bpy.data.images.new(n,1024,1024); 
            if data: im.colorspace_settings.name='Non-Color'
            b=np.ones((1024,1024,4),'f4'); b[...,:3]=a; im.pixels.foreach_set(b.ravel()); im.pack(); return im
        m=bpy.data.materials.new('dead '+key); m.use_nodes=True; N=m.node_tree.nodes; L=m.node_tree.links; b=N['Principled BSDF']; a=N.new('ShaderNodeTexImage'); a.image=pic('dead '+key,T,False)
        h=N.new('ShaderNodeHueSaturation'); h.inputs['Hue'].default_value=.5; h.inputs['Value'].default_value=.62; h.inputs['Saturation'].default_value=.55 if tint else .92; L.new(a.outputs[0],h.inputs['Color']); L.new(h.outputs[0],b.inputs['Base Color'])
        T=T*np.array([1.0,.93,.84]); red=T[...,0]-T[...,1:].max(2); r=N.new('ShaderNodeTexImage'); r.image=pic('rough '+key,np.where(red>.05,np.clip(R*.55,.22,1),np.clip(R,.78,1))[...,None],True); L.new(r.outputs[0],b.inputs['Roughness'])
        f=f'{H}/raw/{SRC[w]}_normal.jpg'
        nt=N.new('ShaderNodeTexNoise'); nt.inputs['Scale'].default_value=420; nt.inputs['Detail'].default_value=3; bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=.35; bp.inputs['Distance'].default_value=.002; L.new(nt.outputs[0],bp.inputs['Height'])
        if os.path.exists(f): t2=N.new('ShaderNodeTexImage'); t2.image=bpy.data.images.load(f); t2.image.colorspace_settings.name='Non-Color'; nm2=N.new('ShaderNodeNormalMap'); nm2.inputs['Strength'].default_value=1.3; L.new(t2.outputs[0],nm2.inputs['Color']); L.new(nm2.outputs[0],bp.inputs['Normal'])
        L.new(bp.outputs[0],b.inputs['Normal']); corpse.m[key]=m
    me.materials.append(corpse.m[key]); COL.objects.link(bpy.data.objects.new('dead '+nm,me))
corpse.m={}
ri=iter(RID); gi=iter(GUEST)
for s in SEAT:
    nm,t=(next(ri),0) if s['kind']=='rider' else next(gi) if s['kind']=='guest' else ('a_desk',0); corpse(nm,s['p'],s['turn'],t)
print('ADDED',len(ADDED),'SKIPPED (would have gone into something)',SKIP[0],'cables',pieces)
