# blender -b --factory-startup -P street_out.py -- <assets/real> <out folder> : the street's building parts, one 3 m bay each
import sys,os,math,random,json
import numpy as np
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src=open(HERE+'/street.py',encoding='utf-8').read(); src=src[:src.index('X=3.35')]
A0,OUT0=sys.argv[sys.argv.index('--')+1:][:2]; sys.argv=['x','--',A0,OUT0,'none','1','1']
src=src.replace("for tag,k in (('A','modular_urban_apartments_facade'),('F','modular_factory_facade')):","for tag,k in ():")
exec(compile(src,'street','exec'))
def cone(x,y,z):
    n=20; P=lambda r,h:[(x+math.cos(i*2*math.pi/n)*r,y+math.sin(i*2*math.pi/n)*r,h) for i in range(n)]
    a,b=P(.17,z-.085),P(.04,z+.085); mesh('shade',[[a[i],a[(i+1)%n],b[(i+1)%n],b[i]] for i in range(n)]+[b],IRON)
BULB=plain('bulb',(1,.7,.4))
def m_arch(): random.seed(3); arch(Matrix())
def m_boards(): random.seed(5); arch(Matrix(),fill='boards')
def m_string(): box('s',0,3,-.14,.3,3.75,3.91,TRIM); box('s',0,3,-.20,-.14,3.85,3.91,TRIM)
def m_plinth(): box('p',0,3,-.09,0,0,.62,PLINTH); box('p',0,3,-.13,0,.62,.70,TRIM)
def m_plinth_door():
    for a,b in((0,.70),(2.30,3)): box('p',a,b,-.09,0,0,.62,PLINTH); box('p',a,b,-.13,0,.62,.70,TRIM)
def m_pipe():
    tube('d',[(.16,-.27,0),(.16,-.27,3)],.055,RUST)
    for z in(.6,2.1): box('b',.075,.245,-.33,0,z,z+.05,RUST)
def m_pipe_foot(): tube('d',[(.16,-.27,.36),(.16,-.27,.30),(.16,-.40,.12)],.055,RUST)
def m_lamp():
    z=2.75; tube('a',[(1.5,0,z+.33),(1.5,-.2,z+.40),(1.5,-.34,z+.32)],.016,IRON); cone(1.5,-.34,z+.26); n=10; R=.045; C=(1.5,-.34,z+.175)
    q=lambda i,j:(C[0]+R*math.sin(math.pi*i/6)*math.cos(2*math.pi*j/n),C[1]+R*math.sin(math.pi*i/6)*math.sin(2*math.pi*j/n),C[2]+R*math.cos(math.pi*i/6))
    mesh('bulb',[[q(i,j),q(i+1,j),q(i+1,j+1),q(i,j+1)][(1 if i==0 else 0):(3 if i==5 else 4)] if i not in(0,5) else ([q(0,0),q(1,j),q(1,j+1)] if i==0 else [q(5,j),q(6,0),q(5,j+1)]) for i in range(6) for j in range(n)],BULB)
def m_canopy():
    box('c',.4,2.6,-1.15,0,2.95,3.03,RUST); box('c',.4,2.6,-1.19,-1.15,2.90,3.06,IRON)
    for x in(.5,2.5): tube('s',[(x,-1.1,2.95),(x,-.02,2.35)],.022,IRON)
def m_kerb():
    random.seed(4); y=0
    for l in(1.06,.92,1.02): box('k',y+.012,y+l-.012,-.08,.08,-.1,.085+random.uniform(-.010,.012),KERB); y+=l
def m_span(): tube('c',[(k/16,0,-.55*(1-((k-8)/8)**2)) for k in range(17)],.012,IRON)
def m_wallcable(): tube('c',[(k*.3,-.12,-.02-.03*math.sin(math.pi*k/10)) for k in range(11)],.011,IRON)
def x_net(): mesh('n',[[(.6,.20,.5),(2.4,.20,.5),(2.4,.20,2.75),(.6,.20,2.75)]],NET)
def m_litter():
    random.seed(8); n=7; mesh('l',[[(math.cos(k*2*math.pi/n)*.07*random.uniform(.7,1.1),math.sin(k*2*math.pi/n)*.07*random.uniform(.8,1.5),.004+random.uniform(0,.016)) for k in range(n)]],IRON)
idx={}; f=open(HERE+'/data/street_kit.bin','wb')
for name,fn in [(k[2:],v) for k,v in list(globals().items()) if k.startswith('m_')]:
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    fn(); bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); parts={}
    for o in list(COL.objects):
        mat=(o.data.materials[0].name if o.type=='MESH' else o.data.materials[0].name); e=o.evaluated_get(dg)
        if o.type=='CURVE': o.data.resolution_u=1; o.data.bevel_resolution=1
        me=e.to_mesh(); me.calc_loop_triangles(); W=np.array(o.matrix_world)
        for t in me.loop_triangles:
            P=[(W@np.array([*me.vertices[i].co,1]))[:3] for i in t.vertices]; nn=W[:3,:3]@np.array(t.normal)
            # curves keep round shading; box faces point away from their own middle
            N=[W[:3,:3]@np.array(me.vertices[i].normal) for i in t.vertices] if o.type=='CURVE' or o.name.startswith('bulb') else [nn]*3
            g=lambda v:(v[0],v[2],-v[1]); P=[g(p) for p in P]; N=[g(q) for q in N]
            parts.setdefault((mat,o.name.split('.')[0]),[]).append((P,N))
        e.to_mesh_clear()
    out=[]
    merged={}
    for (mat,ob),T in parts.items():
        P=np.array([t[0] for t in T],'f4'); N=np.array([t[1] for t in T],'f4')
        if ob in('arched stone bay','shop glass','b'):
            g=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); g/=np.linalg.norm(g,axis=1)[:,None]+1e-9; c=P.mean(1); flat=np.abs(g[:,2])>.9; want=np.zeros_like(g); want[flat]=(0,0,1); k=~flat; want[k]=np.stack([1.5-c[k,0],1.5-c[k,1],0*c[k,0]],1)
            N=np.repeat((g*np.where((g*want).sum(1)<0,-1,1)[:,None])[:,None,:],3,1).astype('f4')
        if ob=='arch stones':
            g=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); g/=np.linalg.norm(g,axis=1)[:,None]+1e-9; m=np.repeat(P.reshape(-1,30,3).mean(1),10,0); N=np.repeat((g*np.where((g*(P.mean(1)-m)).sum(1)<0,-1,1)[:,None])[:,None,:],3,1).astype('f4')
        if name in('net','litter'): ax=2 if name=='net' else 1; N[:]=0; N[...,ax]=1
        g=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); bad=(g*N.mean(1)).sum(1)>0; P[bad]=P[bad][:,[0,2,1]]; N[bad]=N[bad][:,[0,2,1]]
        merged.setdefault(mat.split('.')[0],[]).append((P,N))
    for mat,L in merged.items():
        P=np.concatenate([a for a,_ in L]).astype('f4'); N=np.concatenate([b for _,b in L]).astype('f4'); out.append(dict(mat=mat,at=f.tell(),n=len(P)*3)); f.write(P.tobytes()); f.write(N.tobytes())
    idx[name]=out; print('KIT',name,{o['mat']:o['n']//3 for o in out})
json.dump(idx,open(HERE+'/data/street_kit.json','w'))
