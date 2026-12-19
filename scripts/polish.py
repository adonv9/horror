# Takes a level written by t_export.gd and gives every surface in it the street's dirty, scanned look.
# blender -b -P polish.py -- <assets/real> <out> <views> <res> <samples> <level> [save]
import sys, os, json, re
HERE=os.path.dirname(os.path.abspath(__file__)); LEVEL=sys.argv[sys.argv.index('--')+6]
exec(open(HERE+'/street.py',encoding='utf-8').read().split('# ---------- scanned kits and props')[0])
import time
AR=A
D=json.load(open(f'{HERE}/data/{LEVEL}.json')); raw=open(f'{HERE}/data/{LEVEL}.bin','rb').read()
lin=lambda c: c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
FLOOR=scan('worn station floor','worn_tile_floor',(1.0,1.02,1.0),.4,1.25,.9,puddles=True,bump=1.2)
CEIL=scan('stained ceiling','white_plaster_02',(.42,.44,.42),.5,.8,1.5,bump=1.2)
def surface(d,up,low):
    c=[lin(v) for v in d['c'][:3]]; t=d.get('tex',''); m=bpy.data.materials.new((d.get('n') or os.path.basename(t) or 'paint')[:50]); m.use_nodes=True
    N=m.node_tree.nodes; L=m.node_tree.links; b=N['Principled BSDF']; clear=d.get('tr',0)>0
    g=N.new('ShaderNodeNewGeometry'); s=N.new('ShaderNodeVectorMath'); s.operation='MULTIPLY'; k=d.get('s',[1,1,1]); s.inputs[1].default_value=(k[0],k[2],k[1]); L.new(g.outputs['Position'],s.inputs[0])
    uv=N.new('ShaderNodeUVMap'); mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(k[0],k[1],1); L.new(uv.outputs[0],mp.inputs[0])
    def img(p,data=False):
        n=N.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(p,check_existing=not data)
        if data: n.image.colorspace_settings.name='Non-Color'
        if d.get('tri'): n.projection='BOX'; n.projection_blend=.15; L.new(s.outputs[0],n.inputs[0])
        else: L.new(mp.outputs[0],n.inputs[0])
        return n
    if 'e' in d and not d.get('et') and max(d['e'][:3])>0 and d['e'][3]>.05:
        e=[lin(v) for v in d['e'][:3]]; b.inputs['Emission Color'].default_value=(*e,1); b.inputs['Emission Strength'].default_value=min(d['e'][3]*2.5,7); b.inputs['Base Color'].default_value=(*c,1); return m
    if t:
        a=img(t); col=a.outputs[0]
        if clear:
            q=N.new('ShaderNodeMath'); q.operation='MULTIPLY'; q.inputs[1].default_value=d['c'][3]; L.new(a.outputs[1],q.inputs[0]); L.new(q.outputs[0],b.inputs['Alpha'])
    else:
        r=N.new('ShaderNodeRGB'); r.outputs[0].default_value=(1,1,1,1); col=r.outputs[0]
        if clear: b.inputs['Alpha'].default_value=d['c'][3]*.45
    if 'fan' in t.lower(): c=[v*.25 for v in c]
    dead='/dead/' in t.replace('\\','/'); blood=dead and t.endswith('.png')
    b.inputs['Metallic'].default_value=min(d.get('metal',0),.35)
    if blood:
        x=N.new('ShaderNodeMixRGB'); x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; x.inputs[2].default_value=(*[v*.8 for v in c],1); L.new(col,x.inputs[1]); L.new(x.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.16; return m
    if clear and not t: b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=.1; return m
    hi=max(c+[.02]); lift=min(1.7,.42/hi) if hi<.42 and t else 1.0
    add_grime(m,col,tuple(v*lift for v in c),.95 if dead else .72,1,.35 if dead else .55 if up and low else 1.0)
    bump=N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=1 if d.get('tri') else .6; bump.inputs['Distance'].default_value=.03 if d.get('tri') else .006
    if d.get('nor') and not d.get('tri'):
        n=N.new('ShaderNodeNormalMap'); L.new(img(d['nor'],True).outputs[0],n.inputs['Color']); L.new(n.outputs[0],b.inputs['Normal'])
    elif t: L.new(col,bump.inputs['Height']); L.new(bump.outputs[0],b.inputs['Normal'])
    rough=d.get('rough',.8); z=N.new('ShaderNodeTexNoise'); z.inputs['Detail'].default_value=5; v=N.new('ShaderNodeVectorMath'); v.operation='MULTIPLY'; v.inputs[1].default_value=(.55,.55,.55) if up and low else (1.6,1.6,.5); L.new(g.outputs['Position'],v.inputs[0]); L.new(v.outputs[0],z.inputs['Vector']); z.inputs['Scale'].default_value=1
    w=N.new('ShaderNodeMapRange'); w.inputs[1].default_value=.47; w.inputs[2].default_value=.60; w.inputs[3].default_value=min(rough,.85)*.85; w.inputs[4].default_value=.05 if up and low else .42 if d.get('tri') else .7; w.inputs[3].default_value=min(rough,.9) if d.get('tri') else max(rough,.72); L.new(z.outputs[0],w.inputs[0]); L.new(w.outputs[0],b.inputs['Roughness'])
    return m
for d in D['groups']:
    if d['i']<3 or re.search(r'/dead/[a-d]\.jpg',d.get('tex','').replace('\\','/')): continue
    o=d['at']; V=np.frombuffer(raw,np.float32,d['v']*3,o).reshape(-1,3); o+=d['v']*12; U=np.frombuffer(raw,np.float32,d['v']*2,o).reshape(-1,2); o+=d['v']*8; I=np.frombuffer(raw,np.int32,d['i'],o)
    P=np.stack([V[:,0],-V[:,2],V[:,1]],1); I=I.reshape(-1,3)[:,::-1].ravel()      # Godot winds the other way
    n=len(I)//3; a,b,c=P[I[0::3]],P[I[1::3]],P[I[2::3]]; X=np.cross(b-a,c-a); ln=np.linalg.norm(X,axis=1); keep=ln>1e-9; I=I.reshape(-1,3)[keep].ravel(); n=len(I)//3
    if not n: continue
    X=X[keep];ln=ln[keep]; big=ln.sum(); flat=lambda s:(ln[(X[:,2]/ln)*s>.9]).sum()/big; up=flat(1)>.42; low=P[:,2].mean()<.06 and P[:,2].max()<.3
    gen=os.path.basename(d.get('tex','')).startswith('tex_') and LEVEL=='station'
    me=bpy.data.meshes.new('m'); me.vertices.add(len(P)); me.vertices.foreach_set('co',P.ravel()); me.loops.add(len(I)); me.loops.foreach_set('vertex_index',I); me.polygons.add(n); me.polygons.foreach_set('loop_start',np.arange(0,n*3,3)); me.update(calc_edges=True)
    layer=me.uv_layers.new()
    if gen or (d['c'][:3]==D['groups'][0]['c'][:3] and gen):
        N3=np.repeat(np.abs(X/ln[:,None]),3,0); Q=P[I]; ax=N3.argmax(1); uvs=np.where((ax==0)[:,None],Q[:,[1,2]],np.where((ax==1)[:,None],Q[:,[0,2]],Q[:,[0,1]]))/1.9; mat=FLOOR if d['c'][0]>.2 else CEIL
    elif d.get('tri') and ('/real/tex/' in d['tex'].replace('\\','/') or d['tex'].endswith('station-concrete.jpg')):
        A=AR; con=d['tex'].endswith('station-concrete.jpg'); folder='painted_plaster_wall' if con else d['tex'].replace('\\','/').split('/')[-2]; k=.42 if con else d['s'][0]
        N3=np.repeat(np.abs(X/ln[:,None]),3,0); Q=P[I]; ax=N3.argmax(1); uvs=np.where((ax==0)[:,None],Q[:,[1,2]],np.where((ax==1)[:,None],Q[:,[0,2]],Q[:,[0,1]]))*k
        c=[lin(v) for v in d['c'][:3]]; tint=(.40,.43,.39) if con else tuple(v*(1.5 if max(c)<.3 else 1.15) for v in c)
        mat=scan(folder+('' if not con else ' station'),folder,tint,.75,1.0,1.25 if con else 1.0,puddles=bool(up and low),bump=1.5)
    else: uvs=U[I].copy(); uvs[:,1]=1-uvs[:,1]; mat=surface(d,up,low)
    layer.data.foreach_set('uv',uvs.astype(np.float32).ravel()); me.materials.append(mat)
    if d['v']<d['i']*.45 and not gen: me.polygons.foreach_set('use_smooth',np.ones(n,bool))
    ob=bpy.data.objects.new(mat.name,me); COL.objects.link(ob)
    if 'e' in d or (d.get('tr',0)>0 and not d.get('tex')) : ob.visible_shadow=False
for l in D['lights']:
    if l['e']<.01: continue
    q=bpy.data.lights.new('lamp','SPOT' if 0 else 'POINT'); q.energy=min(l['e'],2.4)*(330 if l['e']<.6 else 120 if LEVEL=='station' else 62); q.color=[lin(v) for v in l['c']]; q.shadow_soft_size=.09
    o=bpy.data.objects.new('lamp',q); o.location=(l['p'][0],-l['p'][2],l['p'][1]); COL.objects.link(o)
from mathutils.bvhtree import BVHTree
B3=lambda x,y,z:(x,-z,y)
def world_tree():
    vs=[];fs=[];n0=0
    for d in D['groups']:
        if d['i']<3 or d.get('tr',0)>0: continue
        v=np.frombuffer(raw,np.float32,d['v']*3,d['at']).reshape(-1,3)
        if LEVEL=='town' and (v[:,0].max()<33 or v[:,0].min()>54): continue
        vs.append(v); fs.append(np.frombuffer(raw,np.int32,d['i'],d['at']+d['v']*20).reshape(-1,3)+n0); n0+=len(v)
    return BVHTree.FromPolygons(np.concatenate(vs).tolist(),np.concatenate(fs).tolist())
EXTRA=HERE+f'/dress_{LEVEL}.py'
if os.path.exists(EXTRA): exec(open(EXTRA,encoding='utf-8').read())
w=bpy.data.worlds.new('night'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.105,.145,.165,1); w.node_tree.nodes['Background'].inputs[1].default_value=2.4 if LEVEL=='station' else 5
fog=bpy.data.materials.new('murk'); fog.use_nodes=True; N=fog.node_tree.nodes; N.clear(); v=N.new('ShaderNodeVolumePrincipled'); v.inputs['Density'].default_value=.005 if LEVEL=='station' else .009; v.inputs['Color'].default_value=(.8,.86,.84,1); q=N.new('ShaderNodeOutputMaterial'); fog.node_tree.links.new(v.outputs[0],q.inputs['Volume']); box('fog',-30,140,-110,20,-3,40,fog)
# eye, target, lens - written in the game's own coordinates
G={'station':{'platform':((12.6,1.62,48.6),(38,1.15,52.4),19),'train':((27.5,1.6,49.6),(29.5,1.15,54.2),20),'nose':((47.6,1.6,50.0),(42.5,1.0,54.4),20),'rider':((22.75,1.5,53.55),(20.2,.80,55.35),19),'close':((14.9,1.35,53.6),(13.1,.85,55.3),24),'hall':((55.2,1.62,4.2),(45.5,1.5,7.4),18),'tickets':((45.9,1.6,6.2),(44.7,1.35,10.6),22),'mess':((9.9,1.6,31.3),(7.6,.60,33.7),20),'corridor':((2.6,1.6,22.4),(14,1.35,22.4),20),'m_doll':((6.2,1.25,22.2),(8.2,.78,22.5),24),'m_ceiling':((2.5,1.55,22.6),(5.2,2.42,22.35),24),'m_tall':((14.6,1.5,48.8),(19.6,1.55,49.5),22),'m_crawler':((55.4,1.5,6.9),(52.7,1.15,6.35),20)},
   'town':{'lobby':((44.6,1.62,17.4),(38.0,1.2,11.5),18),'office':((40.2,1.6,7.4),(35.2,.95,2.6),18),'cell':((48.2,1.6,8.6),(47.9,.8,2.4),20),'shop':((28.6,1.62,42.4),(17.5,1.0,35.4),18),'till':((21.8,1.6,39.6),(17.4,1.15,36.0),20),'m_watcher':((43.8,1.5,17.2),(41.2,1.35,15.2),22),'m_baby':((48.1,1.45,7.4),(47.9,.65,4.2),26)}}[LEVEL]
cam=bpy.data.objects.new('Camera',bpy.data.cameras.new('Camera')); COL.objects.link(cam); S.camera=cam; cam.data.clip_start=.05
t=bpy.data.lights.new('torch','SPOT'); t.energy=70; t.color=(1,.90,.74); t.spot_size=math.radians(72); t.spot_blend=.9; t.shadow_soft_size=.05; torch=bpy.data.objects.new('torch',t); COL.objects.link(torch); torch.visible_glossy=False
S.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='OPTIX'; pr.get_devices(); [setattr(x,'use',True) for x in pr.devices]; c=S.cycles; c.device='GPU'
c.samples=SAMPLES; c.use_denoising=True; c.max_bounces=7; c.volume_bounces=0; c.sample_clamp_indirect=3; c.use_adaptive_sampling=True; c.adaptive_threshold=.02; c.transparent_max_bounces=24
S.render.resolution_x=int(1600*RES); S.render.resolution_y=int(900*RES); S.view_settings.view_transform='AgX'; S.view_settings.look='AgX - Medium High Contrast'; S.view_settings.exposure=2.0 if LEVEL=='station' else 1.6
exec('def finish'+open(HERE+'/street.py',encoding='utf-8').read().split('def finish')[1].split("aim('street')")[0])
def aim(v):
    a,b,l=G[v]; p=Vector((a[0],-a[2],a[1])); q=Vector((b[0],-b[2],b[1])); cam.location=p; cam.rotation_euler=(q-p).to_track_quat('-Z','Y').to_euler(); cam.data.lens=l; torch.location=p+Vector((.12,0,-.22)); torch.rotation_euler=cam.rotation_euler; t.energy=26 if v in ('close','rider') else 45 if v=='m_doll' else 70
if SHOTS==['all']: SHOTS=[k for k in G if not k.startswith('m_')]
if any(k.startswith('m_') for k in SHOTS):
    if LEVEL=='town': WORLD=world_tree()
    exec(open(HERE+'/monsters.py',encoding='utf-8').read())
else: only=lambda v:None
aim(SHOTS[0])
if 'save' in args: bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/last-service-{LEVEL}.blend',compress=True)
for v in SHOTS:
    t0=time.time(); aim(v); only(v); S.render.filepath=f'{OUT}/{LEVEL}_{v}.png'; bpy.ops.render.render(write_still=True); finish(S.render.filepath); print('SHOT',v,round(time.time()-t0,1),'s',flush=True)
