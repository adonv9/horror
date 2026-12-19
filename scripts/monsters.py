# The game's own monsters, posed by the game, in the new scenes. Runs inside polish.py.
def hash_np(p): return np.modf(np.abs(np.sin(p[...,0]*12.99+p[...,1]*78.23)*43758.5))[0]
def monster(kind,at,yaw,eye):
    info=json.load(open(f'{HERE}/data/mon_{kind}.json')); data=open(f'{HERE}/data/mon_{kind}.bin','rb').read(); out=[]; low=0
    ca,sa=math.cos(yaw),math.sin(yaw); turn=lambda q:np.stack([q[:,0]*ca+q[:,2]*sa,q[:,1],-q[:,0]*sa+q[:,2]*ca],1)
    parts=[]
    for d in info:
        n=d['v']; o=d['at']; g=lambda c,t='f4':(np.frombuffer(data,t,n*c,o).reshape(n,c).copy())
        v=g(3); o+=n*12; nn=g(3); o+=n*12; uv=g(2); o+=n*8; col=g(4); o+=n*16; ix=np.frombuffer(data,'i4',d['i'],o).reshape(-1,3).copy(); parts.append((d,turn(v),turn(nn),uv,col,ix))
    if kind not in ('ceiling',): low=min(p[1][:,1].min() for p in parts if p[0].get('shader')!='strands.gdshader')
    P0=np.array(at,'f8'); eye=np.array(eye,'f8')
    for d,v,nn,uv,col,ix in parts:
        v=v+P0-np.array([0,low if kind!='ceiling' else 0,0]); par=d.get('params',{}); size=d.get('size',1)
        if d.get('shader')=='strands.gdshader':      # same maths as the game's hair shader, frozen at one moment
            unit=lambda q:q/(np.linalg.norm(q,axis=1,keepdims=True)+1e-9); gr=np.array([0,-1.,0]); nn=unit(nn); lat=nn-gr*(nn@gr)[:,None]; t=uv[:,1:2]; ln=col[:,0:1]; r=col[:,1:2]*6.283; s=t*ln; torn=par.get('torn',0)
            p=lat*col[:,3:4]*(1-np.exp(-s*16))+nn*.018*np.sin(np.minimum(s*20,3.14))+gr*s; cr=unit(np.cross(np.broadcast_to(gr,lat.shape),lat+np.array([.001,.002,0])))
            p=p+cr*(np.sin(s*24+r*5)*.010+np.sin(r+s*5)*.022)*t+lat*(np.sin(s*17+r*3)*.008+np.sin(r*2)*.012)*t
            look=unit(eye-(v+p*size)); wide=unit(np.cross(np.broadcast_to(gr,look.shape),look)*(1-torn*.8)+cr*torn*.8); p=p+wide*uv[:,0:1]*col[:,2:3]*(1-t*(.35 if torn else .85)); v=v+p*size
        me=bpy.data.meshes.new('monster '+d['node']); me.from_pydata([B3(*q) for q in v.tolist()],[],ix[:,::-1].tolist()); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
        u=me.uv_layers.new(); q=uv[ix[:,::-1].ravel()].copy(); q[:,1]=1-q[:,1]; u.data.foreach_set('uv',q.ravel().astype('f4')); a=me.color_attributes.new('C','FLOAT_COLOR','POINT'); a.data.foreach_set('color',col.ravel().astype('f4'))
        m=bpy.data.materials.new('monster '+d['node']); m.use_nodes=True; N=m.node_tree.nodes; L=m.node_tree.links; b=N['Principled BSDF']; at_=N.new('ShaderNodeVertexColor'); at_.layer_name='C'
        def img(f,dat=False):
            t=N.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f); 
            if dat:
                i=t.image; i.colorspace_settings.name='Non-Color'; w,h=i.size; p=np.empty(w*h*4,'f4'); i.pixels.foreach_get(p); p=p.reshape(-1,4)
                if p[:,2].mean()<.4: r_=p[:,0]*2-1; g_=p[:,1]*2-1; p[:,2]=np.sqrt(np.clip(1-r_*r_-g_*g_,0,1))*.5+.5; i.pixels.foreach_set(p.ravel()); i.pack()     # two-channel normal map
            return t
        def mul(x,y):
            k=N.new('ShaderNodeMixRGB'); k.blend_type='MULTIPLY'; k.inputs[0].default_value=1; L.new(x,k.inputs[1])
            if isinstance(y,tuple): k.inputs[2].default_value=(*y,1)
            else: L.new(y,k.inputs[2])
            return k.outputs[0]
        def noise(sc,det=4,vec=None):
            z=N.new('ShaderNodeTexNoise'); z.inputs['Scale'].default_value=sc; z.inputs['Detail'].default_value=det
            if vec: L.new(vec,z.inputs['Vector'])
            return z.outputs[0]
        def ramp(x,lo,hi,a_=0,b_=1):
            k=N.new('ShaderNodeMapRange'); k.inputs[1].default_value=lo; k.inputs[2].default_value=hi; k.inputs[3].default_value=a_; k.inputs[4].default_value=b_; L.new(x,k.inputs[0]); return k.outputs[0]
        sh=d.get('shader')
        if sh=='strands.gdshader':
            c=N.new('ShaderNodeRGB'); c.outputs[0].default_value=(*[lin(x) for x in par['tint']],1); f=N.new('ShaderNodeUVMap'); col_=mul(c.outputs[0],ramp(noise(60),.3,.7,.35,1.4))
            if par['torn']:
                x=N.new('ShaderNodeMixRGB'); x.inputs[2].default_value=(*[lin(v_) for v_ in par['stain']],1); L.new(col_,x.inputs[1]); L.new(ramp(noise(14),.42,.6),x.inputs[0]); col_=x.outputs[0]; L.new(ramp(noise(55,5),.40,.44),b.inputs['Alpha'])
            L.new(col_,b.inputs['Base Color']); b.inputs['Roughness'].default_value=1-par['gloss']*.8
        elif sh:
            w=N.new('ShaderNodeHueSaturation'); w.inputs['Saturation'].default_value=0; L.new(img(par['weave']).outputs[0],w.inputs['Color']); x=N.new('ShaderNodeMixRGB'); x.inputs[2].default_value=(.085,.008,.006,1); L.new(mul(w.outputs[0],(.95,.80,.60)),x.inputs[1]); L.new(ramp(noise(5,3,at_.outputs[0]),.46,.62),x.inputs[0]); L.new(x.outputs[0],b.inputs['Base Color']); L.new(ramp(noise(9,6,at_.outputs[0]),.60,.585),b.inputs['Alpha']); b.inputs['Roughness'].default_value=.86
        else:
            c=img(d['tex']).outputs[0]; tint=tuple(lin(x)*(1.0) for x in d['c'][:3]); c=mul(c,tint)
            if d.get('vc'): c=mul(c,at_.outputs[0])
            L.new(c,b.inputs['Base Color']); L.new(ramp(noise(9,6),.45,.62,max(d['rough'],.6),.28),b.inputs['Roughness'])
            if d.get('nor'): nm=N.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=1.2; L.new(img(d['nor'],True).outputs[0],nm.inputs['Color']); L.new(nm.outputs[0],b.inputs['Normal'])
        me.materials.append(m); ob=bpy.data.objects.new('monster '+d['node'],me); COL.objects.link(ob); out.append(ob)
        if not sh:
            q=v[ix]; hit=WORLD.overlap(BVHTree.FromPolygons(v.tolist(),ix.tolist())); deep=[h for h in hit if q[h[1],:,1].min()>at[1]+.03]; print('MONSTER',kind,'height',round(float(np.ptp(v[:,1])),2),'touching walls or furniture:',len(deep))
    return out
PLACE={'station':{'m_doll':('doll',(8.2,0,22.5),-1.571),'m_ceiling':('ceiling',(5.6,-.135,22.35),-1.571),'m_tall':('tall',(19.5,0,49.3),-1.571),'m_crawler':('crawler',(52.7,0,6.35),1.35)},'town':{'m_watcher':('reach',(41.2,0,15.2),.9),'m_baby':('baby',(47.9,0,4.4),0.0)}}[LEVEL]
MON={k:monster(a,p,y,G[k][0]) for k,(a,p,y) in PLACE.items() if k in SHOTS}
def only(v):
    for k,obs in MON.items():
        for o in obs: o.hide_render=(k!=v)
