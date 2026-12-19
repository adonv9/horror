# blender -b last-service-station.blend -P dress_out.py : everything added in Blender, back in game coordinates, in chunks
import bpy,numpy as np,json
KEEP={'ceiling rib':'raw','wall pier':'raw','cable':'cable','missing tile':'plaster','wainscot':None,'paper':'paper','rubble':'grit'}; C={}
for o in bpy.data.objects:
    if o.type not in ('MESH','CURVE'): continue
    k=o.name.split('.')[0]
    if k not in KEEP: continue
    if o.type=='CURVE': o.data.resolution_u=2; o.data.bevel_resolution=0; me=o.to_mesh()
    else: me=o.data
    me.calc_loop_triangles(); n=len(me.loop_triangles)
    if not n: continue
    v=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',v); v=v.reshape(-1,3)@np.array(o.matrix_world)[:3,:3].T+np.array(o.matrix_world)[:3,3]; t=np.empty(n*3,'i4'); me.loop_triangles.foreach_get('vertices',t)
    P=np.stack([v[:,0],v[:,2],-v[:,1]],1)[t]; kind=KEEP[k] or ('tile' if 'tiles' in me.materials[0].name else 'raw')
    F=P.reshape(-1,3,3); N=np.cross(F[:,1]-F[:,0],F[:,2]-F[:,0]); l=np.linalg.norm(N,axis=1); ok=l>1e-10; F=F[ok]; N=N[ok]/l[ok][:,None]
    if kind in('raw','tile','grit','plaster'):      # boxes: point every face out from the middle of its own object
        s=np.sign(((F.mean(1)-(P.min(0)+P.max(0))/2)*N).sum(1)); N*=np.where(s<0,-1,1)[:,None]
        if kind!='grit' and 'wainscot' in k:     # the side against the wall is never seen
            a=int(np.argmin(np.ptp(P,axis=0))); 
    if kind=='paper': N=np.where(N[:,1:2]<0,-N,N)
    if kind=='cable':
        q=np.empty(len(me.vertices)*3); me.vertices.foreach_get('normal',q); q=q.reshape(-1,3)@np.array(o.matrix_world)[:3,:3].T; q=np.stack([q[:,0],q[:,2],-q[:,1]],1)[t].reshape(-1,3,3)[ok]; N=q.mean(1)
    g=np.cross(F[:,1]-F[:,0],F[:,2]-F[:,0]); bad=(g*N).sum(1)>0; F[bad]=F[bad][:,[0,2,1]]        # Godot: clockwise front faces
    pid=me.materials[0].name if kind=='paper' else ''; m=P.mean(0); key=(kind,pid,int(m[0]//9.6),int(m[2]//9.6)); C.setdefault(key,[]).append((F.reshape(-1,3),np.repeat(N,3,0)))
idx=[]; f=open(bpy.path.abspath('//data/dress.bin'),'wb'); tot={}
for (kind,pid,x,z),L in C.items():
    v=np.concatenate([a for a,_ in L]).astype('f4'); n=np.concatenate([b for _,b in L]).astype('f4'); idx.append(dict(kind=kind+(pid.split('.')[-1] if '.' in pid else ''),at=f.tell(),n=len(v))); f.write(v.tobytes()); f.write(n.tobytes()); tot[kind]=tot.get(kind,0)+len(v)//3
json.dump(idx,open(bpy.path.abspath('//data/dress.json'),'w')); print('DRESS',len(idx),'chunks',tot)
