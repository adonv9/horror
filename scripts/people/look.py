import bpy,sys,math,numpy as np,os
H=os.path.dirname(os.path.abspath(__file__)); S=bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
args=sys.argv[sys.argv.index('--')+1:]
for k,nm in enumerate(args):
    v=np.fromfile(f'{H}/out/{nm}.v','f4').reshape(-1,3); w=nm[0]; uv=np.fromfile(f'{H}/out/{w}.uv','f4').reshape(-1,2); i=np.fromfile(f'{H}/out/{nm}.i','i4').reshape(-1,3)
    a=.35; v=np.stack([v[:,0]*math.cos(a)+v[:,2]*math.sin(a),v[:,1],-v[:,0]*math.sin(a)+v[:,2]*math.cos(a)],1)
    me=bpy.data.meshes.new(nm); me.from_pydata([(x+(k%7)*1.0,-z,y-(k//7)*1.45) for x,y,z in v.tolist()],[],i.tolist()); u=me.uv_layers.new(); q=uv[i.ravel()].copy(); q[:,1]=1-q[:,1]; u.data.foreach_set('uv',q.ravel().astype('f4')); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    im=bpy.data.images.new(nm,1024,1024); t=np.fromfile(f'{H}/out/{w}.rgb','u1').reshape(1024,1024,3)[::-1]/255.; c=np.ones((1024,1024,4),'f4'); c[...,:3]=t; im.pixels.foreach_set(c.ravel())
    m=bpy.data.materials.new(nm); m.use_nodes=True; N=m.node_tree.nodes; b=N['Principled BSDF']; b.inputs['Roughness'].default_value=.75; n=N.new('ShaderNodeTexImage'); n.image=im; m.node_tree.links.new(n.outputs[0],b.inputs['Base Color']); me.materials.append(m); S.collection.objects.link(bpy.data.objects.new(nm,me))
c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=float(os.environ.get('W','7')); o=bpy.data.objects.new('c',c); o.location=(3.0,-10,-.55+.6); o.rotation_euler=(math.pi/2,0,0); o.location=(3,-10,-.5); S.collection.objects.link(o); S.camera=o
l=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); l.data.energy=4; l.rotation_euler=(.8,.4,0); S.collection.objects.link(l); w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.55,.55,1)
S.render.engine='BLENDER_EEVEE'; S.render.resolution_x=1680; S.render.resolution_y=700; S.render.filepath=H+'/look.png'; S.view_settings.view_transform='Standard'; bpy.ops.render.render(write_still=True)
